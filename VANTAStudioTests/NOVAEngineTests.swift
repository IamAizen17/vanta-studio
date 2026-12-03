import XCTest
@testable import VANTAStudio

final class NOVAEngineTests: XCTestCase {
    func testRuntimeCapabilitiesHaveConsistentCodecMappings() {
        let capabilities = NOVAEncoderInventory.capabilities()

        XCTAssertEqual(capabilities.engineIdentifier, "nova")
        XCTAssertEqual(capabilities.engineVersion, "0.2.0")
        XCTAssertTrue(capabilities.hasValidIdentity)
        XCTAssertTrue(capabilities.hasValidLimits)
        XCTAssertEqual(
            capabilities.supportedVideoCodecs,
            capabilities.softwareVideoCodecs.union(capabilities.hardwareVideoCodecs)
        )
        XCTAssertEqual(capabilities.maximumConcurrentJobs, 1)
        XCTAssertEqual(capabilities.supportedExecutionModes, [.automatic])

        if !capabilities.supportedVideoCodecs.isEmpty {
            XCTAssertTrue(capabilities.supportedContainers.contains(.mp4))
            XCTAssertTrue(capabilities.supportedAudioModes.contains(.aac))
        } else {
            XCTAssertTrue(capabilities.supportedContainers.isEmpty)
            XCTAssertTrue(capabilities.supportedAudioModes.isEmpty)
        }
    }

    func testNOVADoesNotAdvertiseUnknownCodecTypes() {
        let capabilities = NOVAEncoderInventory.capabilities()

        XCTAssertTrue(capabilities.supportedVideoCodecs.isSubset(of: Set([.h264, .hevc])))
        XCTAssertEqual(
            capabilities.supportedVideoCodecs,
            capabilities.softwareVideoCodecs.union(capabilities.hardwareVideoCodecs)
        )
    }
}
