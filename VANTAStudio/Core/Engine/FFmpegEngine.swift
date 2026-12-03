import AVFoundation
import AudioToolbox
import Foundation
import VideoToolbox
import VideoToolbox

enum FFmpegEngineError: LocalizedError, Sendable {
    case runtimeUnavailable
    case engineBusy
    case noCompatibleVideoEncoder
    case unsupportedConfiguration
    case invalidInputOrOutput
    case outputAlreadyExists
    case executionFailed(String)
    case outputVerificationFailed

    var errorDescription: String? {
        switch self {
        case .runtimeUnavailable:
            return "The selected processing option is not available in this build."
        case .engineBusy:
            return "Another video is already being processed."
        case .noCompatibleVideoEncoder:
            return "No compatible video format is available for this processing option."
        case .unsupportedConfiguration:
            return "The selected video configuration is not supported."
        case .invalidInputOrOutput:
            return "The source or destination file location is invalid."
        case .outputAlreadyExists:
            return "A file already exists at the selected export location."
        case .executionFailed:
            return "The video could not be encoded. Try another output profile or source file."
        case .outputVerificationFailed:
            return "The export did not pass media verification."
        }
    }
}

enum VideoToolboxHardwareEncoderInventory {
    static func supportedCodecs() -> Set<EngineVideoCodec> {
        var encoderList: CFArray?
        guard VTCopyVideoEncoderList(nil, &encoderList) == 0,
              let encoderList else {
            return []
        }

        var supported = Set<EngineVideoCodec>()
        for case let encoder as NSDictionary in encoderList as NSArray {
            guard let codecNumber = encoder.object(forKey: kVTVideoEncoderList_CodecType) as? NSNumber,
                  let hardwareFlag = encoder.object(forKey: kVTVideoEncoderList_IsHardwareAccelerated) as? NSNumber,
                  hardwareFlag.boolValue else {
                continue
            }

            switch codecNumber.uint32Value {
            case kCMVideoCodecType_H264:
                supported.insert(.h264)
            case kCMVideoCodecType_HEVC:
                supported.insert(.hevc)
            default:
                continue
            }
        }
        return supported
    }
}

actor FFmpegEngine: EncodingEngine {
    private let fileManager = FileManager.default
    private var activeJobIDs = Set<UUID>()
    private var scheduledJobIDs = Set<UUID>()
    private var cancelledJobIDs = Set<UUID>()

    func capabilities() async throws -> EngineCapabilities {
        guard VANTAFFmpegBridge.isAvailable() else {
            throw FFmpegEngineError.runtimeUnavailable
        }

        let encoders = try await probeEncoders()
        var hardware = Set<EngineVideoCodec>()
        var software = Set<EngineVideoCodec>()

        let videoToolboxHardwareCodecs = VideoToolboxHardwareEncoderInventory.supportedCodecs()
        if encoders.contains("h264_videotoolbox"), videoToolboxHardwareCodecs.contains(.h264) {
            hardware.insert(.h264)
        }
        if encoders.contains("hevc_videotoolbox"), videoToolboxHardwareCodecs.contains(.hevc) {
            hardware.insert(.hevc)
        }
        if encoders.contains("libx264") { software.insert(.h264) }
        if encoders.contains("libx265") { software.insert(.hevc) }

        let supported = hardware.union(software)
        var modes = Set<EncoderExecutionMode>()
        if !supported.isEmpty { modes.insert(.automatic) }
        if !hardware.isEmpty { modes.insert(.hardware) }
        if !software.isEmpty { modes.insert(.software) }

        var audioModes: Set<AudioEncodingMode> = [.none, .passthrough]
        if encoders.contains("aac") { audioModes.insert(.aac) }

        return EngineCapabilities(
            engineIdentifier: "ffmpeg",
            engineVersion: "FFmpegKitNext 9.0.2",
            supportedContainers: supported.isEmpty ? [] : [.mp4],
            supportedVideoCodecs: supported,
            softwareVideoCodecs: software,
            hardwareVideoCodecs: hardware,
            supportedExecutionModes: modes,
            supportedAudioModes: audioModes,
            maximumWidth: nil,
            maximumHeight: nil,
            maximumVideoBitrate: nil,
            maximumAudioBitrate: nil,
            maximumFrameRate: nil,
            maximumConcurrentJobs: 1
        )
    }

    func prepare(jobID: UUID) {
        scheduledJobIDs.insert(jobID)
    }

    func discardPreparation(jobID: UUID) {
        scheduledJobIDs.remove(jobID)
        cancelledJobIDs.remove(jobID)
    }

    func encode(
        _ request: EncodingRequest,
        onEvent: @escaping @Sendable (EncodingEvent) -> Void
    ) async throws -> EncodingOutput {
        guard VANTAFFmpegBridge.isAvailable() else {
            scheduledJobIDs.remove(request.jobID)
            cancelledJobIDs.remove(request.jobID)
            throw FFmpegEngineError.runtimeUnavailable
        }
        guard activeJobIDs.isEmpty else {
            scheduledJobIDs.remove(request.jobID)
            throw FFmpegEngineError.engineBusy
        }
        activeJobIDs.insert(request.jobID)
        scheduledJobIDs.insert(request.jobID)
        defer {
            activeJobIDs.remove(request.jobID)
            scheduledJobIDs.remove(request.jobID)
            cancelledJobIDs.remove(request.jobID)
            VANTAFFmpegBridge.finishJob(request.jobID.uuidString)
        }
        if cancelledJobIDs.remove(request.jobID) != nil {
            throw CancellationError()
        }
        guard request.inputURL.isFileURL,
              request.outputURL.isFileURL,
              fileManager.fileExists(atPath: request.inputURL.path),
              request.inputURL.resolvingSymlinksInPath().standardizedFileURL != request.outputURL.resolvingSymlinksInPath().standardizedFileURL,
              request.outputURL.pathExtension.lowercased() == "mp4" else {
            throw FFmpegEngineError.invalidInputOrOutput
        }
        guard !fileManager.fileExists(atPath: request.outputURL.path) else {
            throw FFmpegEngineError.outputAlreadyExists
        }

        let capabilities = try await capabilities()
        let configuration = request.configuration
        guard capabilities.supportedContainers.contains(configuration.container),
              capabilities.supportedVideoCodecs.contains(configuration.videoCodec),
              capabilities.supportedExecutionModes.contains(configuration.encoderMode),
              capabilities.supportedAudioModes.contains(configuration.audioMode),
              (64_000...80_000_000).contains(configuration.averageVideoBitrate),
              configuration.outputDimensions.map({ $0.isValidForYUV420 }) ?? true else {
            throw FFmpegEngineError.unsupportedConfiguration
        }

        if configuration.encoderMode == .hardware &&
            !capabilities.hardwareVideoCodecs.contains(configuration.videoCodec) {
            throw FFmpegEngineError.unsupportedConfiguration
        }
        if configuration.encoderMode == .software &&
            !capabilities.softwareVideoCodecs.contains(configuration.videoCodec) {
            throw FFmpegEngineError.unsupportedConfiguration
        }
        if configuration.audioMode == .aac &&
            (configuration.averageAudioBitrate.map { !(64_000...512_000).contains($0) } ?? true) {
            throw FFmpegEngineError.unsupportedConfiguration
        }
        if configuration.audioMode == .none && configuration.averageAudioBitrate != nil {
            throw FFmpegEngineError.unsupportedConfiguration
        }

        let sourceAccess = request.inputURL.startAccessingSecurityScopedResource()
        defer {
            if sourceAccess { request.inputURL.stopAccessingSecurityScopedResource() }
        }

        let asset = AVURLAsset(url: request.inputURL)
        let durationTime = try await asset.load(.duration)
        let duration = CMTimeGetSeconds(durationTime)
        let sourceTracks = try await asset.loadTracks(withMediaType: .video)
        let sourceAudioTracks = try await asset.loadTracks(withMediaType: .audio)
        guard duration.isFinite, duration > 0, sourceTracks.count == 1 else {
            throw FFmpegEngineError.invalidInputOrOutput
        }
        if configuration.audioMode == .aac || configuration.audioMode == .passthrough {
            guard sourceAudioTracks.count == 1 else {
                throw FFmpegEngineError.unsupportedConfiguration
            }
        }
        if configuration.audioMode == .passthrough && configuration.averageAudioBitrate != nil {
            throw FFmpegEngineError.unsupportedConfiguration
        }
        if let requestedFrameRate = configuration.outputFrameRate {
            let sourceFrameRate = Double(try await sourceTracks[0].load(.nominalFrameRate))
            guard requestedFrameRate.isValid,
                  sourceFrameRate.isFinite,
                  sourceFrameRate > 0,
                  requestedFrameRate.framesPerSecond <= sourceFrameRate + 0.02 else {
                throw FFmpegEngineError.unsupportedConfiguration
            }
        }
        if cancelledJobIDs.remove(request.jobID) != nil {
            throw CancellationError()
        }

        let encoderName = try selectedEncoder(for: configuration, capabilities: capabilities)
        let outputDirectory = request.outputURL.deletingLastPathComponent()
        try fileManager.createDirectory(at: outputDirectory, withIntermediateDirectories: true)
        let temporaryURL = outputDirectory
            .appendingPathComponent(".vanta-\(request.jobID.uuidString).partial")
            .appendingPathExtension("mp4")
        try? fileManager.removeItem(at: temporaryURL)

        let arguments = FFmpegCommandBuilder.makeArguments(
            request: request,
            encoderName: encoderName,
            temporaryURL: temporaryURL
        )
        let startedAt = Date()
        onEvent(.stateChanged(.preparing))
        onEvent(.stateChanged(.encoding))

        do {
            try await withTaskCancellationHandler {
                try await execute(
                    arguments: arguments,
                    jobID: request.jobID,
                    duration: duration,
                    onEvent: onEvent
                )
            } onCancel: {
                VANTAFFmpegBridge.cancelJob(request.jobID.uuidString)
            }

            try Task.checkCancellation()
            onEvent(.stateChanged(.finalizing))
            guard fileManager.fileExists(atPath: temporaryURL.path) else {
                throw FFmpegEngineError.outputVerificationFailed
            }

            onEvent(.stateChanged(.verifying))
            let outputAsset = AVURLAsset(url: temporaryURL)
            let outputDuration = CMTimeGetSeconds(try await outputAsset.load(.duration))
            let outputTracks = try await outputAsset.loadTracks(withMediaType: .video)
            guard outputTracks.count == 1, let outputTrack = outputTracks.first else {
                throw FFmpegEngineError.outputVerificationFailed
            }

            let videoDescriptions = try await outputTrack.load(.formatDescriptions)
            let expectedCodec: FourCharCode = configuration.videoCodec == .h264
                ? kCMVideoCodecType_H264
                : kCMVideoCodecType_HEVC
            guard videoDescriptions.contains(where: {
                CMFormatDescriptionGetMediaSubType($0) == expectedCodec
            }) else {
                throw FFmpegEngineError.outputVerificationFailed
            }

            let expectedAudioTracks: Int
            switch configuration.audioMode {
            case .none:
                expectedAudioTracks = 0
            case .aac, .passthrough:
                expectedAudioTracks = 1
            }
            let outputAudioTracks = try await outputAsset.loadTracks(withMediaType: .audio)
            guard outputAudioTracks.count == expectedAudioTracks else {
                throw FFmpegEngineError.outputVerificationFailed
            }
            if configuration.audioMode == .aac, let outputAudioTrack = outputAudioTracks.first {
                let audioDescriptions = try await outputAudioTrack.load(.formatDescriptions)
                guard audioDescriptions.contains(where: {
                    CMFormatDescriptionGetMediaSubType($0) == kAudioFormatMPEG4AAC
                }) else {
                    throw FFmpegEngineError.outputVerificationFailed
                }
            }
            if configuration.audioMode == .passthrough,
               let sourceAudioTrack = sourceAudioTracks.first,
               let outputAudioTrack = outputAudioTracks.first {
                let sourceDescriptions = try await sourceAudioTrack.load(.formatDescriptions)
                let outputDescriptions = try await outputAudioTrack.load(.formatDescriptions)
                let sourceSubtypes = Set(sourceDescriptions.map {
                    CMFormatDescriptionGetMediaSubType($0)
                })
                guard !sourceSubtypes.isEmpty,
                      outputDescriptions.contains(where: {
                          sourceSubtypes.contains(CMFormatDescriptionGetMediaSubType($0))
                      }) else {
                    throw FFmpegEngineError.outputVerificationFailed
                }
            }

            if let expectedDimensions = configuration.outputDimensions {
                let (naturalSize, transform) = try await outputTrack.load(.naturalSize, .preferredTransform)
                let displaySize = naturalSize.applying(transform)
                guard Int(abs(displaySize.width).rounded()) == expectedDimensions.width,
                      Int(abs(displaySize.height).rounded()) == expectedDimensions.height else {
                    throw FFmpegEngineError.outputVerificationFailed
                }
            }
            if let requestedFrameRate = configuration.outputFrameRate {
                let actualFrameRate = Double(try await outputTrack.load(.nominalFrameRate))
                let tolerance = max(0.25, requestedFrameRate.framesPerSecond * 0.02)
                guard actualFrameRate.isFinite,
                      actualFrameRate > 0,
                      abs(actualFrameRate - requestedFrameRate.framesPerSecond) <= tolerance else {
                    throw FFmpegEngineError.outputVerificationFailed
                }
            }

            let outputAttributes = try fileManager.attributesOfItem(atPath: temporaryURL.path)
            guard let outputBytes = (outputAttributes[.size] as? NSNumber)?.int64Value,
                  outputBytes > 0,
                  outputDuration.isFinite,
                  outputDuration > 0,
                  abs(outputDuration - duration) <= max(1.0, duration * 0.03) else {
                throw FFmpegEngineError.outputVerificationFailed
            }

            try fileManager.moveItem(at: temporaryURL, to: request.outputURL)
            onEvent(.stateChanged(.completed))
            return EncodingOutput(outputURL: request.outputURL, elapsedTime: Date().timeIntervalSince(startedAt))
        } catch {
            try? fileManager.removeItem(at: temporaryURL)
            if error is CancellationError {
                onEvent(.stateChanged(.cancelled))
                throw CancellationError()
            }
            onEvent(.stateChanged(.failed))
            throw error
        }
    }

    func cancel(jobID: UUID) async {
        guard scheduledJobIDs.contains(jobID) else { return }
        cancelledJobIDs.insert(jobID)
        VANTAFFmpegBridge.cancelJob(jobID.uuidString)
    }

    private func probeEncoders() async throws -> Set<String> {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Set<String>, Error>) in
            VANTAFFmpegBridge.probeEncoders { encoders, error in
                if let encoders {
                    continuation.resume(returning: Set(encoders))
                } else {
                    continuation.resume(throwing: FFmpegEngineError.executionFailed(error ?? "Video processing capability check failed."))
                }
            }
        }
    }

    private func selectedEncoder(
        for configuration: EncodingConfiguration,
        capabilities: EngineCapabilities
    ) throws -> String {
        let hardwareName = configuration.videoCodec == .h264 ? "h264_videotoolbox" : "hevc_videotoolbox"
        let softwareName = configuration.videoCodec == .h264 ? "libx264" : "libx265"

        switch configuration.encoderMode {
        case .hardware:
            guard capabilities.hardwareVideoCodecs.contains(configuration.videoCodec) else {
                throw FFmpegEngineError.unsupportedConfiguration
            }
            return hardwareName
        case .software:
            guard capabilities.softwareVideoCodecs.contains(configuration.videoCodec) else {
                throw FFmpegEngineError.unsupportedConfiguration
            }
            return softwareName
        case .automatic:
            if capabilities.hardwareVideoCodecs.contains(configuration.videoCodec) {
                return hardwareName
            }
            if capabilities.softwareVideoCodecs.contains(configuration.videoCodec) {
                return softwareName
            }
            throw FFmpegEngineError.noCompatibleVideoEncoder
        }
    }

    private func execute(
        arguments: [String],
        jobID: UUID,
        duration: TimeInterval,
        onEvent: @escaping @Sendable (EncodingEvent) -> Void
    ) async throws {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            VANTAFFmpegBridge.executeArguments(
                arguments,
                jobIdentifier: jobID.uuidString,
                statistics: { timeMilliseconds, framesPerSecond, encodedBytes in
                    let fraction = timeMilliseconds.isFinite
                        ? min(max(timeMilliseconds / (duration * 1_000), 0), 0.99)
                        : 0
                    let validFramesPerSecond = framesPerSecond.isFinite && framesPerSecond >= 0
                        ? Double(framesPerSecond)
                        : nil
                    let progress = EncodingProgress(
                        fractionCompleted: fraction,
                        framesPerSecond: validFramesPerSecond,
                        estimatedTimeRemaining: nil,
                        encodedBytes: encodedBytes >= 0 ? encodedBytes : nil
                    )
                    onEvent(.progress(progress))
                },
                completion: { success, cancelled, _, error in
                    if cancelled {
                        continuation.resume(throwing: CancellationError())
                    } else if success {
                        continuation.resume()
                    } else {
                        continuation.resume(
                            throwing: FFmpegEngineError.executionFailed(error ?? "Video processing failed.")
                        )
                    }
                }
            )
        }
    }
}

enum FFmpegCommandBuilder {
    static func makeArguments(
        request: EncodingRequest,
        encoderName: String,
        temporaryURL: URL
    ) -> [String] {
        let configuration = request.configuration
        var arguments = [
            "-hide_banner",
            "-y",
            "-i", request.inputURL.path,
            "-map", "0:v:0",
            "-map_metadata", "0",
            "-c:v", encoderName,
            "-b:v", String(configuration.averageVideoBitrate),
            "-pix_fmt", "yuv420p"
        ]

        if configuration.videoCodec == .hevc {
            arguments += ["-tag:v", "hvc1"]
        }

        var videoFilters: [String] = []
        if let dimensions = configuration.outputDimensions {
            videoFilters.append("scale=\(dimensions.width):\(dimensions.height):flags=lanczos")
        }
        if let frameRate = configuration.outputFrameRate {
            videoFilters.append("fps=\(frameRate.numerator)/\(frameRate.denominator)")
            arguments += ["-fps_mode", "cfr"]
        }
        if !videoFilters.isEmpty {
            arguments += ["-vf", videoFilters.joined(separator: ",")]
        }

        switch configuration.audioMode {
        case .none:
            arguments.append("-an")
        case .aac:
            arguments += [
                "-map", "0:a:0?",
                "-c:a", "aac",
                "-b:a", String(configuration.averageAudioBitrate ?? 192_000)
            ]
        case .passthrough:
            arguments += ["-map", "0:a:0?", "-c:a", "copy"]
        }

        arguments += ["-movflags", "+faststart", "-f", "mp4", temporaryURL.path]
        return arguments
    }
}
