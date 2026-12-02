import XCTest
@testable import VANTAStudio

final class EngineContractTests: XCTestCase {
    func testValidH264AACConfigurationPassesAgainstReportedCapabilities() {
        let configuration = makeConfiguration()
        let issues = EncodingConfigurationValidator.validate(
            configuration,
            capabilities: makeCapabilities(),
            source: makeInspection()
        )

        XCTAssertTrue(issues.isEmpty)
    }

    func testUnsupportedVideoCodecIsRejected() {
        let issues = EncodingConfigurationValidator.validate(
            makeConfiguration(videoCodec: .hevc),
            capabilities: makeCapabilities(),
            source: makeInspection()
        )

        XCTAssertEqual(issues, [.unsupportedVideoCodec])
    }

    func testInvalidAndOddOutputDimensionsAreRejected() {
        let issues = EncodingConfigurationValidator.validate(
            makeConfiguration(dimensions: VideoDimensions(width: 1_921, height: 1_080)),
            capabilities: makeCapabilities(),
            source: makeInspection()
        )

        XCTAssertEqual(issues, [.invalidOutputDimensions])
    }

    func testOutputDimensionsAboveEngineLimitsAreRejected() {
        let issues = EncodingConfigurationValidator.validate(
            makeConfiguration(dimensions: VideoDimensions(width: 4_096, height: 2_160)),
            capabilities: makeCapabilities(),
            source: makeInspection()
        )

        XCTAssertEqual(issues, [.outputDimensionsExceedCapabilities])
    }

    func testInvalidBitrateIsRejected() {
        let issues = EncodingConfigurationValidator.validate(
            makeConfiguration(bitrate: 0),
            capabilities: makeCapabilities(),
            source: makeInspection()
        )

        XCTAssertEqual(issues, [.invalidVideoBitrate])
    }

    func testBitrateAboveEngineLimitIsRejected() {
        let issues = EncodingConfigurationValidator.validate(
            makeConfiguration(bitrate: 60_000_000),
            capabilities: makeCapabilities(),
            source: makeInspection()
        )

        XCTAssertEqual(issues, [.invalidVideoBitrate])
    }

    func testFrameRateAboveEngineLimitIsRejected() {
        let issues = EncodingConfigurationValidator.validate(
            makeConfiguration(frameRate: VideoFrameRate(numerator: 60, denominator: 1)),
            capabilities: makeCapabilities(),
            source: makeInspection()
        )

        XCTAssertEqual(issues, [.frameRateExceedsCapabilities])
    }

    func testInvalidFrameRateIsRejected() {
        let issues = EncodingConfigurationValidator.validate(
            makeConfiguration(frameRate: VideoFrameRate(numerator: 30, denominator: 0)),
            capabilities: makeCapabilities(),
            source: makeInspection()
        )

        XCTAssertEqual(issues, [.invalidFrameRate])
    }

    func testAudioPassthroughRequiresAnAudioTrack() {
        let issues = EncodingConfigurationValidator.validate(
            makeConfiguration(audioMode: .passthrough),
            capabilities: makeCapabilities(),
            source: makeInspection(audioTracks: [])
        )

        XCTAssertEqual(issues, [.passthroughRequiresAudio])
    }

    func testInvalidCapabilitySnapshotIsRejectedBeforeConfigurationChecks() {
        let capabilities = makeCapabilities(
            hardwareVideoCodecs: [.hevc],
            supportedVideoCodecs: [.h264]
        )
        let issues = EncodingConfigurationValidator.validate(
            makeConfiguration(),
            capabilities: capabilities,
            source: makeInspection()
        )

        XCTAssertEqual(issues, [.invalidEngineCapabilities])
    }

    func testEncodingJobStateAllowsExpectedLifecycle() {
        XCTAssertTrue(EncodingJobState.queued.canTransition(to: .preparing))
        XCTAssertTrue(EncodingJobState.preparing.canTransition(to: .scanning))
        XCTAssertTrue(EncodingJobState.scanning.canTransition(to: .encoding))
        XCTAssertTrue(EncodingJobState.encoding.canTransition(to: .finalizing))
        XCTAssertTrue(EncodingJobState.finalizing.canTransition(to: .verifying))
        XCTAssertTrue(EncodingJobState.verifying.canTransition(to: .completed))
    }

    func testEncodingJobStateRejectsIllegalAndTerminalTransitions() {
        XCTAssertFalse(EncodingJobState.queued.canTransition(to: .completed))
        XCTAssertFalse(EncodingJobState.scanning.canTransition(to: .finalizing))
        XCTAssertFalse(EncodingJobState.completed.canTransition(to: .failed))
        XCTAssertFalse(EncodingJobState.cancelled.canTransition(to: .encoding))
        XCTAssertTrue(EncodingJobState.failed.isTerminal)
        XCTAssertTrue(EncodingJobState.cancelled.isTerminal)
        XCTAssertTrue(EncodingJobState.completed.isTerminal)
    }

    func testProgressRejectsNonFiniteOrOutOfRangeFractions() {
        XCTAssertTrue(EncodingProgress(
            fractionCompleted: 0.5,
            framesPerSecond: 30,
            estimatedTimeRemaining: 10,
            encodedBytes: 1_024
        ).hasValidFraction)

        XCTAssertFalse(EncodingProgress(
            fractionCompleted: .infinity,
            framesPerSecond: nil,
            estimatedTimeRemaining: nil,
            encodedBytes: nil
        ).hasValidFraction)

        XCTAssertFalse(EncodingProgress(
            fractionCompleted: 1.1,
            framesPerSecond: nil,
            estimatedTimeRemaining: nil,
            encodedBytes: nil
        ).hasValidFraction)

        XCTAssertFalse(EncodingProgress(
            fractionCompleted: nil,
            framesPerSecond: nil,
            estimatedTimeRemaining: nil,
            encodedBytes: nil
        ).hasValidFraction)
    }

    private func makeConfiguration(
        videoCodec: EngineVideoCodec = .h264,
        audioMode: AudioEncodingMode = .aac,
        bitrate: Int = 8_000_000,
        dimensions: VideoDimensions? = VideoDimensions(width: 1_920, height: 1_080),
        frameRate: VideoFrameRate? = VideoFrameRate(numerator: 30, denominator: 1)
    ) -> EncodingConfiguration {
        EncodingConfiguration(
            container: .mp4,
            videoCodec: videoCodec,
            audioMode: audioMode,
            averageVideoBitrate: bitrate,
            outputDimensions: dimensions,
            outputFrameRate: frameRate
        )
    }

    private func makeCapabilities(
        hardwareVideoCodecs: Set<EngineVideoCodec> = [],
        supportedVideoCodecs: Set<EngineVideoCodec> = [.h264]
    ) -> EngineCapabilities {
        EngineCapabilities(
            engineIdentifier: "vanta.test.engine",
            engineVersion: "1.0",
            supportedContainers: [.mp4],
            supportedVideoCodecs: supportedVideoCodecs,
            supportedAudioModes: [.none, .aac, .passthrough],
            hardwareVideoCodecs: hardwareVideoCodecs,
            maximumWidth: 3_840,
            maximumHeight: 2_160,
            maximumVideoBitrate: 50_000_000,
            maximumFrameRate: VideoFrameRate(numerator: 30, denominator: 1),
            maximumConcurrentJobs: 1
        )
    }

    private func makeInspection(audioTracks: [AudioTrackInspection] = [
        AudioTrackInspection(id: 0, codec: "AAC", channelCount: 2, sampleRate: 48_000)
    ]) -> MediaInspection {
        MediaInspection(
            duration: 60,
            width: 1_920,
            height: 1_080,
            frameRate: 30,
            videoCodec: "H.264",
            fileExtension: "MP4",
            audioTracks: audioTracks,
            thumbnailURL: nil
        )
    }
}
