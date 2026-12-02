import Foundation

enum EncodingPresetPlatform: String, CaseIterable, Identifiable, Hashable, Sendable {
    case general, whatsapp, youtube
    var id: String { rawValue }
    var title: String {
        switch self {
        case .general: return "General"
        case .whatsapp: return "WhatsApp"
        case .youtube: return "YouTube"
        }
    }
    var symbol: String {
        switch self {
        case .general: return "slider.horizontal.3"
        case .whatsapp: return "message"
        case .youtube: return "play.rectangle"
        }
    }
}

struct EncodingPreset: Identifiable, Equatable, Sendable {
    let id: String
    let platform: EncodingPresetPlatform
    let title: String
    let subtitle: String
    let detail: String
    let profile: NOVACompressionProfile
    let resolution: NOVAOutputResolution
    let standardFrameRateVideoBitrate: Int?
    let highFrameRateVideoBitrate: Int?
    let maximumAudioBitrate: Int?
    let maximumDuration: TimeInterval?
    let maximumEstimatedOutputBytes: Int64?
    let workflowNote: String?

    func targetVideoBitrate(frameRate: Double?) -> Int? {
        guard let standardFrameRateVideoBitrate else { return nil }
        let rate = frameRate.flatMap { $0.isFinite && $0 > 0 ? $0 : nil } ?? 30
        return rate > 30.5 ? (highFrameRateVideoBitrate ?? standardFrameRateVideoBitrate) : standardFrameRateVideoBitrate
    }
}

enum EncodingPresetCatalog {
    private static let selectionKey = "vanta.encoding-presets.selected-id"

    static let all: [EncodingPreset] = [
        EncodingPreset(
            id: "quality-first", platform: .general, title: "Standard Compression",
            subtitle: "Resolution-aware bitrate targeting",
            detail: "Restores VANTA's previous pixel-rate compression method. Lower output resolutions receive proportionally lower video bitrates.",
            profile: .quality, resolution: .original,
            standardFrameRateVideoBitrate: nil, highFrameRateVideoBitrate: nil,
            maximumAudioBitrate: nil, maximumDuration: nil, maximumEstimatedOutputBytes: nil, workflowNote: nil
        ),
        EncodingPreset(
            id: "whatsapp-status-hd", platform: .whatsapp, title: "Status HD · Short",
            subtitle: "1080p · approximately 29 seconds",
            detail: "VANTA's bitrate-targeted approximation of StatusDrop's 1080p, 29-second and 15.8 MB envelope. StatusDrop itself uses x264 CRF 23, not a fixed bitrate. VANTA preserves source frame rate rather than converting 60 FPS to 30 FPS.",
            profile: .quality, resolution: .p1080,
            standardFrameRateVideoBitrate: 4_000_000, highFrameRateVideoBitrate: 4_000_000,
            maximumAudioBitrate: 128_000, maximumDuration: 29, maximumEstimatedOutputBytes: 15_800_000,
            workflowNote: "Android-tested experimental workaround only; iOS behaviour is unverified. StatusDrop's tested flow delivers the prepared clip into a WhatsApp chat, the user saves it, sends the saved copy again from Gallery with HD enabled, then forwards the newly sent copy to My Status. VANTA has no delivery bot; initiating this with VANTA's share sheet is an unverified approximation. Avoid editing or trimming inside WhatsApp. This behaviour is undocumented and not guaranteed."
        ),
        EncodingPreset(
            id: "whatsapp-status-full", platform: .whatsapp, title: "Status HD · Full Length",
            subtitle: "1080p · up to 89 seconds",
            detail: "VANTA's bitrate-targeted approximation of StatusDrop's single-clip HD mode: 1080p H.264, up to 89 seconds and a 60 MB output ceiling. Requires a reliable connection; WhatsApp may still recompress it.",
            profile: .quality, resolution: .p1080,
            standardFrameRateVideoBitrate: 4_000_000, highFrameRateVideoBitrate: 4_000_000,
            maximumAudioBitrate: 128_000, maximumDuration: 89, maximumEstimatedOutputBytes: 60_000_000,
            workflowNote: "Android-tested experimental workflow only; iOS behaviour is unverified. StatusDrop's original delivery step is not part of VANTA. The VANTA share-sheet equivalent has not been tested. WhatsApp does not officially support HD Status uploads, so results vary."
        ),
        EncodingPreset(
            id: "whatsapp-status-compatible", platform: .whatsapp, title: "Status Compatibility",
            subtitle: "720p · smaller upload",
            detail: "VANTA's bitrate-targeted 720p H.264 profile, up to 59 seconds and a 15.8 MB estimated output ceiling. The bitrate target is an approximation of StatusDrop's x264 CRF 24 profile.",
            profile: .quality, resolution: .p720,
            standardFrameRateVideoBitrate: 1_900_000, highFrameRateVideoBitrate: 1_900_000,
            maximumAudioBitrate: 128_000, maximumDuration: 59, maximumEstimatedOutputBytes: 15_800_000, workflowNote: nil
        ),
        EncodingPreset(
            id: "youtube-1080-sdr", platform: .youtube, title: "YouTube · 1080p SDR",
            subtitle: "8 Mbps · 12 Mbps above 30 FPS",
            detail: "MP4 H.264 High, CABAC, frame reordering, 2-second keyframe interval and network-optimized output. Uses YouTube's published SDR bitrate recommendations for 1080p.",
            profile: .quality, resolution: .p1080,
            standardFrameRateVideoBitrate: 8_000_000, highFrameRateVideoBitrate: 12_000_000,
            maximumAudioBitrate: 384_000, maximumDuration: nil, maximumEstimatedOutputBytes: nil,
            workflowNote: "The source frame rate is preserved. This profile is SDR-oriented; it does not perform HDR-to-SDR tone mapping or guarantee every YouTube bitstream requirement."
        ),
        EncodingPreset(
            id: "youtube-1440-sdr", platform: .youtube, title: "YouTube · 1440p SDR",
            subtitle: "16 Mbps · 24 Mbps above 30 FPS",
            detail: "MP4 H.264 High with YouTube's published SDR upload bitrate recommendations for 1440p. Uses 16 Mbps at standard frame rates and 24 Mbps above 30 FPS.",
            profile: .quality, resolution: .p1440,
            standardFrameRateVideoBitrate: 16_000_000, highFrameRateVideoBitrate: 24_000_000,
            maximumAudioBitrate: 384_000, maximumDuration: nil, maximumEstimatedOutputBytes: nil,
            workflowNote: "The source frame rate is preserved. The source bitrate is never increased. 1440p output requires a source at least this large and an encoder that accepts the requested dimensions."
        ),
        EncodingPreset(
            id: "youtube-2160-sdr", platform: .youtube, title: "YouTube · 4K SDR",
            subtitle: "40 Mbps · 60 Mbps above 30 FPS",
            detail: "MP4 H.264 High with a target inside YouTube's published SDR upload range for 2160p: 40 Mbps at standard frame rates and 60 Mbps above 30 FPS.",
            profile: .quality, resolution: .p2160,
            standardFrameRateVideoBitrate: 40_000_000, highFrameRateVideoBitrate: 60_000_000,
            maximumAudioBitrate: 384_000, maximumDuration: nil, maximumEstimatedOutputBytes: nil,
            workflowNote: "The source frame rate is preserved. The source bitrate is never increased. 4K output requires a source at least this large and an encoder that accepts the requested dimensions."
        ),
        EncodingPreset(
            id: "youtube-720-sdr", platform: .youtube, title: "YouTube · 720p SDR",
            subtitle: "5 Mbps · 7.5 Mbps above 30 FPS",
            detail: "MP4 H.264 High with YouTube's published SDR bitrate recommendations for 720p. Preserves the source frame rate and does not upscale.",
            profile: .quality, resolution: .p720,
            standardFrameRateVideoBitrate: 5_000_000, highFrameRateVideoBitrate: 7_500_000,
            maximumAudioBitrate: 384_000, maximumDuration: nil, maximumEstimatedOutputBytes: nil,
            workflowNote: "The source frame rate is preserved. This profile does not perform HDR-to-SDR tone mapping."
        )
    ]

    static var selectedPresetID: String {
        let stored = UserDefaults.standard.string(forKey: selectionKey)
        return all.first(where: { $0.id == stored })?.id ?? "quality-first"
    }

    static func preset(for id: String) -> EncodingPreset {
        all.first(where: { $0.id == id }) ?? all[0]
    }

    static func select(_ preset: EncodingPreset) {
        UserDefaults.standard.set(preset.id, forKey: selectionKey)
    }
}
