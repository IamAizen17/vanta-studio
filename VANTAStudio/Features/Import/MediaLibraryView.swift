import SwiftUI

struct MediaLibraryView: View {
    @StateObject private var model = MediaImportViewModel()
    @State private var selectedMedia: ImportedMedia?
    @State private var mediaToDelete: ImportedMedia?
    @State private var isDeleteConfirmationPresented = false

    var body: some View {
        Group {
            if model.isLoadingLibrary {
                ProgressView("Loading your library…")
                    .tint(VANTATheme.cyan)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if model.recentMedia.isEmpty {
                VStack(spacing: 12) {
                    Image(systemName: "film.stack")
                        .font(.system(size: 30, weight: .light))
                        .foregroundStyle(VANTATheme.textTertiary)
                        .accessibilityHidden(true)
                    Text("Your library is empty")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(VANTATheme.textPrimary)
                    Text("Videos imported from Photos or Files will appear here.")
                        .font(.system(size: 13))
                        .foregroundStyle(VANTATheme.textSecondary)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: 280)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                List {
                    ForEach(model.recentMedia) { media in
                        Button {
                            selectedMedia = media
                        } label: {
                            HStack(spacing: 12) {
                                MediaThumbnailView(media: media, size: 42)

                                VStack(alignment: .leading, spacing: 4) {
                                    Text(media.filename)
                                        .font(.system(size: 13, weight: .semibold))
                                        .foregroundStyle(VANTATheme.textPrimary)
                                        .lineLimit(1)
                                    Text("\(media.formattedFileSize) · Stored on this device")
                                        .font(.system(size: 11))
                                        .foregroundStyle(VANTATheme.textTertiary)
                                }

                                Spacer()

                                Image(systemName: "chevron.right")
                                    .font(.system(size: 10, weight: .semibold))
                                    .foregroundStyle(VANTATheme.textTertiary)
                                    .accessibilityHidden(true)
                            }
                            .padding(.vertical, 4)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityElement(children: .combine)
                        .accessibilityHint("Opens video preview and metadata.")
                        .listRowBackground(VANTATheme.surface)
                        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                            Button(role: .destructive) {
                                requestDelete(media)
                            } label: {
                                Label("Delete", systemImage: "trash")
                            }
                        }
                        .contextMenu {
                            Button(role: .destructive) {
                                requestDelete(media)
                            } label: {
                                Label("Delete from Library", systemImage: "trash")
                            }
                        }
                    }
                }
                .listStyle(.insetGrouped)
                .scrollContentBackground(.hidden)
                .refreshable {
                    await model.refresh()
                }
            }
        }
        .background(VANTATheme.background.ignoresSafeArea())
        .safeAreaInset(edge: .bottom, spacing: 0) {
            Text("Swipe left on a video to delete it from your VANTA Library.")
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(VANTATheme.textTertiary)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 9)
                .background(VANTATheme.background)
        }
        .navigationTitle("Library")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $selectedMedia) { media in
            MediaReviewView(media: media)
                .id(media.id)
                .presentationDetents([.large])
                .presentationDragIndicator(.visible)
        }
        .confirmationDialog(
            "Remove from VANTA Library?",
            isPresented: $isDeleteConfirmationPresented,
            titleVisibility: .visible
        ) {
            Button("Delete Video", role: .destructive) {
                guard let media = mediaToDelete else { return }
                mediaToDelete = nil
                Task {
                    await model.delete(media)
                }
            }
            Button("Cancel", role: .cancel) {
                mediaToDelete = nil
            }
        } message: {
            Text("Only the VANTA library copy will be deleted. The original video in Photos or Files remains untouched.")
        }
        .alert("Unable to update library", isPresented: Binding(
            get: { model.errorMessage != nil },
            set: { if !$0 { model.errorMessage = nil } }
        )) {
            Button("OK", role: .cancel) {
                model.errorMessage = nil
            }
        } message: {
            Text(model.errorMessage ?? "Please try again.")
        }
    }

    private func requestDelete(_ media: ImportedMedia) {
        mediaToDelete = media
        isDeleteConfirmationPresented = true
    }
}
