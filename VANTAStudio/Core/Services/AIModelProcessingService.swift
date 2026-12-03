import Combine
import CoreGraphics
import Foundation
import UIKit

struct ModelTensorMetadata: Decodable {
    let name: String
    let shape: [Int]
    let elementType: String
}

struct BundledAIModel: Decodable, Identifiable {
    let id: String
    let displayName: String
    let runtimeFile: String?
    let conversionStatus: String
    let sourceFormat: String?
    let runtimeFormat: String?
    let runtimeEngine: String?
    let version: String?
    let inputMetadata: [ModelTensorMetadata]
    let outputMetadata: [ModelTensorMetadata]
}

private struct BundledAIModelManifest: Decodable {
    let models: [BundledAIModel]
}

@MainActor
final class AIModelProcessingService: ObservableObject {
    static let shared = AIModelProcessingService()

    @Published private(set) var models: [BundledAIModel] = []
    @Published private(set) var lastError: String?

    private let environment: ORTEnv?
    private let fileManager = FileManager.default
    private var sessions: [String: ORTSession] = [:]
    private var memoryWarningObserver: NSObjectProtocol?
    private let decoder: JSONDecoder = {
        let value = JSONDecoder()
        value.keyDecodingStrategy = .convertFromSnakeCase
        return value
    }()

    private init() {
        environment = try? ORTEnv(loggingLevel: .warning)
        memoryWarningObserver = NotificationCenter.default.addObserver(
            forName: UIApplication.didReceiveMemoryWarningNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.releaseSessionsForMemoryPressure()
            }
        }
        reloadManifest()
    }

    var availableModels: [BundledAIModel] {
        let bundled = models.filter { model in
            guard let path = model.runtimeFile else { return false }
            return fileManager.fileExists(atPath: bundledModelURL(path).path)
        }
        let downloaded = ModelLibraryStore.shared.models
            .filter { model in
                guard ModelLibraryStore.shared.isInstalled(model) else { return false }
                switch (model.runtimeEngine, model.format) {
                case ("onnxruntime", "onnx"), ("onnxruntime", "ort"),
                     ("coreml", "mlmodel"), ("coreml", "mlpackage"), ("coreml", "mlmodelc"):
                    return true
                default:
                    return false
                }
            }
            .map { installed in
                let bundled = models.first(where: { $0.id == installed.id })
                return BundledAIModel(
                    id: installed.id,
                    displayName: installed.displayName,
                    runtimeFile: nil,
                    conversionStatus: "downloaded",
                    sourceFormat: installed.sourceFormat ?? installed.format,
                    runtimeFormat: installed.format,
                    runtimeEngine: installed.runtimeEngine,
                    version: installed.version,
                    inputMetadata: bundled?.inputMetadata ?? [],
                    outputMetadata: bundled?.outputMetadata ?? []
                )
            }
        var seen = Set<String>()
        return (downloaded + bundled).filter { seen.insert($0.id).inserted }
    }

    var availableModelIDs: [String] { availableModels.map(\.id) }

    func releaseSessionsForMemoryPressure() {
        sessions.removeAll()
    }

    func reloadManifest() {
        guard let url = Bundle.main.url(
            forResource: "AIModelManifest",
            withExtension: "json",
            subdirectory: "AIModels"
        ), let data = try? Data(contentsOf: url),
              let manifest = try? decoder.decode(BundledAIModelManifest.self, from: data) else {
            models = []
            return
        }
        models = manifest.models
    }

    func upscale(_ image: CGImage, modelID: String) async throws -> CGImage {
        try await predict(frames: [image], modelID: modelID)
    }

    func interpolate(first: CGImage, second: CGImage, modelID: String) async throws -> CGImage {
        try await predict(frames: [first, second], modelID: modelID)
    }

    private func predict(frames: [CGImage], modelID: String) async throws -> CGImage {
        try ModelLibraryStore.shared.requireInferenceAccess(modelID: modelID)
        guard let descriptor = availableModels.first(where: { $0.id == modelID }) else {
            throw AIModelProcessingError.modelNotBundled
        }
        let cacheKey = AIFramePipeline.makeCacheKey(
            modelID: descriptor.id,
            version: descriptor.version ?? "1",
            frames: frames
        )
        if descriptor.runtimeEngine == "coreml" {
            let modelURL: URL
            if let relative = descriptor.runtimeFile {
                modelURL = bundledModelURL(relative)
            } else if let installed = ModelLibraryStore.shared.installedModelURL(modelID: descriptor.id) {
                modelURL = installed
            } else {
                throw AIModelProcessingError.modelNotBundled
            }
            guard
                let sourceFormat = descriptor.sourceFormat.flatMap(AIModelSourceFormat.init(rawValue:)),
                let runtimeFormat = AIModelSourceFormat(rawValue: modelURL.pathExtension)
            else {
                throw AIModelProcessingError.unsupportedRuntime
            }
            let runtimeDescriptor = AIModelRuntimeDescriptor(
                id: descriptor.id,
                version: descriptor.version ?? "1",
                sourceFormat: sourceFormat,
                runtimeFormat: runtimeFormat,
                runtimeEngine: .coreML,
                fileURL: modelURL
            )
            let coreMLSession = try await AIModelRuntimeRegistry.shared.load(runtimeDescriptor)
            return try await AIFramePipeline.shared.process(frames: frames, cacheKey: cacheKey, using: coreMLSession)
        }

        let session = try loadSession(for: descriptor)
        let inputs = try makeInputs(descriptor: descriptor, frames: frames)
        let outputNames = Set(try session.outputNames())

        return try await AIFramePipeline.shared.process(cacheKey: cacheKey) {
            try await withCheckedThrowingContinuation { continuation in
                DispatchQueue.global(qos: .userInitiated).async {
                    do {
                        let outputs = try session.run(
                            withInputs: inputs,
                            outputNames: outputNames,
                            runOptions: nil
                        )
                        guard let outputName = descriptor.outputMetadata.first?.name ?? outputNames.sorted().first,
                              let output = outputs[outputName] else {
                            throw AIModelProcessingError.missingOutput
                        }
                        continuation.resume(returning: try Self.image(from: output))
                    } catch {
                        continuation.resume(throwing: error)
                    }
                }
            }
        }
    }

    private func loadSession(for descriptor: BundledAIModel) throws -> ORTSession {
        let sessionKey = descriptor.id + ":" + (descriptor.version ?? "1")
        if let cached = sessions[sessionKey] { return cached }
        guard let environment else { throw AIModelProcessingError.runtimeUnavailable }

        let modelURL: URL
        if let relative = descriptor.runtimeFile {
            modelURL = bundledModelURL(relative)
        } else if let installed = ModelLibraryStore.shared.installedModelURL(modelID: descriptor.id) {
            modelURL = installed
        } else {
            throw AIModelProcessingError.modelNotBundled
        }
        guard fileManager.fileExists(atPath: modelURL.path) else {
            throw AIModelProcessingError.modelNotBundled
        }

        let options = try ORTSessionOptions()
        try options.setIntraOpNumThreads(2)
        if ORTIsCoreMLExecutionProviderAvailable() {
            try? options.appendCoreMLExecutionProvider(withOptionsV2: [
                "MLComputeUnits": "All",
                "ModelFormat": "MLProgram",
                "RequireStaticInputShapes": "0",
                "EnableOnSubgraphs": "1"
            ])
        }
        let session = try ORTSession(env: environment, modelPath: modelURL.path, sessionOptions: options)
        sessions[sessionKey] = session
        return session
    }

    private func bundledModelURL(_ relativePath: String) -> URL {
        Bundle.main.resourceURL!
            .appendingPathComponent("AIModels", isDirectory: true)
            .appendingPathComponent(relativePath)
    }

    private func makeInputs(descriptor: BundledAIModel, frames: [CGImage]) throws -> [String: ORTValue] {
        guard !frames.isEmpty, !descriptor.inputMetadata.isEmpty else {
            throw AIModelProcessingError.inputFrameMissing
        }
        var result: [String: ORTValue] = [:]
        var frameIndex = 0

        for metadata in descriptor.inputMetadata {
            let shape = metadata.shape
            if shape.count == 4 {
                let channelsFirst = [1, 3, 4, 6].contains(shape[1])
                let channels = channelsFirst ? shape[1] : shape[3]
                let height = channelsFirst ? shape[2] : shape[1]
                let width = channelsFirst ? shape[3] : shape[2]
                guard width > 0, height > 0, [1, 3, 4, 6].contains(channels) else {
                    throw AIModelProcessingError.unsupportedInputShape
                }
                let first = frames[min(frameIndex, frames.count - 1)]
                let second = channels == 6 && frames.count > 1
                    ? frames[min(frameIndex + 1, frames.count - 1)] : nil
                let value = try makeImageTensor(
                    metadata: metadata,
                    channelsFirst: channelsFirst,
                    channels: channels,
                    width: width,
                    height: height,
                    first: first,
                    second: second
                )
                result[metadata.name] = value
                frameIndex += channels == 6 ? 2 : 1
            } else if shape.count <= 1 {
                result[metadata.name] = try makeScalarTensor(metadata: metadata)
            } else {
                throw AIModelProcessingError.unsupportedInputShape
            }
        }
        return result
    }

    private func makeImageTensor(
        metadata: ModelTensorMetadata,
        channelsFirst: Bool,
        channels: Int,
        width: Int,
        height: Int,
        first: CGImage,
        second: CGImage?
    ) throws -> ORTValue {
        let firstPixels = try resizedPixels(first, width: width, height: height)
        let secondPixels = try second.map { try resizedPixels($0, width: width, height: height) }
        let elementCount = width * height * channels
        let shape = metadata.shape.map { NSNumber(value: $0) }

        if metadata.elementType == "tensor(uint8)" {
            var values = [UInt8](repeating: 0, count: elementCount)
            fillPixels(
                &values,
                first: firstPixels,
                second: secondPixels,
                channelsFirst: channelsFirst,
                channels: channels,
                width: width,
                height: height
            )
            return try ORTValue(
                tensorData: NSMutableData(data: Data(values)),
                elementType: .uInt8,
                shape: shape
            )
        }

        guard metadata.elementType == "tensor(float)" else {
            throw AIModelProcessingError.unsupportedInputType(metadata.elementType)
        }
        var values = [Float](repeating: 0, count: elementCount)
        fillPixels(
            &values,
            first: firstPixels,
            second: secondPixels,
            channelsFirst: channelsFirst,
            channels: channels,
            width: width,
            height: height
        )
        let data = values.withUnsafeBufferPointer { Data(buffer: $0) }
        return try ORTValue(
            tensorData: NSMutableData(data: data),
            elementType: .float,
            shape: shape
        )
    }

    private func makeScalarTensor(metadata: ModelTensorMetadata) throws -> ORTValue {
        let shape = metadata.shape.map { NSNumber(value: $0) }
        switch metadata.elementType {
        case "tensor(float)":
            return try ORTValue(
                tensorData: NSMutableData(data: Data([Float(0.5)].withUnsafeBufferPointer { Data(buffer: $0) })),
                elementType: .float,
                shape: shape
            )
        case "tensor(int64)":
            return try ORTValue(
                tensorData: NSMutableData(data: Data([Int64(1)].withUnsafeBufferPointer { Data(buffer: $0) })),
                elementType: .int64,
                shape: shape
            )
        case "tensor(int32)":
            return try ORTValue(
                tensorData: NSMutableData(data: Data([Int32(1)].withUnsafeBufferPointer { Data(buffer: $0) })),
                elementType: .int32,
                shape: shape
            )
        default:
            throw AIModelProcessingError.unsupportedInputType(metadata.elementType)
        }
    }

    private func resizedPixels(_ image: CGImage, width: Int, height: Int) throws -> [UInt8] {
        var bytes = [UInt8](repeating: 0, count: width * height * 4)
        let success = bytes.withUnsafeMutableBytes { storage -> Bool in
            guard let context = CGContext(
                data: storage.baseAddress,
                width: width,
                height: height,
                bitsPerComponent: 8,
                bytesPerRow: width * 4,
                space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            ) else { return false }
            context.interpolationQuality = .high
            context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
            return true
        }
        guard success else { throw AIModelProcessingError.imagePreparation }
        return bytes
    }

    private func fillPixels(
        _ destination: inout [UInt8],
        first: [UInt8],
        second: [UInt8]?,
        channelsFirst: Bool,
        channels: Int,
        width: Int,
        height: Int
    ) {
        for y in 0..<height {
            for x in 0..<width {
                for channel in 0..<channels {
                    let source = channel >= 3 ? (second ?? first) : first
                    let colorChannel = channel >= 3 ? channel - 3 : channel
                    let value: UInt8
                    if channels == 1 {
                        let offset = (y * width + x) * 4
                        value = UInt8((Double(source[offset]) * 0.299
                            + Double(source[offset + 1]) * 0.587
                            + Double(source[offset + 2]) * 0.114).rounded())
                    } else if channels == 4 && colorChannel == 3 {
                        value = 255
                    } else {
                        value = source[(y * width + x) * 4 + colorChannel]
                    }
                    let indices = channelsFirst ? [0, channel, y, x] : [0, y, x, channel]
                    let linear = channelsFirst
                        ? ((indices[0] * channels + indices[1]) * height + indices[2]) * width + indices[3]
                        : ((indices[0] * height + indices[1]) * width + indices[2]) * channels + indices[3]
                    destination[linear] = value
                }
            }
        }
    }

    private func fillPixels(
        _ destination: inout [Float],
        first: [UInt8],
        second: [UInt8]?,
        channelsFirst: Bool,
        channels: Int,
        width: Int,
        height: Int
    ) {
        for y in 0..<height {
            for x in 0..<width {
                for channel in 0..<channels {
                    let source = channel >= 3 ? (second ?? first) : first
                    let colorChannel = channel >= 3 ? channel - 3 : channel
                    let value: Float
                    if channels == 1 {
                        let offset = (y * width + x) * 4
                        value = (Float(source[offset]) * 0.299
                            + Float(source[offset + 1]) * 0.587
                            + Float(source[offset + 2]) * 0.114) / 255
                    } else if channels == 4 && colorChannel == 3 {
                        value = 1
                    } else {
                        value = Float(source[(y * width + x) * 4 + colorChannel]) / 255
                    }
                    let linear = channelsFirst
                        ? (channel * height + y) * width + x
                        : (y * width + x) * channels + channel
                    destination[linear] = value
                }
            }
        }
    }

    private static func image(from output: ORTValue) throws -> CGImage {
        let info = try output.tensorTypeAndShapeInfo()
        let shape = info.shape.map(\.intValue)
        guard shape.count == 4 else { throw AIModelProcessingError.unsupportedOutputShape }
        let channelsFirst = [1, 3, 4].contains(shape[1])
        let channels = channelsFirst ? shape[1] : shape[3]
        let height = channelsFirst ? shape[2] : shape[1]
        let width = channelsFirst ? shape[3] : shape[2]
        guard width > 0, height > 0, [1, 3, 4].contains(channels) else {
            throw AIModelProcessingError.unsupportedOutputShape
        }

        let data = try output.tensorData()
        let count = width * height * channels
        var values = [Float](repeating: 0, count: count)
        let elementType = info.elementType.rawValue
        switch elementType {
        case 1:
            guard data.length >= count * MemoryLayout<Float>.size else { throw AIModelProcessingError.invalidOutputData }
            let pointer = data.bytes.bindMemory(to: Float.self, capacity: count)
            values = Array(UnsafeBufferPointer(start: pointer, count: count))
        case 10:
            guard data.length >= count * MemoryLayout<UInt16>.size else { throw AIModelProcessingError.invalidOutputData }
            let pointer = data.bytes.bindMemory(to: UInt16.self, capacity: count)
            values = (0..<count).map { Float(Float16(bitPattern: pointer[$0])) }
        case 3:
            guard data.length >= count else { throw AIModelProcessingError.invalidOutputData }
            let pointer = data.bytes.bindMemory(to: UInt8.self, capacity: count)
            values = (0..<count).map { Float(pointer[$0]) / 255 }
        default:
            throw AIModelProcessingError.unsupportedOutputType(elementType)
        }

        let minimum = values.min() ?? 0
        let maximum = values.max() ?? 1
        func normalized(_ value: Float) -> Float {
            if minimum < -0.05 && maximum <= 1.5 { return (value + 1) * 0.5 }
            if maximum > 1.5 { return value / 255 }
            return value
        }

        var rgba = [UInt8](repeating: 255, count: width * height * 4)
        for pixel in 0..<(width * height) {
            for channel in 0..<3 {
                let sourceChannel = min(channel, channels - 1)
                let sourceIndex = channelsFirst
                    ? sourceChannel * width * height + pixel
                    : pixel * channels + sourceChannel
                let value = min(max(normalized(values[sourceIndex]), 0), 1)
                rgba[pixel * 4 + channel] = UInt8((value * 255).rounded())
            }
        }
        guard let image = rgba.withUnsafeMutableBytes({ storage -> CGImage? in
            guard let context = CGContext(
                data: storage.baseAddress,
                width: width,
                height: height,
                bitsPerComponent: 8,
                bytesPerRow: width * 4,
                space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            ) else { return nil }
            return context.makeImage()
        }) else {
            throw AIModelProcessingError.imagePreparation
        }
        return image
    }
}

private enum AIModelProcessingError: LocalizedError {
    case runtimeUnavailable
    case unsupportedRuntime
    case modelNotBundled
    case inputFrameMissing
    case unsupportedInputShape
    case unsupportedInputType(String)
    case missingOutput
    case unsupportedOutputShape
    case invalidOutputData
    case unsupportedOutputType(Int32)
    case imagePreparation

    var errorDescription: String? {
        switch self {
        case .runtimeUnavailable: return "ONNX Runtime could not be initialized."
        case .unsupportedRuntime: return "The installed model format has no compatible runtime backend."
        case .modelNotBundled: return "This model is not bundled or downloaded on this device."
        case .inputFrameMissing: return "Select the required source frame or frames."
        case .unsupportedInputShape: return "This model uses an input tensor shape that VANTA does not support yet."
        case .unsupportedInputType(let type): return "VANTA does not support the model input type \(type)."
        case .missingOutput: return "The model did not return an output tensor."
        case .unsupportedOutputShape: return "The model returned an unsupported output shape."
        case .invalidOutputData: return "The model returned an incomplete output tensor."
        case .unsupportedOutputType(let type): return "VANTA does not support the model output element type \(type)."
        case .imagePreparation: return "VANTA could not prepare the image for inference."
        }
    }
}
