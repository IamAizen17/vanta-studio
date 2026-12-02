import Foundation

struct AudioTrackInspection: Identifiable, Equatable, Sendable {
    let id: Int
    let codec: String
    let channelCount: Int?
    let sampleRate: Double?
    var estimatedBitrate: Int? = nil

    var formattedDescription: String {
        var details = [codec]

        if let channelCount, channelCount > 0 {
            details.append("\(channelCount) ch")
        }

        if let sampleRate, sampleRate.isFinite, sampleRate > 0 {
            details.append(String(format: "%.1f kHz", sampleRate / 1_000))
        }

        return details.joined(separator: " · ")
    }
}

struct MediaInspection: Equatable, Sendable {
    let duration: TimeInterval
    let width: Int
    let height: Int
    let frameRate: Double?
    let videoCodec: String
    var estimatedVideoBitrate: Int? = nil
    let fileExtension: String
    let audioTracks: [AudioTrackInspection]
    let thumbnailURL: URL?

    var resolution: String {
        guard width > 0, height > 0 else { return "Unknown" }
        return "\(width) × \(height)"
    }

    var aspectRatio: Double {
        guard width > 0, height > 0 else { return 16.0 / 9.0 }
        return Double(width) / Double(height)
    }

    var formattedDuration: String {
        guard duration.isFinite, duration >= 0, duration < Double(Int.max) else { return "Unknown" }

        let totalSeconds = Int(duration.rounded(.down))
        let hours = totalSeconds / 3_600
        let minutes = (totalSeconds % 3_600) / 60
        let seconds = totalSeconds % 60

        if hours > 0 {
            return String(format: "%d:%02d:%02d", hours, minutes, seconds)
        }

        return String(format: "%d:%02d", minutes, seconds)
    }

    var formattedFrameRate: String {
        guard let frameRate, frameRate.isFinite, frameRate > 0 else {
            return "Not reported"
        }

        return String(format: "%.2f FPS", frameRate)
    }
}
