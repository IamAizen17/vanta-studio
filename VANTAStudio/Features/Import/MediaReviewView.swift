import AVKit
import Combine
import SwiftUI

@MainActor
final class MediaReviewViewModel: ObservableObject {
    @Published private(set) var inspection: MediaInspection?
    @Published private(set) var isLoading = false
    @Published private(set) var errorMessage: String?

    private let media: ImportedMedia

    init(media: ImportedMedia) {
        self.media = media
    }

    func load() async {
        guard !isLoading, inspection == nil else { return }
        isLoading = true
        defer { isLoading = false }

        do {
            let result = try await MediaInspector.shared.inspect(media)
            try Task.checkCancellation()
            inspection = result
            errorMessage = nil
        } catch is CancellationError {
            return
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func retry() async {
        errorMessage = nil
        inspection = nil
        await load()
    }

}

@MainActor
struct MediaReviewView: View {
    let media: ImportedMedia

    @Environment(\.dismiss) private var dismiss
    @StateObject private var model: MediaReviewViewModel
    @State private var player: AVPlayer

    init(media: ImportedMedia) {
        self.media = media
        _model = StateObject(wrappedValue: MediaReviewViewModel(media: media))
        _player = State(initialValue: AVPlayer(url: media.url))
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    preview

                    sourceSummary

                    if let inspection = model.inspection {
                        metadataCard(inspection)
                    } else if model.isLoading {
                        VANTACard {
                            HStack(spacing: 12) {
                                ProgressView()
                                    .tint(VANTATheme.cyan)
                                    .accessibilityLabel("Loading video metadata")
                                Text("Reading video metadata…")
                                    .font(.system(size: 13, weight: .medium))
                                    .foregroundStyle(VANTATheme.textSecondary)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    } else if let errorMessage = model.errorMessage {
                        VANTACard {
                            VStack(alignment: .leading, spacing: 10) {
                                Label("Inspection failed", systemImage: "exclamationmark.triangle")
                                    .font(.system(size: 14, weight: .semibold))
                                    .foregroundStyle(VANTATheme.coral)
                                Text(errorMessage)
                                    .font(.system(size: 13))
                                    .foregroundStyle(VANTATheme.textSecondary)
                                Button("Try Again") {
                                    Task { await model.retry() }
                                }
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(VANTATheme.cyan)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }

                    if let inspection = model.inspection {
                        NavigationLink {
                            NOVACompressionView(media: media, inspection: inspection)
                        } label: {
                            HStack(spacing: 9) {
                                Image(systemName: "arrow.down.right.and.arrow.up.left")
                                Text("Continue to Compression")
                            }
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(VANTATheme.background)
                            .frame(maxWidth: .infinity)
                            .frame(height: 52)
                            .background(VANTATheme.cyan, in: RoundedRectangle(cornerRadius: 15))
                        }
                        .accessibilityHint("Choose compression quality and output resolution.")
                    }
                }
                .padding(VANTATheme.pageInset)
                .frame(maxWidth: 900)
                .frame(maxWidth: .infinity)
            }
            .background(VANTATheme.background.ignoresSafeArea())
            .navigationTitle("Review Media")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Done") { dismiss() }
                }
            }
        }
        .task {
            await model.load()
        }
        .onDisappear {
            player.pause()
            player.replaceCurrentItem(with: nil)
        }
    }

    private var preview: some View {
        VideoPlayer(player: player)
            .aspectRatio(CGFloat(model.inspection?.aspectRatio ?? 16.0 / 9.0), contentMode: .fit)
            .frame(maxWidth: .infinity)
            .background(.black, in: RoundedRectangle(cornerRadius: 18))
            .clipShape(RoundedRectangle(cornerRadius: 18))
            .overlay(alignment: .topLeading) {
                Label("SOURCE PREVIEW", systemImage: "play.rectangle")
                    .font(.system(size: 9, weight: .bold))
                    .tracking(0.8)
                    .foregroundStyle(.white)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 7)
                    .background(.black.opacity(0.6), in: Capsule())
                    .padding(12)
            }
            .overlay {
                if model.isLoading {
                    ProgressView()
                        .tint(.white)
                        .accessibilityLabel("Loading video preview")
                        .padding(14)
                        .background(.black.opacity(0.55), in: Circle())
                }
            }
    }

    private var sourceSummary: some View {
        VANTACard {
            VStack(alignment: .leading, spacing: 10) {
                Label("READY TO ENCODE", systemImage: "checkmark.seal")
                    .font(.system(size: 10, weight: .bold))
                    .tracking(1)
                    .foregroundStyle(VANTATheme.cyan)
                Text(media.filename)
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(VANTATheme.textPrimary)
                    .lineLimit(2)
                HStack(spacing: 16) {
                    sourceMetric("FILE SIZE", value: media.formattedFileSize)
                    if let inspection = model.inspection {
                        sourceMetric("RESOLUTION", value: inspection.resolution)
                        sourceMetric("FRAME RATE", value: inspection.formattedFrameRate)
                    } else {
                        sourceMetric("STATUS", value: model.isLoading ? "Inspecting…" : "Pending")
                    }
                }
            }
        }
    }

    private func sourceMetric(_ title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title)
                .font(.system(size: 9, weight: .bold))
                .foregroundStyle(VANTATheme.textTertiary)
            Text(value)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(VANTATheme.textPrimary)
                .lineLimit(1)
        }
    }

    private func metadataCard(_ inspection: MediaInspection) -> some View {
        VANTACard(padding: 16) {
            VStack(alignment: .leading, spacing: 0) {
                Text("VIDEO INFORMATION")
                    .font(.system(size: 10, weight: .bold))
                    .tracking(1.1)
                    .foregroundStyle(VANTATheme.textTertiary)
                    .padding(.bottom, 12)

                metadataRow("Duration", value: inspection.formattedDuration)
                metadataRow("Resolution", value: inspection.resolution)
                metadataRow("Nominal FPS", value: inspection.formattedFrameRate)
                metadataRow("Video codec", value: inspection.videoCodec)
                metadataRow("File extension", value: inspection.fileExtension)
                metadataRow(
                    "Audio",
                    value: inspection.audioTracks.isEmpty
                        ? "No audio track detected"
                        : "\(inspection.audioTracks.count) track(s)"
                )

                ForEach(inspection.audioTracks) { track in
                    metadataRow("Audio \(track.id + 1)", value: track.formattedDescription)
                }
            }
        }
    }

    private func metadataRow(_ title: String, value: String) -> some View {
        HStack(alignment: .top, spacing: 16) {
            Text(title)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(VANTATheme.textSecondary)

            Spacer(minLength: 12)

            Text(value)
                .font(.system(size: 12, weight: .semibold, design: .rounded))
                .foregroundStyle(VANTATheme.textPrimary)
                .multilineTextAlignment(.trailing)
                .textSelection(.enabled)
        }
        .padding(.vertical, 9)
        .accessibilityElement(children: .combine)
    }
}
