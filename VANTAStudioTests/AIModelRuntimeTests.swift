import XCTest
@testable import VANTAStudio

final class AIModelMemoryManagerTests: XCTestCase {
    func testCacheLimitRespondsToMemoryPressure() {
        let manager = AIModelMemoryManager.shared
        manager.setCacheLimit(bytes: 32 * 1024 * 1024)
        XCTAssertEqual(manager.cacheLimitBytes, 32 * 1024 * 1024)

        manager.handleMemoryPressure()
        XCTAssertEqual(manager.cacheLimitBytes, 16 * 1024 * 1024)

        manager.resetCacheLimit()
        XCTAssertEqual(manager.cacheLimitBytes, 64 * 1024 * 1024)
    }
}

@MainActor
final class AIModelRuntimeRegistryTests: XCTestCase {
    func testCoreMLBackendAcceptsCoreMLModelArtifacts() throws {
        let descriptor = AIModelRuntimeDescriptor(
            id: "test_model",
            version: "1",
            sourceFormat: .pth,
            runtimeFormat: .mlmodel,
            runtimeEngine: .coreML,
            fileURL: URL(fileURLWithPath: "/tmp/test.mlmodel")
        )

        let backend = try AIModelRuntimeRegistry.shared.backend(for: descriptor)
        XCTAssertEqual(backend.engine, .coreML)
    }

    func testCoreMLBackendRejectsONNXArtifacts() {
        let descriptor = AIModelRuntimeDescriptor(
            id: "test_model",
            version: "1",
            sourceFormat: .onnx,
            runtimeFormat: .onnx,
            runtimeEngine: .coreML,
            fileURL: URL(fileURLWithPath: "/tmp/test.onnx")
        )

        XCTAssertThrowsError(try AIModelRuntimeRegistry.shared.backend(for: descriptor))
    }

    func testUnregisteredRuntimeIsRejected() {
        let descriptor = AIModelRuntimeDescriptor(
            id: "test_model",
            version: "1",
            sourceFormat: .safetensors,
            runtimeFormat: .pte,
            runtimeEngine: .execuTorch,
            fileURL: URL(fileURLWithPath: "/tmp/test.pte")
        )

        XCTAssertThrowsError(try AIModelRuntimeRegistry.shared.backend(for: descriptor))
    }
}
