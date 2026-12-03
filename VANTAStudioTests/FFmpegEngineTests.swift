import XCTest
@testable import VANTAStudio

final class FFmpegCommandBuilderTests: XCTestCase {
    func testAACArgumentsKeepPathsAndOptionsAsSeparateArguments() {
        let inputURL = URL(fileURLWithPath: "/tmp/source clip.mp4")
        let outputURL = URL(fileURLWithPath: "/tmp/final clip.mp4")
        let temporaryURL = URL(fileURLWithPath: "/tmp/temporary output.partial.mp4")
        let configuration = EncodingConfiguration(
            container: .mp4,
            videoCodec: .h264,
            audioMode: .aac,
            encoderMode: .hardware,
            averageVideoBitrate: 5_000_000,
            averageAudioBitrate: 192_000,
            outputDimensions: VideoDimensions(width: 1280, height: 720),
            outputFrameRate: VideoFrameRate(numerator: 30, denominator: 1)
        )
        let request = EncodingRequest(
            jobID: UUID(),
            inputURL: inputURL,
            outputURL: outputURL,
            configuration: configuration,
            engineIdentifier: "ffmpeg"
        )

        let arguments = FFmpegCommandBuilder.makeArguments(
            request: request,
            encoderName: "h264_videotoolbox",
            temporaryURL: temporaryURL
        )

        XCTAssertEqual(value(after: "-i", in: arguments), inputURL.path)
        XCTAssertEqual(value(after: "-c:v", in: arguments), "h264_videotoolbox")
        XCTAssertEqual(value(after: "-b:v", in: arguments), "5000000")
        XCTAssertEqual(value(after: "-vf", in: arguments), "scale=1280:720:flags=lanczos,fps=30/1")
        XCTAssertEqual(value(after: "-c:a", in: arguments), "aac")
        XCTAssertEqual(value(after: "-b:a", in: arguments), "192000")
        XCTAssertEqual(arguments.last, temporaryURL.path)
        XCTAssertTrue(arguments.contains("+faststart"))
        XCTAssertFalse(arguments.contains(inputURL.path + " " + temporaryURL.path))
    }

    func testSilentOutputDisablesAudioWithoutAddingAudioEncoderOptions() {
        let inputURL = URL(fileURLWithPath: "/tmp/source.mp4")
        let outputURL = URL(fileURLWithPath: "/tmp/final.mp4")
        let temporaryURL = URL(fileURLWithPath: "/tmp/temporary.partial.mp4")
        let configuration = EncodingConfiguration(
            container: .mp4,
            videoCodec: .hevc,
            audioMode: .none,
            encoderMode: .automatic,
            averageVideoBitrate: 8_000_000,
            averageAudioBitrate: nil,
            outputDimensions: nil,
            outputFrameRate: nil
        )
        let request = EncodingRequest(
            jobID: UUID(),
            inputURL: inputURL,
            outputURL: outputURL,
            configuration: configuration,
            engineIdentifier: "ffmpeg"
        )

        let arguments = FFmpegCommandBuilder.makeArguments(
            request: request,
            encoderName: "hevc_videotoolbox",
            temporaryURL: temporaryURL
        )

        XCTAssertTrue(arguments.contains("-an"))
        XCTAssertNil(value(after: "-c:a", in: arguments))
        XCTAssertNil(value(after: "-b:a", in: arguments))
        XCTAssertEqual(value(after: "-c:v", in: arguments), "hevc_videotoolbox")
    }

    private func value(after flag: String, in arguments: [String]) -> String? {
        guard let index = arguments.firstIndex(of: flag),
              arguments.indices.contains(index + 1) else {
            return nil
        }
        return arguments[index + 1]
    }
}
