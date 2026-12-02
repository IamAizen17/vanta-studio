import SwiftUI

struct PresetsView: View {
    @State private var selectedFilter: PresetFilter = .all
    @State private var selectedPresetID = EncodingPresetCatalog.selectedPresetID

    private var visiblePresets: [EncodingPreset] {
        switch selectedFilter {
        case .all: return EncodingPresetCatalog.all
        case .general: return EncodingPresetCatalog.all.filter { $0.platform == .general }
        case .whatsapp: return EncodingPresetCatalog.all.filter { $0.platform == .whatsapp }
        case .youtube: return EncodingPresetCatalog.all.filter { $0.platform == .youtube }
        }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                header
                Picker("Preset category", selection: $selectedFilter) {
                    ForEach(PresetFilter.allCases) { filter in
                        Text(filter.title).tag(filter)
                    }
                }
                .pickerStyle(.segmented)
                .accessibilityLabel("Filter encoding presets")
                VStack(spacing: 12) {
                    ForEach(visiblePresets) { preset in
                        presetCard(preset)
                    }
                }
                VANTACard {
                    VStack(alignment: .leading, spacing: 9) {
                        Label("Platform processing notice", systemImage: "info.circle")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(VANTATheme.cyan)
                        Text("These profiles prepare a compatible upload. They cannot disable WhatsApp or YouTube server-side processing, and cannot guarantee that a platform will preserve the original file. The StatusDrop workaround is documented from Android testing only; iOS behaviour has not been verified.")
                            .font(.system(size: 12))
                            .foregroundStyle(VANTATheme.textSecondary)
                        Text("NOVA preserves the source frame rate and does not automatically split long videos. Duration limits are enforced; output-size limits are estimates, not hard guarantees.")
                            .font(.system(size: 11))
                            .foregroundStyle(VANTATheme.textTertiary)
                    }
                }
            }
            .padding(VANTATheme.pageInset)
            .frame(maxWidth: 760)
            .frame(maxWidth: .infinity)
        }
        .background(VANTATheme.background.ignoresSafeArea())
        .navigationTitle("Presets")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 7) {
            Text("YOUR ENCODING PROFILES")
                .font(.system(size: 10, weight: .bold))
                .tracking(1.2)
                .foregroundStyle(VANTATheme.cyan)
            Text("Choose where your video is going.")
                .font(.system(size: 23, weight: .bold, design: .rounded))
                .foregroundStyle(VANTATheme.textPrimary)
            Text("Platform-specific settings are applied to NOVA when you open the compressor. You can change the active preset at any time.")
                .font(.system(size: 13))
                .foregroundStyle(VANTATheme.textSecondary)
        }
    }

    private func presetCard(_ preset: EncodingPreset) -> some View {
        let isSelected = selectedPresetID == preset.id
        return Button {
            EncodingPresetCatalog.select(preset)
            selectedPresetID = preset.id
        } label: {
            VANTACard {
                VStack(alignment: .leading, spacing: 11) {
                    HStack(alignment: .top, spacing: 10) {
                        Image(systemName: preset.platform.symbol)
                            .font(.system(size: 17, weight: .semibold))
                            .foregroundStyle(isSelected ? VANTATheme.cyan : VANTATheme.textSecondary)
                            .frame(width: 38, height: 38)
                            .background(VANTATheme.backgroundSecondary, in: RoundedRectangle(cornerRadius: 11))
                        VStack(alignment: .leading, spacing: 3) {
                            Text(preset.title)
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundStyle(VANTATheme.textPrimary)
                            Text(preset.subtitle)
                                .font(.system(size: 11, weight: .medium))
                                .foregroundStyle(VANTATheme.textTertiary)
                        }
                        Spacer(minLength: 6)
                        if isSelected {
                            Label("Active", systemImage: "checkmark.circle.fill")
                                .font(.system(size: 10, weight: .semibold))
                                .foregroundStyle(VANTATheme.teal)
                        } else {
                            Image(systemName: "circle")
                                .foregroundStyle(VANTATheme.textTertiary)
                        }
                    }
                    Text(preset.detail)
                        .font(.system(size: 12))
                        .foregroundStyle(VANTATheme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                    if let maximumDuration = preset.maximumDuration {
                        Text("Maximum source duration: \(Int(maximumDuration)) seconds")
                            .font(.system(size: 10, weight: .medium, design: .rounded))
                            .foregroundStyle(VANTATheme.textTertiary)
                    }
                    if let maximumBytes = preset.maximumEstimatedOutputBytes {
                        Text("Estimated output target: \(ByteCountFormatter.string(fromByteCount: maximumBytes, countStyle: .file))")
                            .font(.system(size: 10, weight: .medium, design: .rounded))
                            .foregroundStyle(VANTATheme.textTertiary)
                    }
                    if let workflowNote = preset.workflowNote {
                        Text(workflowNote)
                            .font(.system(size: 11))
                            .foregroundStyle(VANTATheme.amber)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    HStack {
                        Text(isSelected ? "Currently applied to NOVA" : "Use this preset")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(isSelected ? VANTATheme.teal : VANTATheme.cyan)
                        Spacer()
                        if !isSelected {
                            Image(systemName: "arrow.right")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(VANTATheme.cyan)
                        }
                    }
                }
            }
            .overlay {
                RoundedRectangle(cornerRadius: VANTATheme.cardRadius, style: .continuous)
                    .stroke(isSelected ? VANTATheme.cyan.opacity(0.7) : VANTATheme.border, lineWidth: isSelected ? 1.4 : 1)
            }
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityHint(isSelected ? "This is the active encoding preset." : "Sets this profile as the default for the NOVA compressor.")
    }
}

private enum PresetFilter: String, CaseIterable, Identifiable, Hashable {
    case all, general, whatsapp, youtube
    var id: String { rawValue }
    var title: String {
        switch self {
        case .all: return "All"
        case .general: return "General"
        case .whatsapp: return "WhatsApp"
        case .youtube: return "YouTube"
        }
    }
}
