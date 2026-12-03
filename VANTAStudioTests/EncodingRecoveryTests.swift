import XCTest
@testable import VANTAStudio

final class EncodingRecoveryTests: XCTestCase {
    func testEncodingRequestCanBePersistedAndRestored() throws {
        let request = EncodingRequest(
            jobID: UUID(),
            inputURL: URL(fileURLWithPath: "/tmp/source.mp4"),
            outputURL: URL(fileURLWithPath: "/tmp/output.mp4"),
            configuration: EncodingConfiguration(
                container: .mp4,
                videoCodec: .h264,
                audioMode: .aac,
                encoderMode: .automatic,
                averageVideoBitrate: 8_000_000,
                averageAudioBitrate: 192_000,
                outputDimensions: VideoDimensions(width: 1_920, height: 1_080),
                outputFrameRate: nil
            )
        )
        let record = EncodingRecoveryRecord(
            id: request.jobID,
            request: request,
            state: .interrupted,
            updatedAt: Date(timeIntervalSince1970: 1_800_000_000),
            lastError: "App was terminated"
        )

        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        let data = try encoder.encode(record)

        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let restored = try decoder.decode(EncodingRecoveryRecord.self, from: data)

        XCTAssertEqual(restored.id, request.jobID)
        XCTAssertEqual(restored.request.jobID, request.jobID)
        XCTAssertEqual(restored.request.inputURL, request.inputURL)
        XCTAssertEqual(restored.request.outputURL, request.outputURL)
        XCTAssertEqual(restored.request.configuration, request.configuration)
        XCTAssertEqual(restored.request.engineIdentifier, "nova")
        XCTAssertEqual(restored.state, .interrupted)
        XCTAssertEqual(restored.lastError, "App was terminated")
    }
}
