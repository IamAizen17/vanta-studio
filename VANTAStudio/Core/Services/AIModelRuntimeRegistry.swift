import CoreGraphics
import CoreImage
import CoreML
import Foundation

actor AIModelRuntimeRegistry {
    static let shared = AIModelRuntimeRegistry()

    private var sessions: [String: any AIModelInferenceSession] = [:]

    private init() {}

    func load(_ descriptor: AIModelRuntimeDescriptor) async throws -> any AIModelInferenceSession {
        let key = "\(descriptor.runtimeEngine.rawValue):\(descriptor.id):\(descriptor.version)"
        if let cached = sessions[key] {
            return cached
        }

        let session: any AIModelInferenceSession
        switch descriptor.runtimeEngine {
        case .coreML:
            guard [.mlmodel, .mlpackage, .mlmodelc].contains(descriptor.sourceFormat) else {
                throw AIModelRuntimeError.unsupportedFormat(descriptor.sourceFormat, descriptor.runtimeEngine)
            }
            session = try CoreMLImageInferenceSession(descriptor: descriptor)
        case .onnxRuntime, .execuTorch, .tensorflowLite, .llamaCpp:
            throw AIModelRuntimeError.unsupportedFormat(descriptor.sourceFormat, descriptor.runtimeEngine)
        }

        sessions[key] = session
        return session
    }

    func releaseSessions() {
        sessions.removeAll()
    }
}

private final class CoreMLImageInferenceSession: AIModelInferenceSession {
    private let model: MLModel
    private let context = CIContext(options: [.useSoftwareRenderer: false])

    init(descriptor: AIModelRuntimeDescriptor) throws {
        guard FileManager.default.fileExists(atPath: descriptor.fileURL.path) else {
            throw AIModelRuntimeError.invalidModelURL
        }

        let compiledURL: URL
        if descriptor.sourceFormat == .mlmodelc {
            compiledURL = descriptor.fileURL
        } else {
            let compiledRoot = FileManager.default.urls(
                for: .applicationSupportDirectory,
                in: .userDomainMask
            )[0].appendingPathComponent("VANTA/CompiledModels", isDirectory: true)
            try FileManager.default.createDirectory(
                at: compiledRoot,
                withIntermediateDirectories: true
            )
            let target = compiledRoot.appendingPathComponent(
                "\(descriptor.id)-\(descriptor.version).mlmodelc",
                isDirectory: true
            )
            if FileManager.default.fileExists(atPath: target.path) {
                compiledURL = target
            } else {
                let generated = try MLModel.compileModel(at: descriptor.fileURL)
                try FileManager.default.moveItem(at: generated, to: target)
                compiledURL = target
            }
        }

        let configuration = MLModelConfiguration()
        configuration.computeUnits = .all
        model = try MLModel(contentsOf: compiledURL, configuration: configuration)
    }

    func predict(images: [CGImage]) async throws -> CGImage {
        guard !images.isEmpty else {
            throw AIModelRuntimeError.missingInputImages
        }

        let imageInputs = model.modelDescription.inputDescriptionsByName
            .filter { $0.value.type == .image }
            .sorted { $0.key < $1.key }
        guard !imageInputs.isEmpty else {
            throw AIModelRuntimeError.unsupportedCoreMLInput
        }

        var features: [String: MLFeatureValue] = [:]
        for (index, input) in imageInputs.enumerated() {
            let image = images[min(index, images.count - 1)]
            let constraint = input.value.imageConstraint
            features[input.key] = MLFeatureValue(
                cgImage: image,
                pixelsWide: constraint?.pixelsWide ?? image.width,
                pixelsHigh: constraint?.pixelsHigh ?? image.height,
                options: [:]
            )
        }

        let provider = try MLDictionaryFeatureProvider(dictionary: features)
        let prediction = try model.prediction(from: provider)
        for name in model.modelDescription.outputDescriptionsByName.keys.sorted() {
            guard let value = prediction.featureValue(for: name),
                  let pixelBuffer = value.imageBufferValue else {
                continue
            }
            let ciImage = CIImage(cvPixelBuffer: pixelBuffer)
            if let output = context.createCGImage(ciImage, from: ciImage.extent.integral) {
                return output
            }
        }
        throw AIModelRuntimeError.unsupportedCoreMLOutput
    }
}
