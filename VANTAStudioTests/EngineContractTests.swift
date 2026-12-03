import XCTest
@testable import VANTAStudio

final class EngineContractTests: XCTestCase {
    func testValidH264AACConfigurationPassesAgainstReportedCapabilities() {
        let issues = EncodingConfigurationValidator.validate(
            makeConfiguration(),
            capabilities: makeCapabilities(),
            source: makeInspection()
        )

        XCTAssertTrue(issues.isEmpty)
    }

    func testUnsupportedVideoCodecIsRejected() {
        XCTAssertEqual(
            validate(makeConfiguration(videoCodec: .hevc)),
            [.unsupportedVideoCodec]
        )
    }

    func testHEVCConfigurationPassesWhenHardwareEncoderIsReported() {
        let capabilities = makeCapabilities(
            hardwareVideoCodecs: [.hevc],
            supportedVideoCodecs: [.h264, .hevc]
        )

        XCTAssertTrue(validate(
            makeConfiguration(videoCodec: .hevc),
            capabilities: capabilities
        ).isEmpty)
    }

    func testExecutionModeMustBeReportedByTheEngine() {
        let capabilities = makeCapabilities(
            supportedExecutionModes: [.automatic]
        )

        XCTAssertEqual(
            validate(makeConfiguration(encoderMode: .software), capabilities: capabilities),
            [.unsupportedExecutionMode]
        )
    }

    func testHardwareModeRequiresReportedHardwareEncoder() {
        XCTAssertEqual(
            validate(makeConfiguration(encoderMode: .hardware)),
            [.hardwareEncoderUnavailable]
        )
    }

    func testHardwareModePassesWhenEncoderIsReported() {
        let capabilities = makeCapabilities(hardwareVideoCodecs: [.h264])

        XCTAssertTrue(validate(
            makeConfiguration(encoderMode: .hardware),
            capabilities: capabilities
        ).isEmpty)
    }

    func testSoftwareModeRequiresReportedSoftwareEncoder() {
        let configuration = makeConfiguration(encoderMode: .software)
        let capabilities = makeCapabilities(hardwareVideoCodecs: [.h264], softwareVideoCodecs: [])

        XCTAssertEqual(validate(configuration, capabilities: capabilities), [.softwareEncoderUnavailable])
    }

    func testInvalidAndOddOutputDimensionsAreRejected() {
        XCTAssertEqual(
            validate(makeConfiguration(dimensions: VideoDimensions(width: 1_921, height: 1_080))),
            [.invalidOutputDimensions]
        )
    }

    func testOutputDimensionsAboveEngineLimitsAreRejected() {
        XCTAssertEqual(
            validate(makeConfiguration(dimensions: VideoDimensions(width: 4_096, height: 2_160))),
            [.outputDimensionsExceedCapabilities]
        )
    }

    func testSourceDimensionsAreCheckedWhenOutputSizeIsUnchanged() {
        let source = makeInspection(width: 4_096, height: 2_160)

        XCTAssertEqual(
            validate(makeConfiguration(dimensions: nil), source: source),
            [.outputDimensionsExceedCapabilities]
        )
    }

    func testInvalidVideoBitrateIsRejected() {
        XCTAssertEqual(validate(makeConfiguration(videoBitrate: 0)), [.invalidVideoBitrate])
    }

    func testVideoBitrateAboveEngineLimitIsRejected() {
        XCTAssertEqual(validate(makeConfiguration(videoBitrate: 60_000_000)), [.invalidVideoBitrate])
    }

    func testMissingAACBitrateIsRejected() {
        XCTAssertEqual(
            validate(makeConfiguration(audioBitrate: nil)),
            [.missingAudioBitrate]
        )
    }

    func testAACBitrateAboveEngineLimitIsRejected() {
        XCTAssertEqual(
            validate(makeConfiguration(audioBitrate: 512_000)),
            [.audioBitrateExceedsCapabilities]
        )
    }

    func testAACEncodingRequiresAnAudioTrack() {
        XCTAssertEqual(
            validate(makeConfiguration(), source: makeInspection(audioTracks: [])),
            [.aacRequiresAudio]
        )
    }

    func testNonAACAudioModeRejectsAnAudioBitrate() {
        XCTAssertEqual(
            validate(makeConfiguration(audioMode: .passthrough, audioBitrate: 192_000)),
            [.unexpectedAudioBitrate]
        )
    }

    func testAudioPassthroughRequiresAnAudioTrack() {
        XCTAssertEqual(
            validate(makeConfiguration(audioMode: .passthrough, audioBitrate: nil), source: makeInspection(audioTracks: [])),
            [.passthroughRequiresAudio]
        )
    }

    func testFrameRateAboveEngineLimitIsRejected() {
        XCTAssertEqual(
            validate(makeConfiguration(frameRate: VideoFrameRate(numerator: 60, denominator: 1))),
            [.frameRateExceedsCapabilities]
        )
    }

    func testSourceFrameRateIsCheckedWhenOutputRateIsUnchanged() {
        XCTAssertEqual(
            validate(makeConfiguration(frameRate: nil), source: makeInspection(frameRate: 60)),
            [.frameRateExceedsCapabilities]
        )
    }

    func testInvalidFrameRateIsRejected() {
        XCTAssertEqual(
            validate(makeConfiguration(frameRate: VideoFrameRate(numerator: 30, denominator: 0))),
            [.invalidFrameRate]
        )
    }

    func testInvalidCapabilitySnapshotIsRejectedBeforeConfigurationChecks() {
        let capabilities = makeCapabilities(
            hardwareVideoCodecs: [.hevc],
            supportedVideoCodecs: [.h264]
        )

        XCTAssertEqual(validate(makeConfiguration(), capabilities: capabilities), [.invalidEngineCapabilities])
    }

    func testCapabilityCodecMustHaveSoftwareOrHardwareImplementation() {
        let capabilities = makeCapabilities(supportedVideoCodecs: [.h264, .hevc])

        XCTAssertEqual(
            validate(makeConfiguration(), capabilities: capabilities),
            [.invalidEngineCapabilities]
        )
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
        XCTAssertTrue(makeProgress(fraction: 0.5).hasValidFraction)
        XCTAssertFalse(makeProgress(fraction: .infinity).hasValidFraction)
        XCTAssertFalse(makeProgress(fraction: 1.1).hasValidFraction)
        XCTAssertFalse(makeProgress(fraction: nil).hasValidFraction)
    }

    func testProgressRejectsInvalidAuxiliaryMetrics() {
        let progress = EncodingProgress(
            fractionCompleted: 0.5,
            framesPerSecond: .infinity,
            estimatedTimeRemaining: -1,
            encodedBytes: -1
        )

        XCTAssertFalse(progress.hasValidMetrics)
    }

    private func validate(
        _ configuration: EncodingConfiguration,
        capabilities: EngineCapabilities? = nil,
        source: MediaInspection? = nil
    ) -> [EncodingValidationIssue] {
        EncodingConfigurationValidator.validate(
            configuration,
            capabilities: capabilities ?? makeCapabilities(),
            source: source ?? makeInspection()
        )
    }

    private func makeConfiguration(
        videoCodec: EngineVideoCodec = .h264,
        audioMode: AudioEncodingMode = .aac,
        encoderMode: EncoderExecutionMode = .automatic,
        videoBitrate: Int = 8_000_000,
        audioBitrate: Int? = 192_000,
        dimensions: VideoDimensions? = VideoDimensions(width: 1_920, height: 1_080),
        frameRate: VideoFrameRate? = VideoFrameRate(numerator: 30, denominator: 1)
    ) -> EncodingConfiguration {
        EncodingConfiguration(
            container: .mp4,
            videoCodec: videoCodec,
            audioMode: audioMode,
            encoderMode: encoderMode,
            averageVideoBitrate: videoBitrate,
            averageAudioBitrate: audioBitrate,
            outputDimensions: dimensions,
            outputFrameRate: frameRate
        )
    }

    private func makeCapabilities(
        hardwareVideoCodecs: Set<EngineVideoCodec> = [],
        softwareVideoCodecs: Set<EngineVideoCodec> = [.h264],
        supportedVideoCodecs: Set<EngineVideoCodec> = [.h264],
        supportedExecutionModes: Set<EncoderExecutionMode> = [.automatic, .software, .hardware]
    ) -> EngineCapabilities {
        EngineCapabilities(
            engineIdentifier: "vanta.test.engine",
            engineVersion: "1.0",
            supportedContainers: [.mp4],
            supportedVideoCodecs: supportedVideoCodecs,
            softwareVideoCodecs: softwareVideoCodecs,
            hardwareVideoCodecs: hardwareVideoCodecs,
            supportedExecutionModes: supportedExecutionModes,
            supportedAudioModes: [.none, .aac, .passthrough],
            maximumWidth: 3_840,
            maximumHeight: 2_160,
            maximumVideoBitrate: 50_000_000,
            maximumAudioBitrate: 320_000,
            maximumFrameRate: VideoFrameRate(numerator: 30, denominator: 1),
            maximumConcurrentJobs: 1
        )
    }

    private func makeInspection(
        width: Int = 1_920,
        height: Int = 1_080,
        frameRate: Double? = 30,
        audioTracks: [AudioTrackInspection] = [
            AudioTrackInspection(id: 0, codec: "AAC", channelCount: 2, sampleRate: 48_000)
        ]
    ) -> MediaInspection {
        MediaInspection(
            duration: 60,
            width: width,
            height: height,
            frameRate: frameRate,
            videoCodec: "H.264",
            fileExtension: "MP4",
            audioTracks: audioTracks,
            thumbnailURL: nil
        )
    }

    private func makeProgress(fraction: Double?) -> EncodingProgress {
        EncodingProgress(
            fractionCompleted: fraction,
            framesPerSecond: nil,
            estimatedTimeRemaining: nil,
            encodedBytes: nil
        )
    }
}
