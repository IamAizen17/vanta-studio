import Foundation

enum NOVACompressionProfile: String, CaseIterable, Identifiable, Hashable, Sendable {
    case quality
    case balanced
    case compact

    var id: String { rawValue }

    var title: String {
        switch self {
        case .quality: return "Standard"
        case .balanced: return "Balanced"
        case .compact: return "Smaller File"
        }
    }

    var subtitle: String {
        switch self {
        case .quality: return "Resolution-aware bitrate targeting with detail retention"
        case .balanced: return "Moderate reduction with detail retention"
        case .compact: return "Stronger reduction; visible quality loss is more likely"
        }
    }

    fileprivate var sourceBitrateRatio: Double {
        switch self {
        case .quality: return 1.0
        case .balanced: return 0.86
        case .compact: return 0.70
        }
    }

    fileprivate var bitsPerPixelPerFrame: Double? {
        switch self {
        case .quality: return 0.14
        case .balanced: return 0.12
        case .compact: return 0.10
        }
    }

    fileprivate var audioBitrateRatio: Double {
        switch self {
        case .quality: return 1.0
        case .balanced: return 0.88
        case .compact: return 0.75
        }
    }

    fileprivate var maximumAudioBitrate: Int? {
        switch self {
        case .quality: return nil
        case .balanced: return 192_000
        case .compact: return 160_000
        }
    }
}

enum NOVAOutputResolution: String, CaseIterable, Identifiable, Hashable, Sendable {
    case original
    case p2160
    case p1440
    case p1080
    case p720
    case p480

    var id: String { rawValue }

    var title: String {
        switch self {
        case .original: return "Original"
        case .p2160: return "4K"
        case .p1440: return "1440p"
        case .p1080: return "1080p"
        case .p720: return "720p"
        case .p480: return "480p"
        }
    }

    fileprivate var maximumDimension: Int? {
        switch self {
        case .original: return nil
        case .p2160: return 3_840
        case .p1440: return 2_560
        case .p1080: return 1_920
        case .p720: return 1_280
        case .p480: return 854
        }
    }
}

struct NOVACompressionPlan: Equatable, Sendable {
    let dimensions: VideoDimensions
    let videoBitrate: Int
    let audioBitrate: Int?
    let estimatedOutputBytes: Int64
}

enum NOVACompressionPlanner {
    static func makePlan(
        sourceFileSize: Int64,
        duration: TimeInterval,
        sourceDimensions: VideoDimensions,
        frameRate: Double?,
        audioTrackCount: Int,
        profile: NOVACompressionProfile,
        resolution: NOVAOutputResolution,
        videoCodec: EngineVideoCodec = .h264,
        outputFrameRate: Double? = nil,
        sourceVideoBitrate: Int? = nil,
        sourceAudioBitrate: Int? = nil,
        audioChannelCount: Int? = nil,
        maximumVideoBitrate: Int? = nil,
        maximumAudioBitrate: Int? = nil
    ) -> NOVACompressionPlan? {
        guard sourceFileSize > 0,
              duration.isFinite, duration > 0,
              sourceDimensions.isValidForYUV420,
              audioTrackCount >= 0,
              sourceVideoBitrate.map({ $0 > 0 }) ?? true,
              sourceAudioBitrate.map({ $0 > 0 && $0 <= Int.max / 2 }) ?? true,
              sourceVideoBitrate.map({ $0 <= Int.max / 2 }) ?? true,
              maximumVideoBitrate.map({ $0 > 0 && $0 <= Int.max / 2 }) ?? true,
              maximumAudioBitrate.map({ $0 > 0 && $0 <= Int.max / 2 }) ?? true else {
            return nil
        }

        let dimensions = outputDimensions(source: sourceDimensions, resolution: resolution)
        let sourceFPS = frameRate.flatMap { $0.isFinite && $0 > 0 ? $0 : nil } ?? 30
        if let outputFrameRate {
            guard outputFrameRate.isFinite,
                  outputFrameRate > 0,
                  outputFrameRate <= sourceFPS + 0.02 else {
                return nil
            }
        }
        let fps = outputFrameRate ?? sourceFPS
        let sourceAverageBitrate = Double(sourceFileSize) * 8 / duration
        guard sourceAverageBitrate.isFinite, sourceAverageBitrate > 0 else {
            return nil
        }

        let audioBitrate: Int?
        if audioTrackCount > 0 {
            let profileTarget: Int
            if let sourceAudioBitrate {
                profileTarget = max(48_000, Int((Double(sourceAudioBitrate) * profile.audioBitrateRatio).rounded()))
            } else {
                profileTarget = audioChannelCount == 1 ? 96_000 : 192_000
            }
            let profileLimited = profile.maximumAudioBitrate.map { min($0, profileTarget) } ?? profileTarget
            audioBitrate = maximumAudioBitrate.map { min($0, profileLimited) } ?? profileLimited
        } else {
            audioBitrate = nil
        }

        let fallbackAudioBudget = Double(sourceAudioBitrate ?? (audioTrackCount > 0 ? 128_000 : 0))
        let estimatedSourceVideoBitrate = max(sourceAverageBitrate - fallbackAudioBudget, 64_000)
        let fallbackVideoBitrate = Int(min(estimatedSourceVideoBitrate, Double(Int.max / 2)))
        let originalVideoBitrate = Double(sourceVideoBitrate ?? fallbackVideoBitrate)
        let frameRateRatio = min(fps / sourceFPS, 1)
        var targetVideoBitrate = originalVideoBitrate * profile.sourceBitrateRatio * frameRateRatio
        if let maximumVideoBitrate {
            targetVideoBitrate = min(targetVideoBitrate, Double(maximumVideoBitrate))
        }

        if maximumVideoBitrate == nil, let bitsPerPixel = profile.bitsPerPixelPerFrame {
            let pixelCeiling = Double(dimensions.width) * Double(dimensions.height) * fps * bitsPerPixel
            targetVideoBitrate = min(targetVideoBitrate, pixelCeiling)
        }

        if videoCodec == .hevc {
            targetVideoBitrate *= 0.70
        }

        guard targetVideoBitrate.isFinite,
              targetVideoBitrate >= 64_000,
              targetVideoBitrate < Double(Int.max) else {
            return nil
        }

        let videoBitrate = Int(targetVideoBitrate.rounded())
        let totalBitrate = Double(videoBitrate + (audioBitrate ?? 0))
        let estimatedBytes = totalBitrate * duration / 8 * 1.04
        guard estimatedBytes.isFinite, estimatedBytes > 0,
              estimatedBytes < Double(Int64.max) else {
            return nil
        }

        return NOVACompressionPlan(
            dimensions: dimensions,
            videoBitrate: videoBitrate,
            audioBitrate: audioBitrate,
            estimatedOutputBytes: Int64(estimatedBytes.rounded())
        )
    }

    private static func outputDimensions(
        source: VideoDimensions,
        resolution: NOVAOutputResolution
    ) -> VideoDimensions {
        guard let maximumDimension = resolution.maximumDimension else { return source }
        let longestSide = max(source.width, source.height)
        guard longestSide > maximumDimension else { return source }

        let scale = Double(maximumDimension) / Double(longestSide)
        let width = max(32, Int((Double(source.width) * scale).rounded(.down)) & ~1)
        let height = max(32, Int((Double(source.height) * scale).rounded(.down)) & ~1)
        return VideoDimensions(width: width, height: height)
    }
}
