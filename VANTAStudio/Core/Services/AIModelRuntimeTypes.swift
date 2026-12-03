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
    case safetensors
    case tflite
    case gguf
}

enum AIModelRuntimeEngine: String, Sendable {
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
    let runtimeEngine: AIModelRuntimeEngine
    let fileURL: URL
}

protocol AIModelInferenceSession {
    func predict(images: [CGImage]) async throws -> CGImage
}

enum AIModelRuntimeError: LocalizedError {
    case unsupportedFormat(AIModelSourceFormat, AIModelRuntimeEngine)
    case missingInputImages
    case unsupportedCoreMLInput
    case unsupportedCoreMLOutput
    case invalidModelURL

    var errorDescription: String? {
        switch self {
        case .unsupportedFormat(let format, let engine):
            return "The \(format.rawValue) model is not supported by the \(engine.rawValue) backend yet."
        case .missingInputImages:
            return "At least one input image is required."
        case .unsupportedCoreMLInput:
            return "This Core ML model does not expose supported image inputs."
        case .unsupportedCoreMLOutput:
            return "This Core ML model does not expose a supported image output."
        case .invalidModelURL:
            return "The model file could not be compiled or loaded."
        }
    }
}
