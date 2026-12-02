import AVKit
import SwiftUI
import UIKit

private enum NOVAExportPreview: String, CaseIterable, Identifiable {
    case original = "Original"
    case exported = "Exported"
    var id: String { rawValue }
}

struct NOVAExportView: View {
    @ObservedObject var model: NOVACompressionViewModel
    @State private var previewSelection: NOVAExportPreview = .exported
    @State private var player = AVPlayer()
    @State private var isFilePickerPresented = false
    @State private var fileExportMessage: String?

    private var outputURL: URL? { model.outputURL }
    private var outputSize: Int64 { model.outputSize ?? 0 }
    private var duration: Double { max(model.inspection.duration, 0.1) }
    private var savedBytes: Int64 { model.media.fileSize - outputSize }
    private var savedPercent: Double {
        guard model.media.fileSize > 0 else { return 0 }
        return Double(savedBytes) / Double(model.media.fileSize) * 100
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                header
                previewCard
                comparisonCard
                metadataCard
                exportActions
            }
            .padding(VANTATheme.pageInset)
            .frame(maxWidth: 760)
            .frame(maxWidth: .infinity)
        }
        .background(VANTATheme.background.ignoresSafeArea())
        .navigationTitle("Export")
        .navigationBarTitleDisplayMode(.inline)
        .task { configurePlayer() }
        .onChange(of: previewSelection) { _ in configurePlayer() }
        .onDisappear {
            player.pause()
            player.replaceCurrentItem(with: nil)
        }
        .sheet(isPresented: $isFilePickerPresented) {
            if let outputURL {
                NOVAExportDocumentPicker(url: outputURL) { urls in
                    isFilePickerPresented = false
                    fileExportMessage = urls.isEmpty ? "Export to Files was cancelled." : "Video exported to Files."
                }
                .ignoresSafeArea()
            }
        }
        .alert("Files Export", isPresented: Binding(
            get: { fileExportMessage != nil },
            set: { if !$0 { fileExportMessage = nil } }
        )) {
            Button("OK", role: .cancel) { fileExportMessage = nil }
        } message: {
            Text(fileExportMessage ?? "")
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 7) {
            Label("NOVA · EXPORT COMPLETE", systemImage: "checkmark.circle.fill")
                .font(.system(size: 10, weight: .bold))
                .tracking(1.1)
                .foregroundStyle(VANTATheme.teal)
            Text("Your video is ready.")
                .font(.system(size: 25, weight: .bold, design: .rounded))
                .foregroundStyle(VANTATheme.textPrimary)
            Text(model.media.filename)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(VANTATheme.textSecondary)
                .lineLimit(2)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var previewCard: some View {
        VANTACard(padding: 12) {
            VStack(alignment: .leading, spacing: 11) {
                Picker("Preview version", selection: $previewSelection) {
                    ForEach(NOVAExportPreview.allCases) { selection in
                        Text(selection.rawValue).tag(selection)
                    }
                }
                .pickerStyle(.segmented)
                VideoPlayer(player: player)
                    .aspectRatio(CGFloat(model.inspection.aspectRatio), contentMode: .fit)
                    .clipShape(RoundedRectangle(cornerRadius: 14))
                TimelineView(.periodic(from: .now, by: 0.25)) { _ in
                    VStack(spacing: 5) {
                        Slider(
                            value: Binding(
                                get: {
                                    let seconds = player.currentTime().seconds
                                    return seconds.isFinite ? min(max(seconds, 0), duration) : 0
                                },
                                set: { seconds in
                                    player.seek(to: CMTime(seconds: seconds, preferredTimescale: 600))
                                }
                            ),
                            in: 0...duration
                        )
                        .tint(VANTATheme.cyan)
                        .accessibilityLabel("Preview timeline")
                        HStack {
                            Text(formatTime(player.currentTime().seconds))
                            Spacer()
                            Text(formatTime(duration))
                        }
                        .font(.system(size: 10, weight: .medium, design: .monospaced))
                        .foregroundStyle(VANTATheme.textTertiary)
                    }
                }
                Text(previewSelection == .original ? "Original source preview" : "Compressed \(model.videoCodec.displayName) output preview")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(VANTATheme.textSecondary)
            }
        }
    }

    private var comparisonCard: some View {
        VANTACard {
            VStack(alignment: .leading, spacing: 12) {
                sectionTitle("FILE SIZE COMPARISON")
                HStack(alignment: .firstTextBaseline) {
                    metric("Original", value: ByteCountFormatter.string(fromByteCount: model.media.fileSize, countStyle: .file))
                    Spacer()
                    Image(systemName: "arrow.right")
                        .foregroundStyle(VANTATheme.textTertiary)
                    Spacer()
                    metric("Exported", value: ByteCountFormatter.string(fromByteCount: outputSize, countStyle: .file))
                }
                Divider().overlay(VANTATheme.border)
                HStack(alignment: .firstTextBaseline) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(savedBytes >= 0 ? "SPACE SAVED" : "SIZE INCREASE")
                            .font(.system(size: 9, weight: .bold))
                            .tracking(1)
                            .foregroundStyle(VANTATheme.textTertiary)
                        Text(ByteCountFormatter.string(fromByteCount: abs(savedBytes), countStyle: .file))
                            .font(.system(size: 22, weight: .bold, design: .rounded))
                            .foregroundStyle(savedBytes >= 0 ? VANTATheme.teal : VANTATheme.amber)
                    }
                    Spacer()
                    Text(savedBytes >= 0
                         ? String(format: "%.1f%% smaller", savedPercent)
                         : String(format: "%.1f%% larger", abs(savedPercent)))
                        .font(.system(size: 16, weight: .bold, design: .rounded))
                        .foregroundStyle(savedBytes >= 0 ? VANTATheme.teal : VANTATheme.amber)
                }
                Text(savedBytes >= 0
                     ? "The exported file is smaller than the original."
                     : "The exported file is larger. This can happen when the source is already efficiently compressed.")
                    .font(.system(size: 11))
                    .foregroundStyle(VANTATheme.textSecondary)
            }
        }
    }

    private var metadataCard: some View {
        VANTACard {
            VStack(alignment: .leading, spacing: 0) {
                sectionTitle("EXPORT METADATA").padding(.bottom, 8)
                metadataRow("Container", value: "MP4")
                metadataRow("Video codec", value: model.videoCodec.displayName)
                metadataRow("Audio", value: model.plan?.audioBitrate == nil ? "None" : "AAC")
                metadataRow("Profile", value: model.profile.title)
                metadataRow("Output resolution", value: "\(model.plan?.dimensions.width ?? model.inspection.width) × \(model.plan?.dimensions.height ?? model.inspection.height)")
                metadataRow("Frame rate", value: model.inspection.formattedFrameRate)
                metadataRow("Duration", value: model.inspection.formattedDuration)
                metadataRow("Actual file size", value: ByteCountFormatter.string(fromByteCount: outputSize, countStyle: .file))
                metadataRow("Photos", value: model.photosSaveStatus)
            }
        }
    }

    private var exportActions: some View {
        VStack(spacing: 10) {
            Button {
                isFilePickerPresented = true
            } label: {
                Label("Export to Files", systemImage: "folder")
                    .font(.system(size: 14, weight: .semibold))
                    .frame(maxWidth: .infinity)
                    .frame(height: 50)
                    .background(VANTATheme.surfaceRaised, in: RoundedRectangle(cornerRadius: 14))
                    .foregroundStyle(VANTATheme.textPrimary)
            }
            if let outputURL {
                ShareLink(item: outputURL) {
                    Label("Share to Social Apps", systemImage: "square.and.arrow.up")
                        .font(.system(size: 14, weight: .semibold))
                        .frame(maxWidth: .infinity)
                        .frame(height: 50)
                        .background(VANTATheme.cyan, in: RoundedRectangle(cornerRadius: 14))
                        .foregroundStyle(VANTATheme.background)
                }
            }
            HStack(spacing: 7) {
                Image(systemName: model.didSaveToPhotos ? "checkmark.circle.fill" : "photo")
                    .foregroundStyle(model.didSaveToPhotos ? VANTATheme.teal : VANTATheme.textSecondary)
                Text(model.photosSaveStatus)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(VANTATheme.textSecondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if !model.didSaveToPhotos && !model.isSavingToPhotos, let outputURL {
                Button {
                    Task { await model.saveCompletedExportToPhotos(outputURL) }
                } label: {
                    Label("Retry Save to Photos", systemImage: "photo.badge.plus")
                        .font(.system(size: 12, weight: .semibold))
                }
                .tint(VANTATheme.cyan)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    private func configurePlayer() {
        player.pause()
        let url = previewSelection == .original ? model.media.url : model.outputURL
        guard let url else { return }
        player.replaceCurrentItem(with: AVPlayerItem(url: url))
        player.seek(to: .zero)
    }

    private func formatTime(_ seconds: Double) -> String {
        guard seconds.isFinite, seconds >= 0 else { return "0:00" }
        let total = Int(seconds)
        return String(format: "%d:%02d", total / 60, total % 60)
    }

    private func metric(_ title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title.uppercased())
                .font(.system(size: 9, weight: .bold))
                .foregroundStyle(VANTATheme.textTertiary)
            Text(value)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(VANTATheme.textPrimary)
        }
    }

    private func metadataRow(_ title: String, value: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Text(title)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(VANTATheme.textSecondary)
            Spacer(minLength: 8)
            Text(value)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(VANTATheme.textPrimary)
                .multilineTextAlignment(.trailing)
                .textSelection(.enabled)
        }
        .padding(.vertical, 8)
    }

    private func sectionTitle(_ title: String) -> some View {
        Text(title)
            .font(.system(size: 10, weight: .bold))
            .tracking(1)
            .foregroundStyle(VANTATheme.textTertiary)
    }
}

private struct NOVAExportDocumentPicker: UIViewControllerRepresentable {
    let url: URL
    let onCompletion: ([URL]) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(onCompletion: onCompletion)
    }

    func makeUIViewController(context: Context) -> UIDocumentPickerViewController {
        let picker = UIDocumentPickerViewController(forExporting: [url], asCopy: true)
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ controller: UIDocumentPickerViewController, context: Context) {}

    final class Coordinator: NSObject, UIDocumentPickerDelegate {
        private let onCompletion: ([URL]) -> Void

        init(onCompletion: @escaping ([URL]) -> Void) {
            self.onCompletion = onCompletion
        }

        func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
            onCompletion(urls)
        }

        func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) {
            onCompletion([])
        }
    }
}
