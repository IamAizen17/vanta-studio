import CoreMedia
import XCTest
@testable import VANTAStudio

final class EncodingRecoveryTests: XCTestCase {
    func testFrameRateDownsamplerDropsFramesBelowTargetInterval() {
        let target = VideoFrameRate(numerator: 24, denominator: 1)
        let first = CMTime(seconds: 0, preferredTimescale: 600)
        let early = CMTime(seconds: 1.0 / 60.0, preferredTimescale: 600)
        let eligible = CMTime(seconds: 1.0 / 24.0, preferredTimescale: 600)

        XCTAssertTrue(VideoFrameRateDownsampler.shouldAppend(
            timestamp: first,
            previousTimestamp: nil,
            targetFrameRate: target
        ))
        XCTAssertFalse(VideoFrameRateDownsampler.shouldAppend(
            timestamp: early,
            previousTimestamp: first,
            targetFrameRate: target
        ))
        XCTAssertTrue(VideoFrameRateDownsampler.shouldAppend(
            timestamp: eligible,
            previousTimestamp: first,
            targetFrameRate: target
        ))
    }

    func testRecoveryRecordPreservesPhotosAssetIdentifier() throws {
        let request = EncodingRequest(
            jobID: UUID(),
            inputURL: URL(fileURLWithPath: "/tmp/source.mp4"),
            outputURL: URL(fileURLWithPath: "/tmp/output.mp4"),
            configuration: EncodingConfiguration(
                container: .mp4,
                videoCodec: .hevc,
                audioMode: .aac,
                encoderMode: .automatic,
                averageVideoBitrate: 5_000_000,
                averageAudioBitrate: 160_000,
                outputDimensions: VideoDimensions(width: 1_920, height: 1_080),
                outputFrameRate: VideoFrameRate(numerator: 24, denominator: 1)
            )
        )
        let record = EncodingRecoveryRecord(
            id: request.jobID,
            request: request,
            state: .completed,
            updatedAt: Date(timeIntervalSince1970: 1_800_000_000),
            lastError: nil,
            photosAssetLocalIdentifier: "asset-id"
        )
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        let data = try encoder.encode(record)
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let restored = try decoder.decode(EncodingRecoveryRecord.self, from: data)

        XCTAssertEqual(restored.photosAssetLocalIdentifier, "asset-id")
        XCTAssertEqual(restored.request.configuration.videoCodec, .hevc)
        XCTAssertEqual(restored.request.configuration.outputFrameRate?.framesPerSecond, 24)
    }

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
