import CoreGraphics
import Foundation

enum AIModelSourceFormat: String, CaseIterable, Codable, Sendable {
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

enum AIModelRuntimeEngine: String, Codable, Sendable {
    case onnxRuntime = "onnxruntime"
    case coreML = "coreml"
    case execuTorch = "executorch"
    case tensorflowLite = "tensorflowlite"
    case llamaCpp = "llamacpp"
}

struct AIModelRuntimeDescriptor: Identifiable, Sendable {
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
    case unsupportedFormat(AIModelSourceFormat, AIModelRuntimeEngine)
    case unsupportedRuntime(AIModelRuntimeEngine)
    case unsupportedModelFormat(AIModelSourceFormat)
    case missingInputImages
    case unsupportedCoreMLInput
    case unsupportedCoreMLOutput
    case incompatibleModelInputs
    case incompatibleModelOutput
    case imageBufferCreation
    case modelFileMissing
    case invalidModelIdentity
    case untrustedModelLocation
    case invalidModelURL

    var errorDescription: String? {
        switch self {
        case .unsupportedFormat(let format, let engine):
            return "The \(format.rawValue) model is not supported by the \(engine.rawValue) backend yet."
        case .unsupportedRuntime(let runtime):
            return "The \(runtime.rawValue) runtime is not installed in this build."
        case .unsupportedModelFormat(let format):
            return "The \(format.rawValue) model format is not supported by the selected runtime."
        case .missingInputImages:
            return "The model requires more input images."
        case .unsupportedCoreMLInput, .incompatibleModelInputs:
            return "The Core ML model must expose one or more image inputs."
        case .unsupportedCoreMLOutput, .incompatibleModelOutput:
            return "The Core ML model must return an image output."
        case .imageBufferCreation:
            return "VANTA could not create the image buffer required by Core ML."
        case .modelFileMissing:
            return "The selected model file does not exist."
        case .invalidModelIdentity:
            return "The model identifier is invalid."
        case .untrustedModelLocation:
            return "Models can only be loaded from VANTA's bundle or verified model storage."
        case .invalidModelURL:
            return "The model file could not be compiled or loaded."
        }
    }
}
