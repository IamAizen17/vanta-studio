import XCTest
@testable import VANTAStudio

final class NOVACompressionPlannerTests: XCTestCase {
    func testStandardCompressionAppliesResolutionAwareVideoBitrateAndPreservesAudioTarget() {
        let plan = NOVACompressionPlanner.makePlan(
            sourceFileSize: 100_000_000,
            duration: 60,
            sourceDimensions: VideoDimensions(width: 1_920, height: 1_080),
            frameRate: 30,
            audioTrackCount: 1,
            profile: .quality,
            resolution: .original,
            sourceVideoBitrate: 10_000_000,
            sourceAudioBitrate: 320_000,
            audioChannelCount: 2
        )

        XCTAssertEqual(plan?.videoBitrate, 8_709_120)
        XCTAssertEqual(plan?.audioBitrate, 320_000)
        XCTAssertEqual(plan?.dimensions, VideoDimensions(width: 1_920, height: 1_080))
    }

    func testStandardCompressionUsesPixelRateCeiling() {
        let plan = NOVACompressionPlanner.makePlan(
            sourceFileSize: 200_000_000,
            duration: 60,
            sourceDimensions: VideoDimensions(width: 1_920, height: 1_080),
            frameRate: 30,
            audioTrackCount: 0,
            profile: .quality,
            resolution: .original,
            sourceVideoBitrate: 20_000_000
        )

        XCTAssertEqual(plan?.videoBitrate, 8_709_120)
    }

    func testLowerOutputFrameRateReducesTargetBitrateAndEstimatedSize() {
        let source = NOVACompressionPlanner.makePlan(
            sourceFileSize: 100_000_000,
            duration: 60,
            sourceDimensions: VideoDimensions(width: 1_920, height: 1_080),
            frameRate: 30,
            audioTrackCount: 0,
            profile: .quality,
            resolution: .original,
            sourceVideoBitrate: 10_000_000
        )
        let reduced = NOVACompressionPlanner.makePlan(
            sourceFileSize: 100_000_000,
            duration: 60,
            sourceDimensions: VideoDimensions(width: 1_920, height: 1_080),
            frameRate: 30,
            audioTrackCount: 0,
            profile: .quality,
            resolution: .original,
            outputFrameRate: 24,
            sourceVideoBitrate: 10_000_000
        )

        XCTAssertNotNil(source)
        XCTAssertNotNil(reduced)
        XCTAssertEqual(reduced?.videoBitrate, Int((Double(source?.videoBitrate ?? 0) * 0.8).rounded()))
        XCTAssertLessThan(reduced?.estimatedOutputBytes ?? Int64.max, source?.estimatedOutputBytes ?? 0)
    }

    func testHEVCTargetsLowerBitrateThanH264ForComparableQuality() {
        let h264 = NOVACompressionPlanner.makePlan(
            sourceFileSize: 100_000_000,
            duration: 60,
            sourceDimensions: VideoDimensions(width: 1_920, height: 1_080),
            frameRate: 30,
            audioTrackCount: 1,
            profile: .quality,
            resolution: .original,
            videoCodec: .h264,
            sourceVideoBitrate: 10_000_000,
            sourceAudioBitrate: 192_000
        )
        let hevc = NOVACompressionPlanner.makePlan(
            sourceFileSize: 100_000_000,
            duration: 60,
            sourceDimensions: VideoDimensions(width: 1_920, height: 1_080),
            frameRate: 30,
            audioTrackCount: 1,
            profile: .quality,
            resolution: .original,
            videoCodec: .hevc,
            sourceVideoBitrate: 10_000_000,
            sourceAudioBitrate: 192_000
        )

        XCTAssertNotNil(h264)
        XCTAssertNotNil(hevc)
        XCTAssertEqual(hevc?.videoBitrate, Int((Double(h264?.videoBitrate ?? 0) * 0.70).rounded()))
        XCTAssertLessThan(hevc?.estimatedOutputBytes ?? Int64.max, h264?.estimatedOutputBytes ?? 0)
    }

    func testBalancedProfileUsesLowerBitrateThanStandard() {
        let quality = makePlan(profile: .quality)
        let balanced = makePlan(profile: .balanced)

        XCTAssertEqual(balanced?.videoBitrate, 7_464_960)
        XCTAssertGreaterThan(quality?.videoBitrate ?? 0, balanced?.videoBitrate ?? 0)
    }

    func testResolutionNeverUpscalesSource() {
        let plan = NOVACompressionPlanner.makePlan(
            sourceFileSize: 20_000_000,
            duration: 60,
            sourceDimensions: VideoDimensions(width: 1_280, height: 720),
            frameRate: 30,
            audioTrackCount: 1,
            profile: .quality,
            resolution: .p1080
        )

        XCTAssertEqual(plan?.dimensions, VideoDimensions(width: 1_280, height: 720))
    }

    func testPortraitResolutionPreservesOrientationAndAspectRatio() {
        let plan = NOVACompressionPlanner.makePlan(
            sourceFileSize: 100_000_000,
            duration: 60,
            sourceDimensions: VideoDimensions(width: 1_080, height: 1_920),
            frameRate: 30,
            audioTrackCount: 1,
            profile: .balanced,
            resolution: .p720
        )

        XCTAssertEqual(plan?.dimensions, VideoDimensions(width: 720, height: 1_280))
    }

    func testAudioIsOmittedWhenSourceHasNoAudio() {
        let plan = makePlan(audioTrackCount: 0)

        XCTAssertNil(plan?.audioBitrate)
    }

    func testInvalidSourceDoesNotProducePlan() {
        let plan = NOVACompressionPlanner.makePlan(
            sourceFileSize: 0,
            duration: 60,
            sourceDimensions: VideoDimensions(width: 1_920, height: 1_080),
            frameRate: 30,
            audioTrackCount: 1,
            profile: .quality,
            resolution: .original
        )

        XCTAssertNil(plan)
    }

    private func makePlan(
        profile: NOVACompressionProfile = .quality,
        audioTrackCount: Int = 1
    ) -> NOVACompressionPlan? {
        NOVACompressionPlanner.makePlan(
            sourceFileSize: 100_000_000,
            duration: 60,
            sourceDimensions: VideoDimensions(width: 1_920, height: 1_080),
            frameRate: 30,
            audioTrackCount: audioTrackCount,
            profile: profile,
            resolution: .original
        )
    }

    func testWhatsAppPresetApplies1080pAndBitrateCeilings() {
        let preset = EncodingPresetCatalog.preset(for: "whatsapp-status-hd")
        let plan = NOVACompressionPlanner.makePlan(
            sourceFileSize: 100_000_000,
            duration: 29,
            sourceDimensions: VideoDimensions(width: 1_920, height: 1_080),
            frameRate: 30,
            audioTrackCount: 1,
            profile: preset.profile,
            resolution: preset.resolution,
            sourceVideoBitrate: 10_000_000,
            sourceAudioBitrate: 256_000,
            audioChannelCount: 2,
            maximumVideoBitrate: preset.targetVideoBitrate(frameRate: 30),
            maximumAudioBitrate: preset.maximumAudioBitrate
        )
        XCTAssertEqual(plan?.dimensions, VideoDimensions(width: 1_920, height: 1_080))
        XCTAssertEqual(plan?.videoBitrate, 4_000_000)
        XCTAssertEqual(plan?.audioBitrate, 128_000)
        XCTAssertLessThanOrEqual(plan?.estimatedOutputBytes ?? Int64.max, preset.maximumEstimatedOutputBytes ?? 0)
    }

    func testYouTubePresetUsesHighFrameRateBitrateRecommendation() {
        let preset = EncodingPresetCatalog.preset(for: "youtube-1080-sdr")
        let plan = NOVACompressionPlanner.makePlan(
            sourceFileSize: 200_000_000,
            duration: 60,
            sourceDimensions: VideoDimensions(width: 1_920, height: 1_080),
            frameRate: 60,
            audioTrackCount: 1,
            profile: preset.profile,
            resolution: preset.resolution,
            sourceVideoBitrate: 20_000_000,
            sourceAudioBitrate: 192_000,
            audioChannelCount: 2,
            maximumVideoBitrate: preset.targetVideoBitrate(frameRate: 60),
            maximumAudioBitrate: preset.maximumAudioBitrate
        )
        XCTAssertEqual(plan?.videoBitrate, 12_000_000)
        XCTAssertEqual(plan?.audioBitrate, 192_000)
    }

    func testPlatformPresetsRequireH264WhileGeneralSupportsHEVC() {
        XCTAssertEqual(EncodingPresetPlatform.whatsapp.compatibleVideoCodecs, [.h264])
        XCTAssertEqual(EncodingPresetPlatform.youtube.compatibleVideoCodecs, [.h264])
        XCTAssertTrue(EncodingPresetPlatform.general.compatibleVideoCodecs.contains(.hevc))
    }

    func testPlatformPresetDurationLimitsAreExplicit() {
        XCTAssertEqual(EncodingPresetCatalog.preset(for: "whatsapp-status-hd").maximumDuration, 29)
        XCTAssertEqual(EncodingPresetCatalog.preset(for: "whatsapp-status-full").maximumDuration, 89)
        XCTAssertEqual(EncodingPresetCatalog.preset(for: "whatsapp-status-compatible").maximumDuration, 59)
        XCTAssertEqual(EncodingPresetCatalog.preset(for: "whatsapp-status-hd").maximumEstimatedOutputBytes, 15_800_000)
        XCTAssertNil(EncodingPresetCatalog.preset(for: "youtube-1080-sdr").maximumDuration)
    }

    func testStandardCompressionUsesLowerBitrateAt720pThan1080p() {
        let plan1080 = NOVACompressionPlanner.makePlan(
            sourceFileSize: 200_000_000, duration: 60,
            sourceDimensions: VideoDimensions(width: 1_920, height: 1_080),
            frameRate: 30, audioTrackCount: 0, profile: .quality, resolution: .p1080,
            sourceVideoBitrate: 20_000_000
        )
        let plan720 = NOVACompressionPlanner.makePlan(
            sourceFileSize: 200_000_000, duration: 60,
            sourceDimensions: VideoDimensions(width: 1_920, height: 1_080),
            frameRate: 30, audioTrackCount: 0, profile: .quality, resolution: .p720,
            sourceVideoBitrate: 20_000_000
        )
        XCTAssertEqual(plan1080?.videoBitrate, 8_709_120)
        XCTAssertEqual(plan720?.videoBitrate, 3_870_720)
        XCTAssertGreaterThan(plan1080?.videoBitrate ?? 0, plan720?.videoBitrate ?? 0)
    }

    func testYouTube1440PresetUsesStandardAndHighFrameRateTargets() {
        let preset = EncodingPresetCatalog.preset(for: "youtube-1440-sdr")
        XCTAssertEqual(preset.targetVideoBitrate(frameRate: 30), 16_000_000)
        XCTAssertEqual(preset.targetVideoBitrate(frameRate: 60), 24_000_000)
        let plan = NOVACompressionPlanner.makePlan(
            sourceFileSize: 800_000_000, duration: 60,
            sourceDimensions: VideoDimensions(width: 3_840, height: 2_160),
            frameRate: 60, audioTrackCount: 1, profile: preset.profile,
            resolution: preset.resolution, sourceVideoBitrate: 80_000_000,
            sourceAudioBitrate: 384_000,
            maximumVideoBitrate: preset.targetVideoBitrate(frameRate: 60),
            maximumAudioBitrate: preset.maximumAudioBitrate
        )
        XCTAssertEqual(plan?.dimensions, VideoDimensions(width: 2_560, height: 1_440))
        XCTAssertEqual(plan?.videoBitrate, 24_000_000)
    }

    func testYouTube4KPresetUsesStandardAndHighFrameRateTargets() {
        let preset = EncodingPresetCatalog.preset(for: "youtube-2160-sdr")
        XCTAssertEqual(preset.targetVideoBitrate(frameRate: 30), 40_000_000)
        XCTAssertEqual(preset.targetVideoBitrate(frameRate: 60), 60_000_000)
        let plan = NOVACompressionPlanner.makePlan(
            sourceFileSize: 1_500_000_000, duration: 60,
            sourceDimensions: VideoDimensions(width: 3_840, height: 2_160),
            frameRate: 60, audioTrackCount: 1, profile: preset.profile,
            resolution: preset.resolution, sourceVideoBitrate: 100_000_000,
            sourceAudioBitrate: 384_000,
            maximumVideoBitrate: preset.targetVideoBitrate(frameRate: 60),
            maximumAudioBitrate: preset.maximumAudioBitrate
        )
        XCTAssertEqual(plan?.dimensions, VideoDimensions(width: 3_840, height: 2_160))
        XCTAssertEqual(plan?.videoBitrate, 60_000_000)
    }

}
