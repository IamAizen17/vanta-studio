import XCTest
@testable import VANTAStudio

final class NOVACompressionPlannerTests: XCTestCase {
    func testQualityFirstPreservesMeasuredSourceVideoAndAudioBitrates() {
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

        XCTAssertEqual(plan?.videoBitrate, 10_000_000)
        XCTAssertEqual(plan?.audioBitrate, 320_000)
        XCTAssertEqual(plan?.dimensions, VideoDimensions(width: 1_920, height: 1_080))
    }

    func testQualityFirstDoesNotApplyAggressivePixelRateCeiling() {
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

        XCTAssertEqual(plan?.videoBitrate, 20_000_000)
    }

    func testBalancedProfileUsesLowerBitrateThanQualityFirst() {
        let quality = makePlan(profile: .quality)
        let balanced = makePlan(profile: .balanced)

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

    func testPlatformPresetDurationLimitsAreExplicit() {
        XCTAssertEqual(EncodingPresetCatalog.preset(for: "whatsapp-status-hd").maximumDuration, 29)
        XCTAssertEqual(EncodingPresetCatalog.preset(for: "whatsapp-status-full").maximumDuration, 89)
        XCTAssertEqual(EncodingPresetCatalog.preset(for: "whatsapp-status-compatible").maximumDuration, 59)
        XCTAssertEqual(EncodingPresetCatalog.preset(for: "whatsapp-status-hd").maximumEstimatedOutputBytes, 15_800_000)
        XCTAssertNil(EncodingPresetCatalog.preset(for: "youtube-1080-sdr").maximumDuration)
    }
}
