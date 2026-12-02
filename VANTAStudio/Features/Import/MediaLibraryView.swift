import SwiftUI

struct MediaLibraryView: View {
    @StateObject private var model = MediaImportViewModel()
    @State private var selectedMedia: ImportedMedia?

    var body: some View {
        Group {
            if model.recentMedia.isEmpty {
                VStack(spacing: 12) {
                    Image(systemName: "film.stack")
                        .font(.system(size: 30, weight: .light))
                        .foregroundStyle(VANTATheme.textTertiary)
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
                                Image(systemName: "film")
                                    .font(.system(size: 18, weight: .medium))
                                    .foregroundStyle(VANTATheme.cyan)
                                    .frame(width: 42, height: 42)
                                    .background(VANTATheme.surfaceRaised, in: RoundedRectangle(cornerRadius: 12))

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
                            }
                            .padding(.vertical, 4)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .listRowBackground(VANTATheme.surface)
                    }
                }
                .listStyle(.insetGrouped)
                .scrollContentBackground(.hidden)
            }
        }
        .background(VANTATheme.background.ignoresSafeArea())
        .navigationTitle("Library")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            await model.refresh()
        }
        .sheet(item: $selectedMedia) { media in
            VStack(alignment: .leading, spacing: 14) {
                Image(systemName: "film")
                    .font(.system(size: 25))
                    .foregroundStyle(VANTATheme.cyan)
                Text(media.filename)
                    .font(.system(size: 20, weight: .bold))
                    .foregroundStyle(VANTATheme.textPrimary)
                    .lineLimit(2)
                LabeledContent("File size", value: media.formattedFileSize)
                LabeledContent("Location", value: "On this device")
                Spacer(minLength: 0)
            }
            .padding(24)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(VANTATheme.background.ignoresSafeArea())
            .presentationDetents([.medium])
            .presentationDragIndicator(.visible)
        }
        .alert("Library unavailable", isPresented: Binding(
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
}
