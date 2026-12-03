import Combine
import CoreGraphics
import CoreImage
import CoreML
import CoreVideo
import Foundation

struct BundledAIModel: Decodable, Identifiable {
    let id: String
    let displayName: String
    let runtimePackage: String?
    let conversionStatus: String
}

private struct BundledAIModelManifest: Decodable {
    let models: [BundledAIModel]
}

@MainActor
final class AIModelProcessingService: ObservableObject {
    static let shared = AIModelProcessingService()

    @Published private(set) var models: [BundledAIModel] = []
    @Published private(set) var lastError: String?

    private var loadedModels: [String: MLModel] = [:]
    private let fileManager = FileManager.default
    private let decoder: JSONDecoder = {
        let value = JSONDecoder()
        value.keyDecodingStrategy = .convertFromSnakeCase
        return value
    }()

    private init() {
        reloadManifest()
    }

    var availableModelIDs: [String] {
        models.filter { model in
            guard let path = model.runtimePackage else { return false }
            return fileManager.fileExists(atPath: bundledModelURL(path).path)
        }.map(\.id)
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
        guard let descriptor = models.first(where: { $0.id == modelID }),
              let package = descriptor.runtimePackage else {
            throw AIModelProcessingError.modelNotBundled
        }

        let model = try loadModel(id: modelID, package: package)
        let features = try makeInputFeatures(model: model, frames: frames)
        let provider = try MLDictionaryFeatureProvider(dictionary: features)

        return try await withCheckedThrowingContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                do {
                    let prediction = try model.prediction(from: provider)
                    guard let output = Self.imageOutput(from: prediction, model: model) else {
                        throw AIModelProcessingError.unsupportedOutput
                    }
                    continuation.resume(returning: output)
                } catch {
                    continuation.resume(throwing: error)
                }
            }
        }
    }

    private func loadModel(id: String, package: String) throws -> MLModel {
        if let cached = loadedModels[id] { return cached }
        let sourceURL = bundledModelURL(package)
        guard fileManager.fileExists(atPath: sourceURL.path) else {
            throw AIModelProcessingError.modelNotBundled
        }
        let modelURL: URL
        if sourceURL.pathExtension == "mlmodelc" {
            modelURL = sourceURL
        } else {
            modelURL = try MLModel.compileModel(at: sourceURL)
        }
        let configuration = MLModelConfiguration()
        configuration.computeUnits = .all
        let model = try MLModel(contentsOf: modelURL, configuration: configuration)
        loadedModels[id] = model
        return model
    }

    private func bundledModelURL(_ relativePath: String) -> URL {
        Bundle.main.resourceURL!
            .appendingPathComponent("AIModels", isDirectory: true)
            .appendingPathComponent(relativePath)
    }

    private func makeInputFeatures(model: MLModel, frames: [CGImage]) throws -> [String: MLFeatureValue] {
        guard !frames.isEmpty else { throw AIModelProcessingError.inputFrameMissing }
        let descriptions = model.modelDescription.inputDescriptionsByName
        guard !descriptions.isEmpty else { throw AIModelProcessingError.unsupportedInput }
        let names = descriptions.keys.sorted()
        var result: [String: MLFeatureValue] = [:]
        var frameIndex = 0

        for name in names {
            guard let description = descriptions[name] else { continue }
            switch description.type {
            case .image:
                let frame = frames[min(frameIndex, frames.count - 1)]
                frameIndex += 1
                let buffer = try Self.pixelBuffer(from: frame, width: frame.width, height: frame.height)
                result[name] = MLFeatureValue(pixelBuffer: buffer)
            case .multiArray:
                guard let constraint = description.multiArrayConstraint else {
                    throw AIModelProcessingError.unsupportedInput
                }
                let shape = constraint.shape.map(\.intValue)
                guard shape.count == 4 else {
                    throw AIModelProcessingError.unsupportedInputShape
                }
                let frame = frames[min(frameIndex, frames.count - 1)]
                let paired = frames.count > 1 ? frames[min(frameIndex + 1, frames.count - 1)] : nil
                let channelsFirst = shape[1] == 1 || shape[1] == 3 || shape[1] == 4 || shape[1] == 6
                let channels = channelsFirst ? shape[1] : shape[3]
                let height = channelsFirst ? shape[2] : shape[1]
                let width = channelsFirst ? shape[3] : shape[2]
                guard width > 0, height > 0, [1, 3, 4, 6].contains(channels) else {
                    throw AIModelProcessingError.unsupportedInputShape
                }
                let array = try MLMultiArray(shape: constraint.shape, dataType: constraint.dataType)
                try Self.fill(
                    array,
                    first: frame,
                    second: channels == 6 ? paired : nil,
                    channelsFirst: channelsFirst,
                    channels: channels,
                    width: width,
                    height: height
                )
                result[name] = MLFeatureValue(multiArray: array)
                frameIndex += channels == 6 ? 2 : 1
            case .double:
                result[name] = MLFeatureValue(double: 0.5)
            case .int64:
                result[name] = MLFeatureValue(int64: 1)
            default:
                throw AIModelProcessingError.unsupportedInput
            }
        }
        return result
    }

    private static func pixelBuffer(from image: CGImage, width: Int, height: Int) throws -> CVPixelBuffer {
        var buffer: CVPixelBuffer?
        let attributes: [String: Any] = [
            kCVPixelBufferCGImageCompatibilityKey as String: true,
            kCVPixelBufferCGBitmapContextCompatibilityKey as String: true
        ]
        let status = CVPixelBufferCreate(
            kCFAllocatorDefault,
            width,
            height,
            kCVPixelFormatType_32BGRA,
            attributes as CFDictionary,
            &buffer
        )
        guard status == kCVReturnSuccess, let pixelBuffer = buffer else {
            throw AIModelProcessingError.pixelBufferCreation
        }
        CVPixelBufferLockBaseAddress(pixelBuffer, [])
        defer { CVPixelBufferUnlockBaseAddress(pixelBuffer, []) }
        guard let base = CVPixelBufferGetBaseAddress(pixelBuffer),
              let context = CGContext(
                data: base,
                width: width,
                height: height,
                bitsPerComponent: 8,
                bytesPerRow: CVPixelBufferGetBytesPerRow(pixelBuffer),
                space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGBitmapInfo.byteOrder32Little.rawValue | CGImageAlphaInfo.premultipliedFirst.rawValue
              ) else {
            throw AIModelProcessingError.pixelBufferCreation
        }
        context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        return pixelBuffer
    }

    private static func fill(
        _ array: MLMultiArray,
        first: CGImage,
        second: CGImage?,
        channelsFirst: Bool,
        channels: Int,
        width: Int,
        height: Int
    ) throws {
        let firstPixels = try pixels(first, width: width, height: height)
        let secondPixels = try second.map { try pixels($0, width: width, height: height) }
        let strides = array.strides.map(\.intValue)
        guard strides.count == 4 else { throw AIModelProcessingError.unsupportedInputShape }

        for y in 0..<height {
            for x in 0..<width {
                for channel in 0..<channels {
                    let framePixels = channel >= 3 ? (secondPixels ?? firstPixels) : firstPixels
                    let colorChannel = channel >= 3 ? channel - 3 : channel
                    let value: Float
                    if channels == 1 {
                        let offset = (y * width + x) * 4
                        value = (Float(framePixels[offset]) * 0.299
                            + Float(framePixels[offset + 1]) * 0.587
                            + Float(framePixels[offset + 2]) * 0.114) / 255
                    } else {
                        let offset = (y * width + x) * 4 + colorChannel
                        value = Float(framePixels[offset]) / 255
                    }
                    let indices: [Int]
                    if channelsFirst {
                        indices = [0, channel, y, x]
                    } else {
                        indices = [0, y, x, channel]
                    }
                    let linear = zip(indices, strides).reduce(0) { $0 + $1.0 * $1.1 }
                    array[linear] = NSNumber(value: value)
                }
            }
        }
    }

    private static func pixels(_ image: CGImage, width: Int, height: Int) throws -> [UInt8] {
        var bytes = [UInt8](repeating: 0, count: width * height * 4)
        let rendered = bytes.withUnsafeMutableBytes { storage -> Bool in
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
        guard rendered else { throw AIModelProcessingError.pixelBufferCreation }
        return bytes
    }

    private static func imageOutput(from prediction: MLFeatureProvider, model: MLModel) -> CGImage? {
        for name in model.modelDescription.outputDescriptionsByName.keys.sorted() {
            guard let value = prediction.featureValue(for: name) else { continue }
            if let buffer = value.imageBufferValue {
                let image = CIImage(cvPixelBuffer: buffer)
                return CIContext(options: [.useSoftwareRenderer: false]).createCGImage(image, from: image.extent)
            }
            if let array = value.multiArrayValue {
                return image(from: array)
            }
        }
        return nil
    }

    private static func image(from array: MLMultiArray) -> CGImage? {
        let shape = array.shape.map(\.intValue)
        guard shape.count == 4 else { return nil }
        let channelsFirst = shape[1] == 1 || shape[1] == 3 || shape[1] == 4
        let channels = channelsFirst ? shape[1] : shape[3]
        let height = channelsFirst ? shape[2] : shape[1]
        let width = channelsFirst ? shape[3] : shape[2]
        guard width > 0, height > 0, [1, 3, 4].contains(channels) else { return nil }
        let strides = array.strides.map(\.intValue)
        var values = [Float](repeating: 0, count: width * height * channels)
        var minimum = Float.greatestFiniteMagnitude
        var maximum = -Float.greatestFiniteMagnitude
        for y in 0..<height {
            for x in 0..<width {
                for channel in 0..<channels {
                    let indices = channelsFirst ? [0, channel, y, x] : [0, y, x, channel]
                    let linear = zip(indices, strides).reduce(0) { $0 + $1.0 * $1.1 }
                    let value = array[linear].floatValue
                    values[(y * width + x) * channels + channel] = value
                    minimum = min(minimum, value)
                    maximum = max(maximum, value)
                }
            }
        }
        let scale: (Float) -> Float = { value in
            if minimum < -0.05 && maximum <= 1.5 { return (value + 1) * 0.5 }
            if maximum > 1.5 { return value / 255 }
            return value
        }
        var rgba = [UInt8](repeating: 255, count: width * height * 4)
        for pixel in 0..<(width * height) {
            let base = pixel * channels
            let out = pixel * 4
            if channels == 1 {
                let value = UInt8((min(max(scale(values[base]), 0), 1) * 255).rounded())
                rgba[out] = value
                rgba[out + 1] = value
                rgba[out + 2] = value
            } else {
                for channel in 0..<3 {
                    let sourceChannel = min(channel, channels - 1)
                    rgba[out + channel] = UInt8((min(max(scale(values[base + sourceChannel]), 0), 1) * 255).rounded())
                }
            }
        }
        return rgba.withUnsafeMutableBytes { storage in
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
        }
    }
}

private enum AIModelProcessingError: LocalizedError {
    case modelNotBundled
    case inputFrameMissing
    case unsupportedInput
    case unsupportedInputShape
    case unsupportedOutput
    case pixelBufferCreation

    var errorDescription: String? {
        switch self {
        case .modelNotBundled: return "This model has no converted Core ML package in this build."
        case .inputFrameMissing: return "Select the required source frame or frames."
        case .unsupportedInput: return "This model has an input type that VANTA does not support yet."
        case .unsupportedInputShape: return "This model uses an input tensor shape that VANTA cannot process."
        case .unsupportedOutput: return "This model did not return an image tensor."
        case .pixelBufferCreation: return "VANTA could not prepare the image for model inference."
        }
    }
}
