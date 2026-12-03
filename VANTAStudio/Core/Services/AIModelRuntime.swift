import CoreGraphics
import CoreImage
import CoreML
import CoreVideo
import Foundation

protocol AIModelRuntimeBackend {
    var engine: AIModelRuntimeEngine { get }
    func canLoad(_ model: AIModelRuntimeDescriptor) -> Bool
    func load(_ model: AIModelRuntimeDescriptor) async throws -> any AIModelInferenceSession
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
            throw AIModelRuntimeError.unsupportedModelFormat(descriptor.runtimeFormat)
        }
        return backend
    }

    func load(_ descriptor: AIModelRuntimeDescriptor) async throws -> any AIModelInferenceSession {
        let cacheKey = descriptor.id + ":" + descriptor.version + ":" + descriptor.runtimeEngine.rawValue + ":" + descriptor.runtimeFormat.rawValue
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
            && [.mlmodel, .mlpackage, .mlmodelc].contains(model.runtimeFormat)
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
            let versionKey = descriptor.id + "-" + descriptor.version + "-" + descriptor.runtimeFormat.rawValue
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
            let sourceImage = images[index]
            let constraint = model.modelDescription.inputDescriptionsByName[name]?.imageConstraint
            let width = constraint.map {
                $0.pixelsWide > 0 ? $0.pixelsWide : sourceImage.width
            } ?? sourceImage.width
            let height = constraint.map {
                $0.pixelsHigh > 0 ? $0.pixelsHigh : sourceImage.height
            } ?? sourceImage.height
            let pixelBuffer = try Self.makePixelBuffer(
                from: sourceImage,
                width: width,
                height: height
            )
            features[name] = MLFeatureValue(pixelBuffer: pixelBuffer)
        }

        let provider = try MLDictionaryFeatureProvider(dictionary: features)
        let prediction = try model.prediction(from: provider)
        guard let pixelBuffer = prediction.featureValue(for: imageOutputName)?.imageBufferValue else {
            throw AIModelRuntimeError.incompatibleModelOutput
        }
        let image = CIImage(cvPixelBuffer: pixelBuffer)
        guard let result = context.createCGImage(image, from: image.extent) else {
            throw AIModelRuntimeError.incompatibleModelOutput
        }
        return result
    }

    private static func makePixelBuffer(from image: CGImage, width: Int, height: Int) throws -> CVPixelBuffer {
        var optionalBuffer: CVPixelBuffer?
        let attributes: [CFString: Any] = [
            kCVPixelBufferCGImageCompatibilityKey: true,
            kCVPixelBufferCGBitmapContextCompatibilityKey: true,
            kCVPixelBufferIOSurfacePropertiesKey: [:]
        ]
        let status = CVPixelBufferCreate(
            kCFAllocatorDefault,
            width,
            height,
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
                width: width,
                height: height,
                bitsPerComponent: 8,
                bytesPerRow: CVPixelBufferGetBytesPerRow(buffer),
                space: colorSpace,
                bitmapInfo: CGImageAlphaInfo.noneSkipFirst.rawValue
                    | CGBitmapInfo.byteOrder32Little.rawValue
              ) else {
            throw AIModelRuntimeError.imageBufferCreation
        }
        bitmap.interpolationQuality = .high
        bitmap.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        return buffer
    }
}
