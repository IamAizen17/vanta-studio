import CoreMedia
import Foundation

enum OutputContainer: String, Codable, CaseIterable, Hashable, Sendable {
    case mp4
}

enum EngineVideoCodec: String, Codable, CaseIterable, Hashable, Sendable {
    case h264
    case hevc

    var displayName: String {
        switch self {
        case .h264: return "H.264 (AVC)"
        case .hevc: return "HEVC (H.265)"
        }
    }
}

enum AudioEncodingMode: String, Codable, CaseIterable, Hashable, Sendable {
    case none
    case aac
    case passthrough
}

enum EncoderExecutionMode: String, Codable, CaseIterable, Hashable, Sendable {
    case automatic
    case software
    case hardware
}

struct VideoDimensions: Codable, Equatable, Sendable {
    let width: Int
    let height: Int

    var isValidForYUV420: Bool {
        width >= 32 && height >= 32 && width.isMultiple(of: 2) && height.isMultiple(of: 2)
    }
}

struct VideoFrameRate: Codable, Equatable, Sendable {
    let numerator: Int
    let denominator: Int

    var framesPerSecond: Double {
        guard denominator > 0 else { return 0 }
        return Double(numerator) / Double(denominator)
    }

    var isValid: Bool {
        numerator > 0 && denominator > 0 && framesPerSecond.isFinite
    }
}

struct EncodingConfiguration: Codable, Equatable, Sendable {
    let container: OutputContainer
    let videoCodec: EngineVideoCodec
    let audioMode: AudioEncodingMode
    let encoderMode: EncoderExecutionMode
    let averageVideoBitrate: Int
    let averageAudioBitrate: Int?
    let outputDimensions: VideoDimensions?
    let outputFrameRate: VideoFrameRate?
}

enum VideoFrameRateDownsampler {
    static func shouldAppend(
        timestamp: CMTime,
        previousTimestamp: CMTime?,
        targetFrameRate: VideoFrameRate
    ) -> Bool {
        guard targetFrameRate.isValid, timestamp.isValid else { return false }
        guard let previousTimestamp else { return true }
        let elapsed = CMTimeSubtract(timestamp, previousTimestamp)
        guard elapsed.isValid else { return true }
        let minimumInterval = CMTime(
            value: Int64(targetFrameRate.denominator),
            timescale: Int32(targetFrameRate.numerator)
        )
        return CMTimeCompare(elapsed, minimumInterval) >= 0
    }
}

struct EngineCapabilities: Equatable, Sendable {
    let engineIdentifier: String
    let engineVersion: String
    let supportedContainers: Set<OutputContainer>
    let supportedVideoCodecs: Set<EngineVideoCodec>
    let softwareVideoCodecs: Set<EngineVideoCodec>
    let hardwareVideoCodecs: Set<EngineVideoCodec>
    let supportedExecutionModes: Set<EncoderExecutionMode>
    let supportedAudioModes: Set<AudioEncodingMode>
    let maximumWidth: Int?
    let maximumHeight: Int?
    let maximumVideoBitrate: Int?
    let maximumAudioBitrate: Int?
    let maximumFrameRate: VideoFrameRate?
    let maximumConcurrentJobs: Int

    var hasValidIdentity: Bool {
        !engineIdentifier.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        !engineVersion.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var hasValidLimits: Bool {
        maximumConcurrentJobs > 0 &&
        (maximumWidth.map { $0 >= 32 } ?? true) &&
        (maximumHeight.map { $0 >= 32 } ?? true) &&
        (maximumVideoBitrate.map { $0 > 0 } ?? true) &&
        (maximumAudioBitrate.map { $0 > 0 } ?? true) &&
        (maximumFrameRate.map { $0.isValid } ?? true) &&
        softwareVideoCodecs.union(hardwareVideoCodecs) == supportedVideoCodecs
    }
}

enum EncodingValidationIssue: Equatable, Sendable {
    case invalidEngineCapabilities
    case unsupportedContainer
    case unsupportedVideoCodec
    case unsupportedAudioMode
    case unsupportedExecutionMode
    case invalidVideoBitrate
    case missingAudioBitrate
    case invalidAudioBitrate
    case audioBitrateExceedsCapabilities
    case unexpectedAudioBitrate
    case hardwareEncoderUnavailable
    case softwareEncoderUnavailable
    case aacRequiresAudio
    case invalidOutputDimensions
    case outputDimensionsExceedCapabilities
    case invalidFrameRate
    case frameRateExceedsCapabilities
    case passthroughRequiresAudio
}

enum EncodingConfigurationValidator {
    static func validate(
        _ configuration: EncodingConfiguration,
        capabilities: EngineCapabilities,
        source: MediaInspection
    ) -> [EncodingValidationIssue] {
        var issues: [EncodingValidationIssue] = []

        guard capabilities.hasValidIdentity && capabilities.hasValidLimits else {
            return [.invalidEngineCapabilities]
        }

        if !capabilities.supportedContainers.contains(configuration.container) {
            issues.append(.unsupportedContainer)
        }

        if !capabilities.supportedVideoCodecs.contains(configuration.videoCodec) {
            issues.append(.unsupportedVideoCodec)
        }

        if !capabilities.supportedAudioModes.contains(configuration.audioMode) {
            issues.append(.unsupportedAudioMode)
        }

        if !capabilities.supportedExecutionModes.contains(configuration.encoderMode) {
            issues.append(.unsupportedExecutionMode)
        }

        if configuration.averageVideoBitrate <= 0 ||
            (capabilities.maximumVideoBitrate.map { configuration.averageVideoBitrate > $0 } ?? false) {
            issues.append(.invalidVideoBitrate)
        }

        if configuration.encoderMode == .hardware &&
            !capabilities.hardwareVideoCodecs.contains(configuration.videoCodec) {
            issues.append(.hardwareEncoderUnavailable)
        }

        if configuration.encoderMode == .software &&
            !capabilities.softwareVideoCodecs.contains(configuration.videoCodec) {
            issues.append(.softwareEncoderUnavailable)
        }

        let effectiveDimensions = configuration.outputDimensions ??
            VideoDimensions(width: source.width, height: source.height)
        if let dimensions = configuration.outputDimensions, !dimensions.isValidForYUV420 {
            issues.append(.invalidOutputDimensions)
        } else if (capabilities.maximumWidth.map { effectiveDimensions.width > $0 } ?? false) ||
                    (capabilities.maximumHeight.map { effectiveDimensions.height > $0 } ?? false) {
            issues.append(.outputDimensionsExceedCapabilities)
        }

        if let frameRate = configuration.outputFrameRate {
            if !frameRate.isValid {
                issues.append(.invalidFrameRate)
            } else if let maximum = capabilities.maximumFrameRate,
                      frameRate.framesPerSecond > maximum.framesPerSecond {
                issues.append(.frameRateExceedsCapabilities)
            }
        } else if let sourceFrameRate = source.frameRate,
                  sourceFrameRate.isFinite,
                  sourceFrameRate > 0,
                  let maximum = capabilities.maximumFrameRate,
                  sourceFrameRate > maximum.framesPerSecond {
            issues.append(.frameRateExceedsCapabilities)
        }

        switch configuration.audioMode {
        case .none, .passthrough:
            if configuration.averageAudioBitrate != nil {
                issues.append(.unexpectedAudioBitrate)
            }
        case .aac:
            guard let bitrate = configuration.averageAudioBitrate else {
                issues.append(.missingAudioBitrate)
                break
            }
            if bitrate <= 0 {
                issues.append(.invalidAudioBitrate)
            } else if capabilities.maximumAudioBitrate.map({ bitrate > $0 }) ?? false {
                issues.append(.audioBitrateExceedsCapabilities)
            }
            if source.audioTracks.isEmpty {
                issues.append(.aacRequiresAudio)
            }
        }

        if configuration.audioMode == .passthrough && source.audioTracks.isEmpty {
            issues.append(.passthroughRequiresAudio)
        }

        return issues
    }
}

enum EncodingJobState: String, Codable, CaseIterable, Sendable {
    case queued
    case preparing
    case scanning
    case encoding
    case finalizing
    case verifying
    case completed
    case failed
    case cancelled

    func canTransition(to next: EncodingJobState) -> Bool {
        switch self {
        case .queued:
            return next == .preparing || next == .cancelled
        case .preparing:
            return next == .scanning || next == .encoding || next == .failed || next == .cancelled
        case .scanning:
            return next == .encoding || next == .failed || next == .cancelled
        case .encoding:
            return next == .finalizing || next == .failed || next == .cancelled
        case .finalizing:
            return next == .verifying || next == .failed || next == .cancelled
        case .verifying:
            return next == .completed || next == .failed || next == .cancelled
        case .completed, .failed, .cancelled:
            return false
        }
    }

    var isTerminal: Bool {
        self == .completed || self == .failed || self == .cancelled
    }
}

struct EncodingRequest: Codable, Sendable {
    let jobID: UUID
    let inputURL: URL
    let outputURL: URL
    let configuration: EncodingConfiguration
    let engineIdentifier: String

    init(
        jobID: UUID,
        inputURL: URL,
        outputURL: URL,
        configuration: EncodingConfiguration,
        engineIdentifier: String = "nova"
    ) {
        self.jobID = jobID
        self.inputURL = inputURL
        self.outputURL = outputURL
        self.configuration = configuration
        self.engineIdentifier = engineIdentifier
    }
}

struct EncodingProgress: Equatable, Sendable {
    let fractionCompleted: Double?
    let framesPerSecond: Double?
    let estimatedTimeRemaining: TimeInterval?
    let encodedBytes: Int64?

    var hasValidFraction: Bool {
        guard let fractionCompleted = fractionCompleted else { return false }
        return fractionCompleted.isFinite && (0...1).contains(fractionCompleted)
    }

    var hasValidMetrics: Bool {
        (fractionCompleted == nil || hasValidFraction) &&
        (framesPerSecond.map { $0.isFinite && $0 >= 0 } ?? true) &&
        (estimatedTimeRemaining.map { $0.isFinite && $0 >= 0 } ?? true) &&
        (encodedBytes.map { $0 >= 0 } ?? true)
    }
}

enum EncodingEvent: Equatable, Sendable {
    case stateChanged(EncodingJobState)
    case progress(EncodingProgress)
}

struct EncodingOutput: Sendable {
    let outputURL: URL
    let elapsedTime: TimeInterval
}

protocol EncodingEngine: Sendable {
    func capabilities() async throws -> EngineCapabilities
    func encode(
        _ request: EncodingRequest,
        onEvent: @escaping @Sendable (EncodingEvent) -> Void
    ) async throws -> EncodingOutput
    func cancel(jobID: UUID) async
}
