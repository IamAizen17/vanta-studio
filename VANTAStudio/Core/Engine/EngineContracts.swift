import Foundation

enum OutputContainer: String, Codable, CaseIterable, Hashable, Sendable {
    case mp4
}

enum EngineVideoCodec: String, Codable, CaseIterable, Hashable, Sendable {
    case h264
    case hevc
}

enum AudioEncodingMode: String, Codable, CaseIterable, Hashable, Sendable {
    case none
    case aac
    case passthrough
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
    let averageVideoBitrate: Int
    let outputDimensions: VideoDimensions?
    let outputFrameRate: VideoFrameRate?
}

struct EngineCapabilities: Equatable, Sendable {
    let engineIdentifier: String
    let engineVersion: String
    let supportedContainers: Set<OutputContainer>
    let supportedVideoCodecs: Set<EngineVideoCodec>
    let supportedAudioModes: Set<AudioEncodingMode>
    let hardwareVideoCodecs: Set<EngineVideoCodec>
    let maximumWidth: Int?
    let maximumHeight: Int?
    let maximumVideoBitrate: Int?
    let maximumFrameRate: VideoFrameRate?
    let maximumConcurrentJobs: Int

    var hasValidIdentity: Bool {
        !engineIdentifier.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        !engineVersion.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var hasValidLimits: Bool {
        maximumConcurrentJobs > 0 &&
        (maximumWidth == nil || maximumWidth! >= 32) &&
        (maximumHeight == nil || maximumHeight! >= 32) &&
        (maximumVideoBitrate == nil || maximumVideoBitrate! > 0) &&
        (maximumFrameRate == nil || maximumFrameRate!.isValid) &&
        hardwareVideoCodecs.isSubset(of: supportedVideoCodecs)
    }
}

enum EncodingValidationIssue: Equatable {
    case invalidEngineCapabilities
    case unsupportedContainer
    case unsupportedVideoCodec
    case unsupportedAudioMode
    case invalidVideoBitrate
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

        if configuration.averageVideoBitrate <= 0 ||
            (capabilities.maximumVideoBitrate.map { configuration.averageVideoBitrate > $0 } ?? false) {
            issues.append(.invalidVideoBitrate)
        }

        if let dimensions = configuration.outputDimensions {
            if !dimensions.isValidForYUV420 {
                issues.append(.invalidOutputDimensions)
            } else if (capabilities.maximumWidth.map { dimensions.width > $0 } ?? false) ||
                        (capabilities.maximumHeight.map { dimensions.height > $0 } ?? false) {
                issues.append(.outputDimensionsExceedCapabilities)
            }
        }

        if let frameRate = configuration.outputFrameRate {
            if !frameRate.isValid {
                issues.append(.invalidFrameRate)
            } else if let maximum = capabilities.maximumFrameRate,
                      frameRate.framesPerSecond > maximum.framesPerSecond {
                issues.append(.frameRateExceedsCapabilities)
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

struct EncodingRequest: Sendable {
    let jobID: UUID
    let inputURL: URL
    let outputURL: URL
    let configuration: EncodingConfiguration
}

struct EncodingProgress: Equatable, Sendable {
    let fractionCompleted: Double?
    let framesPerSecond: Double?
    let estimatedTimeRemaining: TimeInterval?
    let encodedBytes: Int64?

    var hasValidFraction: Bool {
        guard let fractionCompleted else { return false }
        return fractionCompleted.isFinite && (0...1).contains(fractionCompleted)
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

protocol EncodingEngine {
    func capabilities() async throws -> EngineCapabilities
    func encode(
        _ request: EncodingRequest,
        onEvent: @escaping @Sendable (EncodingEvent) -> Void
    ) async throws -> EncodingOutput
    func cancel(jobID: UUID) async
}
