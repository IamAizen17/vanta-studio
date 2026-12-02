import XCTest
@testable import VANTAStudio

final class MediaInspectionTests: XCTestCase {
    func testDurationFormattingUsesMinutesAndSeconds() {
        let inspection = makeInspection(duration: 65.9)

        XCTAssertEqual(inspection.formattedDuration, "1:05")
    }

    func testDurationFormattingIncludesHoursWhenNeeded() {
        let inspection = makeInspection(duration: 3_661)

        XCTAssertEqual(inspection.formattedDuration, "1:01:01")
    }

    func testResolutionUsesDisplayDimensions() {
        let inspection = makeInspection(width: 3_840, height: 2_160)

        XCTAssertEqual(inspection.resolution, "3840 × 2160")
        XCTAssertEqual(inspection.aspectRatio, 16.0 / 9.0, accuracy: 0.0001)
    }

    func testMissingFrameRateIsNotPresentedAsZero() {
        let inspection = makeInspection(frameRate: nil)

        XCTAssertEqual(inspection.formattedFrameRate, "Not reported")
    }

    func testFrameRateFormatting() {
        let inspection = makeInspection(frameRate: 29.97)

        XCTAssertEqual(inspection.formattedFrameRate, "29.97 FPS")
    }

    func testAudioTrackFormattingIncludesCodecChannelsAndSampleRate() {
        let track = AudioTrackInspection(
            id: 0,
            codec: "AAC",
            channelCount: 2,
            sampleRate: 48_000
        )

        XCTAssertEqual(track.formattedDescription, "AAC · 2 ch · 48.0 kHz")
    }

    func testInvalidDurationIsNotFormattedAsAValidTime() {
        let inspection = makeInspection(duration: .infinity)

        XCTAssertEqual(inspection.formattedDuration, "Unknown")
    }

    func testNegativeDurationIsNotFormattedAsAValidTime() {
        let inspection = makeInspection(duration: -1)

        XCTAssertEqual(inspection.formattedDuration, "Unknown")
    }

    func testNonFiniteAudioSampleRateIsOmitted() {
        let track = AudioTrackInspection(
            id: 0,
            codec: "AAC",
            channelCount: 2,
            sampleRate: .infinity
        )

        XCTAssertEqual(track.formattedDescription, "AAC · 2 ch")
    }

    private func makeInspection(
        duration: TimeInterval = 0,
        width: Int = 1_920,
        height: Int = 1_080,
        frameRate: Double? = 30
    ) -> MediaInspection {
        MediaInspection(
            duration: duration,
            width: width,
            height: height,
            frameRate: frameRate,
            videoCodec: "H.264",
            fileExtension: "MP4",
            audioTracks: [],
            thumbnailURL: nil
        )
    }
}
