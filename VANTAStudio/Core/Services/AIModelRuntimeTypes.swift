import CoreGraphics
import Foundation

enum AIModelSourceFormat: String, CaseIterable, Sendable {
    case onnx
    case ort
    case mlmodel
    case mlpackage
    case mlmodelc
    case pte
    case pt
    case pth
    case pytorch
    case safetensors
    case tflite
    case gguf
}

enum AIModelRuntimeEngine: String, CaseIterable, Sendable {
    case onnxRuntime = "onnxruntime"
    case coreML = "coreml"
    case execuTorch = "executorch"
    case tensorflowLite = "tensorflowlite"
    case llamaCpp = "llamacpp"
}

struct AIModelRuntimeDescriptor: Sendable {
    let id: String
    let version: String
    let sourceFormat: AIModelSourceFormat
    let runtimeFormat: AIModelSourceFormat
    let runtimeEngine: AIModelRuntimeEngine
    let fileURL: URL
}

protocol AIModelInferenceSession {
    func predict(images: [CGImage]) async throws -> CGImage
}

enum AIModelRuntimeError: LocalizedError {
    case unsupportedRuntime(AIModelRuntimeEngine)
    case unsupportedModelFormat(AIModelSourceFormat)
    case invalidModelIdentity
    case untrustedModelLocation
    case modelFileMissing
    case incompatibleModelInputs
    case incompatibleModelOutput
    case missingInputImages
    case imageBufferCreation

    var errorDescription: String? {
        switch self {
        case .unsupportedRuntime(let engine):
            return "The \(engine.rawValue) inference backend is not installed."
        case .unsupportedModelFormat(let format):
            return "The \(format.rawValue) runtime artifact is not supported by this backend."
        case .invalidModelIdentity:
            return "The model identity or version contains unsupported characters."
        case .untrustedModelLocation:
            return "The model is outside VANTA's verified model storage locations."
        case .modelFileMissing:
            return "The verified model file is missing."
        case .incompatibleModelInputs:
            return "This Core ML model does not expose supported image inputs."
        case .incompatibleModelOutput:
            return "This Core ML model does not expose a supported image output."
        case .missingInputImages:
            return "At least one input image is required."
        case .imageBufferCreation:
            return "VANTA could not create an image buffer for Core ML inference."
        }
    }
}
