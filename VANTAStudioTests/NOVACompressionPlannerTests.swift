import XCTest
@testable import VANTAStudio

final class NOVACompressionPlannerTests: XCTestCase {
    func testHighQualityPlanTargetsSmallerOutputThanSourceBitrate() {
        let plan = makePlan(profile: .quality)

        XCTAssertNotNil(plan)
        XCTAssertLessThan(plan!.estimatedOutputBytes, 100_000_000)
        XCTAssertEqual(plan!.dimensions, VideoDimensions(width: 1_920, height: 1_080))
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

    func testQualityFirstPreservesHighSourceAudioBitrate() {
        let plan = NOVACompressionPlanner.makePlan(
            sourceFileSize: 150_000_000,
            duration: 60,
            sourceDimensions: VideoDimensions(width: 1_920, height: 1_080),
            frameRate: 30,
            audioTrackCount: 1,
            profile: .quality,
            resolution: .original,
            sourceVideoBitrate: 18_000_000,
            sourceAudioBitrate: 320_000,
            audioChannelCount: 2
        )

        XCTAssertEqual(plan?.audioBitrate, 320_000)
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
}
