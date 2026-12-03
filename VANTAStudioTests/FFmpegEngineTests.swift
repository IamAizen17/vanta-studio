import XCTest
import VideoToolbox
@testable import VANTAStudio

final class FFmpegEngineTests: XCTestCase {
    func testH264AACArgumentsIncludeScaleAndFrameRateFilters() {
        let request = makeRequest(
            codec: .h264,
            audioMode: .aac,
            audioBitrate: 192_000,
            dimensions: VideoDimensions(width: 1280, height: 720),
            frameRate: VideoFrameRate(numerator: 30, denominator: 1)
        )
        let arguments = FFmpegCommandBuilder.makeArguments(
            request: request,
            encoderName: "h264_videotoolbox",
            temporaryURL: URL(fileURLWithPath: "/tmp/vanta-output.partial.mp4")
        )

        XCTAssertTrue(arguments.contains("h264_videotoolbox"))
        XCTAssertTrue(arguments.contains("aac"))
        XCTAssertTrue(arguments.contains("192000"))
        XCTAssertEqual(
            arguments[arguments.firstIndex(of: "-vf")! + 1],
            "scale=1280:720:flags=lanczos,fps=30/1"
        )
        XCTAssertTrue(arguments.contains("cfr"))
        XCTAssertTrue(arguments.contains("0:a:0?"))
        XCTAssertTrue(arguments.contains("-map_metadata"))
    }

    func testHEVCArgumentsUseAppleCompatibleSampleEntry() {
        let request = makeRequest(codec: .hevc, audioMode: .none)
        let arguments = FFmpegCommandBuilder.makeArguments(
            request: request,
            encoderName: "hevc_videotoolbox",
            temporaryURL: URL(fileURLWithPath: "/tmp/vanta-output.partial.mp4")
        )

        XCTAssertTrue(arguments.contains("hevc_videotoolbox"))
        XCTAssertEqual(arguments[arguments.firstIndex(of: "-tag:v")! + 1], "hvc1")
        XCTAssertTrue(arguments.contains("-an"))
        XCTAssertFalse(arguments.contains("0:a:0?"))
    }

    func testAudioPassthroughCopiesTheSourceStream() {
        let request = makeRequest(codec: .h264, audioMode: .passthrough)
        let arguments = FFmpegCommandBuilder.makeArguments(
            request: request,
            encoderName: "h264_videotoolbox",
            temporaryURL: URL(fileURLWithPath: "/tmp/vanta-output.partial.mp4")
        )

        XCTAssertTrue(arguments.contains("copy"))
        XCTAssertTrue(arguments.contains("0:a:0?"))
        XCTAssertFalse(arguments.contains("-an"))
    }

    func testFrameRateFilterIsOmittedWhenSourceRateIsPreserved() {
        let request = makeRequest(codec: .h264, audioMode: .none)
        let arguments = FFmpegCommandBuilder.makeArguments(
            request: request,
            encoderName: "h264_videotoolbox",
            temporaryURL: URL(fileURLWithPath: "/tmp/vanta-output.partial.mp4")
        )

        XCTAssertFalse(arguments.contains("-vf"))
        XCTAssertFalse(arguments.contains("-fps_mode"))
    }

    func testRuntimeCapabilitiesWhenNativeRuntimeIsLinked() async throws {
        guard VANTAFFmpegBridge.isAvailable() else {
            throw XCTSkip("The source-built native FFmpeg package is not linked in this test target.")
        }

        let capabilities = try await FFmpegEngine().capabilities()
        XCTAssertEqual(capabilities.engineIdentifier, "ffmpeg")
        XCTAssertEqual(capabilities.engineVersion, "FFmpegKitNext 9.0.2")
        XCTAssertTrue(capabilities.supportedAudioModes.contains(.none))
        XCTAssertTrue(capabilities.supportedAudioModes.contains(.passthrough))
        XCTAssertTrue(capabilities.supportedAudioModes.contains(.aac))
        if !VTIsHardwareEncodeSupported(kCMVideoCodecType_H264) {
            XCTAssertFalse(capabilities.hardwareVideoCodecs.contains(.h264))
        }
        if !VTIsHardwareEncodeSupported(kCMVideoCodecType_HEVC) {
            XCTAssertFalse(capabilities.hardwareVideoCodecs.contains(.hevc))
        }
    }

    private func makeRequest(
        codec: EngineVideoCodec,
        audioMode: AudioEncodingMode,
        audioBitrate: Int? = nil,
        dimensions: VideoDimensions? = nil,
        frameRate: VideoFrameRate? = nil
    ) -> EncodingRequest {
        let configuration = EncodingConfiguration(
            container: .mp4,
            videoCodec: codec,
            audioMode: audioMode,
            encoderMode: .hardware,
            averageVideoBitrate: 8_000_000,
            averageAudioBitrate: audioBitrate,
            outputDimensions: dimensions,
            outputFrameRate: frameRate
        )
        return EncodingRequest(
            jobID: UUID(),
            inputURL: URL(fileURLWithPath: "/tmp/vanta-input.mp4"),
            outputURL: URL(fileURLWithPath: "/tmp/vanta-output.mp4"),
            configuration: configuration,
            engineIdentifier: "ffmpeg"
        )
    }
}
