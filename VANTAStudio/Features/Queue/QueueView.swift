import SwiftUI

private enum QueueSection: String, CaseIterable, Identifiable {
    case history = "History"
    case library = "Library"
    var id: String { rawValue }
}

@MainActor
final class NOVAHistoryViewModel: ObservableObject {
    @Published private(set) var records: [NOVAExportRecord] = []
    @Published private(set) var isLoading = true
    @Published var errorMessage: String?
    private let store = NOVAExportHistoryStore.shared

    func refresh() async {
        isLoading = true
        defer { isLoading = false }
        do {
            records = try await store.records()
            errorMessage = nil
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

struct QueueView: View {
    @StateObject private var model = NOVAHistoryViewModel()
    @State private var selectedSection: QueueSection = .history

    var body: some View {
        VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 14) {
                VStack(alignment: .leading, spacing: 5) {
                    Text("Queue")
                        .font(.system(size: 28, weight: .bold))
                        .foregroundStyle(VANTATheme.textPrimary)
                    Text("Your media workspace.")
                        .font(.system(size: 12))
                        .foregroundStyle(VANTATheme.textSecondary)
                }
                Picker("Queue section", selection: $selectedSection) {
                    ForEach(QueueSection.allCases) { section in
                        Text(section.rawValue).tag(section)
                    }
                }
                .pickerStyle(.segmented)
                .accessibilityLabel("Queue section")
            }
            .padding(.horizontal, VANTATheme.pageInset)
            .padding(.top, 18)
            .padding(.bottom, 14)

            if selectedSection == .history {
                historyContent
            } else {
                MediaLibraryView()
            }
        }
        .background(VANTATheme.background.ignoresSafeArea())
        .navigationTitle("Queue")
        .navigationBarTitleDisplayMode(.inline)
        .task { await model.refresh() }
    }

    private var historyContent: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Text("COMPLETED EXPORTS")
                        .font(.system(size: 10, weight: .bold))
                        .tracking(1)
                        .foregroundStyle(VANTATheme.textTertiary)
                    Spacer()
                    Text("\(model.records.count) items")
                        .font(.system(size: 11, weight: .semibold, design: .rounded))
                        .foregroundStyle(VANTATheme.textSecondary)
                }

                if model.isLoading {
                    ProgressView("Loading history…")
                        .tint(VANTATheme.cyan)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 28)
                } else if model.records.isEmpty {
                    VANTACard {
                        VStack(spacing: 10) {
                            Image(systemName: "clock.arrow.circlepath")
                                .font(.system(size: 28, weight: .light))
                                .foregroundStyle(VANTATheme.textTertiary)
                            Text("No compression history")
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundStyle(VANTATheme.textPrimary)
                            Text("Videos compressed with NOVA will appear here with their original and exported sizes.")
                                .font(.system(size: 12))
                                .foregroundStyle(VANTATheme.textSecondary)
                                .multilineTextAlignment(.center)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 18)
                    }
                } else {
                    ForEach(model.records) { record in
                        VANTACard {
                            VStack(alignment: .leading, spacing: 11) {
                                HStack(alignment: .top, spacing: 10) {
                                    Image(systemName: "film")
                                        .font(.system(size: 18))
                                        .foregroundStyle(VANTATheme.cyan)
                                        .frame(width: 36, height: 36)
                                        .background(VANTATheme.cyan.opacity(0.12), in: RoundedRectangle(cornerRadius: 10))
                                    VStack(alignment: .leading, spacing: 4) {
                                        Text(record.sourceFilename)
                                            .font(.system(size: 13, weight: .semibold))
                                            .foregroundStyle(VANTATheme.textPrimary)
                                            .lineLimit(2)
                                        Text(record.createdAt.formatted(date: .abbreviated, time: .shortened))
                                            .font(.system(size: 10))
                                            .foregroundStyle(VANTATheme.textTertiary)
                                    }
                                    Spacer(minLength: 4)
                                    Image(systemName: "checkmark.circle.fill")
                                        .foregroundStyle(VANTATheme.teal)
                                }
                                HStack(spacing: 12) {
                                    metric("Original", value: ByteCountFormatter.string(fromByteCount: record.sourceBytes, countStyle: .file))
                                    metric("Export", value: ByteCountFormatter.string(fromByteCount: record.outputBytes, countStyle: .file))
                                    metric("Profile", value: record.profile)
                                }
                                HStack(spacing: 6) {
                                    Image(systemName: record.isSavedToPhotos ? "photo.fill" : "externaldrive")
                                    Text(record.isSavedToPhotos ? "Saved to Photos" : (record.photosSaveError ?? "VANTA export stored"))
                                }
                                .font(.system(size: 10, weight: .medium))
                                .foregroundStyle(record.isSavedToPhotos ? VANTATheme.teal : VANTATheme.textSecondary)
                                if let url = record.outputURL,
                                   FileManager.default.fileExists(atPath: url.path) {
                                    ShareLink(item: url) {
                                        Label("Share export", systemImage: "square.and.arrow.up")
                                            .font(.system(size: 12, weight: .semibold))
                                    }
                                    .tint(VANTATheme.cyan)
                                } else {
                                    Label("VANTA copy removed", systemImage: "externaldrive.badge.minus")
                                        .font(.system(size: 11))
                                        .foregroundStyle(VANTATheme.textTertiary)
                                }
                            }
                        }
                    }
                }
                if let errorMessage = model.errorMessage {
                    Text(errorMessage)
                        .font(.system(size: 12))
                        .foregroundStyle(VANTATheme.coral)
                }
            }
            .padding(.horizontal, VANTATheme.pageInset)
            .padding(.bottom, 24)
            .frame(maxWidth: 900)
            .frame(maxWidth: .infinity)
        }
        .refreshable { await model.refresh() }
    }

    private func metric(_ title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title.uppercased())
                .font(.system(size: 9, weight: .bold))
                .foregroundStyle(VANTATheme.textTertiary)
            Text(value)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(VANTATheme.textPrimary)
                .lineLimit(1)
        }
    }
}
