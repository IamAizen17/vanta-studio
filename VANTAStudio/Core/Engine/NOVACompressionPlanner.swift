import Foundation

enum NOVACompressionProfile: String, CaseIterable, Identifiable, Hashable, Sendable {
    case quality
    case balanced
    case compact

    var id: String { rawValue }

    var title: String {
        switch self {
        case .quality: return "High quality"
        case .balanced: return "Balanced"
        case .compact: return "Smaller file"
        }
    }

    var subtitle: String {
        switch self {
        case .quality: return "Prioritises visual detail"
        case .balanced: return "Balances detail and file size"
        case .compact: return "Uses a stronger bitrate reduction"
        }
    }

    fileprivate var sourceBitrateRatio: Double {
        switch self {
        case .quality: return 0.92
        case .balanced: return 0.78
        case .compact: return 0.62
        }
    }

    fileprivate var bitsPerPixelPerFrame: Double {
        switch self {
        case .quality: return 0.085
        case .balanced: return 0.065
        case .compact: return 0.045
        }
    }
}

enum NOVAOutputResolution: String, CaseIterable, Identifiable, Sendable {
    case original
    case p1080
    case p720
    case p480

    var id: String { rawValue }

    var title: String {
        switch self {
        case .original: return "Original"
        case .p1080: return "1080p"
        case .p720: return "720p"
        case .p480: return "480p"
        }
    }

    fileprivate var maximumDimension: Int? {
        switch self {
        case .original: return nil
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
        resolution: NOVAOutputResolution
    ) -> NOVACompressionPlan? {
        guard sourceFileSize > 0,
              duration.isFinite, duration > 0,
              sourceDimensions.isValidForYUV420,
              audioTrackCount >= 0 else {
            return nil
        }

        let dimensions = outputDimensions(
            source: sourceDimensions,
            resolution: resolution
        )
        let fps = frameRate.flatMap { $0.isFinite && $0 > 0 ? $0 : nil } ?? 30
        let sourceAverageBitrate = Double(sourceFileSize) * 8 / duration
        guard sourceAverageBitrate.isFinite, sourceAverageBitrate > 0 else {
            return nil
        }

        let audioBitrate: Int? = audioTrackCount > 0
            ? Int(min(128_000, max(32_000, sourceAverageBitrate * 0.12)))
            : nil
        let sourceAudioBudget = audioBitrate.map(Double.init) ?? 0
        let sourceVideoBitrate = max(sourceAverageBitrate - sourceAudioBudget, 64_000)
        let pixelBudget = Double(dimensions.width * dimensions.height) *
            fps * profile.bitsPerPixelPerFrame
        let videoBitrate = Int(min(
            sourceVideoBitrate * profile.sourceBitrateRatio,
            pixelBudget
        ).rounded())
        guard videoBitrate > 0 else { return nil }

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
        guard let maximumDimension = resolution.maximumDimension else {
            return source
        }

        let longestSide = max(source.width, source.height)
        guard longestSide > maximumDimension else { return source }

        let scale = Double(maximumDimension) / Double(longestSide)
        let width = max(32, Int((Double(source.width) * scale).rounded(.down)) & ~1)
        let height = max(32, Int((Double(source.height) * scale).rounded(.down)) & ~1)
        return VideoDimensions(width: width, height: height)
    }
}
