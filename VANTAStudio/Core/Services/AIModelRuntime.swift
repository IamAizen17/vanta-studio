import CoreGraphics
import CoreImage
import CoreML
import CoreVideo
import Foundation

enum AIModelSourceFormat: String, Codable {
    case onnx
    case coreMLModel = "mlmodel"
    case coreMLPackage = "mlpackage"
    case coreMLCompiled = "mlmodelc"
    case execuTorchProgram = "pte"
    case pytorchCheckpoint = "pth"
    case safeTensors = "safetensors"
    case tflite
    case gguf
}

enum AIModelRuntimeEngine: String, Codable {
    case onnxRuntime = "onnxruntime"
    case coreML = "coreml"
    case execuTorch = "executorch"
    case tensorflowLite = "tensorflowlite"
    case llamaCpp = "llama.cpp"
}

struct AIModelRuntimeDescriptor: Identifiable {
    let id: String
    let version: String
    let sourceFormat: AIModelSourceFormat
    let runtimeEngine: AIModelRuntimeEngine
    let fileURL: URL
}

protocol AIModelInferenceSession: AnyObject {
    func predict(images: [CGImage]) async throws -> CGImage
}

protocol AIModelRuntimeBackend {
    var engine: AIModelRuntimeEngine { get }
    func canLoad(_ model: AIModelRuntimeDescriptor) -> Bool
    func load(_ model: AIModelRuntimeDescriptor) async throws -> any AIModelInferenceSession
}

enum AIModelRuntimeError: LocalizedError {
    case unsupportedRuntime(AIModelRuntimeEngine)
    case unsupportedModelFormat(AIModelSourceFormat)
    case missingInputImages
    case incompatibleModelInputs
    case incompatibleModelOutput
    case imageBufferCreation
    case modelFileMissing
    case invalidModelIdentity
    case untrustedModelLocation

    var errorDescription: String? {
        switch self {
        case .unsupportedRuntime(let runtime):
            return "The \(runtime.rawValue) runtime is not installed in this build."
        case .unsupportedModelFormat(let format):
            return "The \(format.rawValue) model format is not supported by the selected runtime."
        case .missingInputImages:
            return "The model requires more input images."
        case .incompatibleModelInputs:
            return "The Core ML model must expose one or more image inputs."
        case .incompatibleModelOutput:
            return "The Core ML model must return an image output."
        case .imageBufferCreation:
            return "VANTA could not create the image buffer required by Core ML."
        case .modelFileMissing:
            return "The selected model file does not exist."
        case .invalidModelIdentity:
            return "The model identifier is invalid."
        case .untrustedModelLocation:
            return "Models can only be loaded from VANTA's bundle or verified model storage."
        }
    }
}

@MainActor
final class AIModelRuntimeRegistry {
    static let shared = AIModelRuntimeRegistry()

    private var backends: [AIModelRuntimeEngine: any AIModelRuntimeBackend] = [:]
    private var sessions: [String: any AIModelInferenceSession] = [:]

    private init() {
        register(CoreMLRuntimeBackend())
    }

    func register(_ backend: any AIModelRuntimeBackend) {
        backends[backend.engine] = backend
    }

    func backend(for descriptor: AIModelRuntimeDescriptor) throws -> any AIModelRuntimeBackend {
        guard let backend = backends[descriptor.runtimeEngine] else {
            throw AIModelRuntimeError.unsupportedRuntime(descriptor.runtimeEngine)
        }
        guard backend.canLoad(descriptor) else {
            throw AIModelRuntimeError.unsupportedModelFormat(descriptor.sourceFormat)
        }
        return backend
    }

    func load(_ descriptor: AIModelRuntimeDescriptor) async throws -> any AIModelInferenceSession {
        let cacheKey = descriptor.id + ":" + descriptor.version + ":" + descriptor.runtimeEngine.rawValue
        if let cached = sessions[cacheKey] {
            return cached
        }
        let selectedBackend = try backend(for: descriptor)
        let session = try await selectedBackend.load(descriptor)
        sessions[cacheKey] = session
        return session
    }

    func releaseSessions() {
        sessions.removeAll()
    }
}

struct CoreMLRuntimeBackend: AIModelRuntimeBackend {
    let engine: AIModelRuntimeEngine = .coreML

    func canLoad(_ model: AIModelRuntimeDescriptor) -> Bool {
        model.runtimeEngine == .coreML
            && [.coreMLModel, .coreMLPackage, .coreMLCompiled].contains(model.sourceFormat)
    }

    func load(_ descriptor: AIModelRuntimeDescriptor) async throws -> any AIModelInferenceSession {
        guard descriptor.id.range(
            of: "^[A-Za-z0-9_-]{1,64}$",
            options: .regularExpression
        ) != nil else {
            throw AIModelRuntimeError.invalidModelIdentity
        }
        guard Self.isTrustedLocation(descriptor.fileURL) else {
            throw AIModelRuntimeError.untrustedModelLocation
        }
        guard FileManager.default.fileExists(atPath: descriptor.fileURL.path) else {
            throw AIModelRuntimeError.modelFileMissing
        }

        let compiledURL: URL
        if descriptor.fileURL.pathExtension == "mlmodelc" {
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
            let versionKey = descriptor.id + "-" + descriptor.version
            guard versionKey.range(
                of: "^[A-Za-z0-9_-]{1,96}$",
                options: .regularExpression
            ) != nil else {
                throw AIModelRuntimeError.invalidModelIdentity
            }
            let destination = compiledRoot.appendingPathComponent(versionKey, isDirectory: true)
            if FileManager.default.fileExists(atPath: destination.path) {
                compiledURL = destination
            } else {
                let temporary = try await MLModel.compileModel(at: descriptor.fileURL)
                do {
                    try FileManager.default.moveItem(at: temporary, to: destination)
                    compiledURL = destination
                } catch {
                    if FileManager.default.fileExists(atPath: destination.path) {
                        compiledURL = destination
                    } else {
                        throw error
                    }
                }
            }
        }

        let configuration = MLModelConfiguration()
        configuration.computeUnits = .all
        let model = try MLModel(contentsOf: compiledURL, configuration: configuration)
        return try CoreMLInferenceSession(model: model)
    }

    private static func isTrustedLocation(_ url: URL) -> Bool {
        let candidate = url.standardizedFileURL.path
        let bundleRoot = Bundle.main.bundleURL.standardizedFileURL.path + "/"
        let supportRoot = FileManager.default.urls(
            for: .applicationSupportDirectory,
            in: .userDomainMask
        )[0].appendingPathComponent("VANTA/Models", isDirectory: true)
            .standardizedFileURL.path + "/"
        return candidate.hasPrefix(bundleRoot) || candidate.hasPrefix(supportRoot)
    }
}

private actor CoreMLInferenceSession: AIModelInferenceSession {
    private let model: MLModel
    private let imageInputNames: [String]
    private let imageOutputName: String
    private let context = CIContext(options: [.cacheIntermediates: false])

    init(model: MLModel) throws {
        let inputs = model.modelDescription.inputDescriptionsByName
            .filter { $0.value.type == .image }
            .map(\.key)
            .sorted()
        guard !inputs.isEmpty else {
            throw AIModelRuntimeError.incompatibleModelInputs
        }
        guard let output = model.modelDescription.outputDescriptionsByName
            .filter({ $0.value.type == .image })
            .map(\.key)
            .sorted()
            .first else {
            throw AIModelRuntimeError.incompatibleModelOutput
        }
        self.model = model
        imageInputNames = inputs
        imageOutputName = output
    }

    func predict(images: [CGImage]) async throws -> CGImage {
        guard !images.isEmpty, images.count >= imageInputNames.count else {
            throw AIModelRuntimeError.missingInputImages
        }

        var features: [String: MLFeatureValue] = [:]
        for (index, name) in imageInputNames.enumerated() {
            let pixelBuffer = try Self.makePixelBuffer(from: images[index])
            features[name] = MLFeatureValue(pixelBuffer: pixelBuffer)
        }

        let provider = try MLDictionaryFeatureProvider(dictionary: features)
        let prediction = try await model.prediction(from: provider)
        guard let pixelBuffer = prediction.featureValue(for: imageOutputName)?.imageBufferValue else {
            throw AIModelRuntimeError.incompatibleModelOutput
        }
        let image = CIImage(cvPixelBuffer: pixelBuffer)
        guard let result = context.createCGImage(image, from: image.extent) else {
            throw AIModelRuntimeError.incompatibleModelOutput
        }
        return result
    }

    private static func makePixelBuffer(from image: CGImage) throws -> CVPixelBuffer {
        var optionalBuffer: CVPixelBuffer?
        let attributes: [CFString: Any] = [
            kCVPixelBufferCGImageCompatibilityKey: true,
            kCVPixelBufferCGBitmapContextCompatibilityKey: true,
            kCVPixelBufferIOSurfacePropertiesKey: [:]
        ]
        let status = CVPixelBufferCreate(
            kCFAllocatorDefault,
            image.width,
            image.height,
            kCVPixelFormatType_32BGRA,
            attributes as CFDictionary,
            &optionalBuffer
        )
        guard status == kCVReturnSuccess, let buffer = optionalBuffer else {
            throw AIModelRuntimeError.imageBufferCreation
        }

        CVPixelBufferLockBaseAddress(buffer, [])
        defer { CVPixelBufferUnlockBaseAddress(buffer, []) }
        guard let baseAddress = CVPixelBufferGetBaseAddress(buffer),
              let colorSpace = CGColorSpace(name: CGColorSpace.sRGB),
              let bitmap = CGContext(
                data: baseAddress,
                width: image.width,
                height: image.height,
                bitsPerComponent: 8,
                bytesPerRow: CVPixelBufferGetBytesPerRow(buffer),
                space: colorSpace,
                bitmapInfo: CGImageAlphaInfo.noneSkipFirst.rawValue
                    | CGBitmapInfo.byteOrder32Little.rawValue
              ) else {
            throw AIModelRuntimeError.imageBufferCreation
        }
        bitmap.interpolationQuality = .high
        bitmap.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        return buffer
    }
}
