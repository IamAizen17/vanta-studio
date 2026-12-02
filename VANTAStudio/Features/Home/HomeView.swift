import SwiftUI
import PhotosUI
import UniformTypeIdentifiers

struct HomeView: View {
    let onSelectTab: (AppTab) -> Void
    @ObservedObject var importModel: MediaImportViewModel

    @State private var selectedPhoto: PhotosPickerItem?
    @State private var isPhotosPickerPresented = false
    @State private var isFileImporterPresented = false
    @State private var activeSheet: HomeSheet?
    @State private var isPresetsPresented = false
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var brandGlow = false

    private var columns: [GridItem] {
        let count = verticalSizeClass == .compact ? 4 : 2
        return Array(repeating: GridItem(.flexible(), spacing: 12), count: count)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 26) {
                header
                heroCard
                quickTools
                recentProjects
            }
            .padding(.horizontal, VANTATheme.pageInset)
            .padding(.top, verticalSizeClass == .compact ? 10 : 18)
            .padding(.bottom, 28)
            .frame(maxWidth: 900)
            .frame(maxWidth: .infinity)
        }
        .background(VANTATheme.background.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
        .navigationDestination(isPresented: $isPresetsPresented) {
            PresetsView()
        }
        .photosPicker(
            isPresented: $isPhotosPickerPresented,
            selection: $selectedPhoto,
            matching: .videos,
            photoLibrary: .shared()
        )
        .onChange(of: importModel.selectedMediaForReview) { media in
            guard let media else { return }
            activeSheet = .media(media)
            importModel.clearReviewRequest()
        }
        .onChange(of: selectedPhoto) { item in
            guard let item else { return }
            importModel.importPhoto(item)
            selectedPhoto = nil
        }
        .fileImporter(
            isPresented: $isFileImporterPresented,
            allowedContentTypes: [.movie, .mpeg4Movie, .quickTimeMovie, .video],
            allowsMultipleSelection: false
        ) { result in
            importModel.importFile(result)
        }
        .alert("Unable to import video", isPresented: Binding(
            get: { importModel.errorMessage != nil },
            set: { if !$0 { importModel.errorMessage = nil } }
        )) {
            Button("OK", role: .cancel) {
                importModel.errorMessage = nil
            }
        } message: {
            Text(importModel.errorMessage ?? "Please try another video.")
        }
        .sheet(item: $activeSheet) { sheet in
            Group {
                switch sheet {
                case .tool(let tool):
                    ToolInfoSheet(tool: tool)
                case .media(let media):
                    MediaReviewView(media: media)
                        .id(media.id)
                }
            }
            .presentationDetents(activeSheet?.isMedia == true ? [.large] : [.medium])
            .presentationDragIndicator(.visible)
        }
    }

    private var header: some View {
        HStack(spacing: 12) {
            Image("VANTABrandMark")
                .resizable()
                .scaledToFit()
                .frame(width: 48, height: 48)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .stroke(VANTATheme.cyan.opacity(0.22), lineWidth: 1)
                }
                .shadow(color: VANTATheme.cyan.opacity(0.16), radius: 14, y: 0)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 3) {
                Text("VANTA")
                    .font(.system(size: 12, weight: .bold, design: .rounded))
                    .tracking(3.2)
                    .foregroundStyle(VANTATheme.cyan)
                    .shadow(color: VANTATheme.cyan.opacity(brandGlow ? 0.34 : 0.08), radius: brandGlow ? 16 : 5)

                Text("STUDIO")
                    .font(.system(size: 23, weight: .bold, design: .rounded))
                    .tracking(0.5)
                    .foregroundStyle(VANTATheme.textPrimary)
                    .shadow(color: VANTATheme.cyan.opacity(brandGlow ? 0.12 : 0.02), radius: brandGlow ? 12 : 2)

                Text("Precision video processing")
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(VANTATheme.textTertiary)
            }

            Spacer(minLength: 0)
        }
        .onAppear {
            guard !reduceMotion else { return }
            brandGlow = true
        }
        .animation(
            reduceMotion ? nil : .easeInOut(duration: 2.2).repeatForever(autoreverses: true),
            value: brandGlow
        )
        .accessibilityElement(children: .combine)
        .accessibilityLabel("VANTA STUDIO. Precision video processing.")
    }

    private var heroCard: some View {
        VStack(alignment: .leading, spacing: verticalSizeClass == .compact ? 11 : 18) {
            HStack {
                Label("CREATOR WORKSPACE", systemImage: "circle.grid.2x2.fill")
                    .font(.system(size: 10, weight: .bold))
                    .tracking(1.2)
                    .foregroundStyle(.white.opacity(0.78))

                Spacer()

                Text("BETA 0.1")
                    .font(.system(size: 10, weight: .bold, design: .rounded))
                    .tracking(0.8)
                    .foregroundStyle(.white.opacity(0.85))
            }

            VStack(alignment: .leading, spacing: 7) {
                Text("Make every\nframe count.")
                    .font(.system(size: verticalSizeClass == .compact ? 25 : 31, weight: .bold, design: .rounded))
                    .tracking(-0.8)
                    .foregroundStyle(.white)
                    .fixedSize(horizontal: false, vertical: true)

                Text("Your video workspace starts here. Import a clip to build your local library.")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(.white.opacity(0.78))
                    .fixedSize(horizontal: false, vertical: true)
            }

            HStack(spacing: 10) {
                Button {
                    isPhotosPickerPresented = true
                } label: {
                    Label(importModel.isImporting ? "Importing…" : "Import from Photos", systemImage: "photo.badge.plus")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(VANTATheme.background)
                        .frame(maxWidth: .infinity)
                        .frame(height: 48)
                        .background(.white, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
                .disabled(importModel.isImporting)

                Button {
                    isFileImporterPresented = true
                } label: {
                    Image(systemName: "folder")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(width: 48, height: 48)
                        .background(.white.opacity(0.16), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 14).stroke(.white.opacity(0.18), lineWidth: 1))
                }
                .disabled(importModel.isImporting)
                .accessibilityLabel("Browse Files")
            }

            if importModel.isImporting {
                HStack(spacing: 12) {
                    if let progress = importModel.importProgress {
                        ProgressView(value: progress)
                            .tint(.white)
                            .frame(width: 76)
                    } else {
                        ProgressView()
                            .tint(.white)
                    }

                    Text(
                        importModel.isCancellingImport
                            ? "Cancelling import…"
                            : importModel.importProgress.map { "Importing \(Int($0 * 100))%" } ?? "Importing video…"
                    )
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.white.opacity(0.88))
                    .lineLimit(1)

                    Spacer(minLength: 4)

                    Button("Cancel") {
                        importModel.cancelImport()
                    }
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(minWidth: 44, minHeight: 44)
                    .disabled(importModel.isCancellingImport)
                    .accessibilityHint("Stops the current video import.")
                }
            }
        }
        .padding(verticalSizeClass == .compact ? 14 : 20)
        .background {
            ZStack(alignment: .topTrailing) {
                LinearGradient(
                    colors: [
                        Color(red: 20.0 / 255.0, green: 108.0 / 255.0, blue: 151.0 / 255.0),
                        Color(red: 34.0 / 255.0, green: 67.0 / 255.0, blue: 126.0 / 255.0),
                        Color(red: 22.0 / 255.0, green: 43.0 / 255.0, blue: 70.0 / 255.0)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )

                Circle()
                    .fill(.white.opacity(0.08))
                    .frame(width: 190, height: 190)
                    .offset(x: 62, y: -92)

                Circle()
                    .stroke(.white.opacity(0.12), lineWidth: 1)
                    .frame(width: 145, height: 145)
                    .offset(x: 28, y: -56)
            }
            .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        }
    }

    private var quickTools: some View {
        VStack(alignment: .leading, spacing: 14) {
            VANTASectionHeader(title: "Quick Tools")

            LazyVGrid(columns: columns, spacing: 12) {
                ForEach(HomeTool.allCases) { tool in
                    Button {
                        if tool == .aiStudio {
                            onSelectTab(.aiStudio)
                        } else if tool == .compressor {
                            isPhotosPickerPresented = true
                        } else if tool == .presets {
                            isPresetsPresented = true
                        } else {
                            activeSheet = .tool(tool)
                        }
                    } label: {
                        VStack(alignment: .leading, spacing: 15) {
                            Image(systemName: tool.symbol)
                                .font(.system(size: 19, weight: .semibold))
                                .foregroundStyle(tool.tint)
                                .frame(width: 42, height: 42)
                                .background(tool.tint.opacity(0.13), in: RoundedRectangle(cornerRadius: 13, style: .continuous))

                            VStack(alignment: .leading, spacing: 4) {
                                Text(tool.title)
                                    .font(.system(size: 14, weight: .semibold))
                                    .foregroundStyle(VANTATheme.textPrimary)
                                Text(tool.subtitle)
                                    .font(.system(size: 11, weight: .medium))
                                    .foregroundStyle(VANTATheme.textTertiary)
                                    .lineLimit(2)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .padding(15)
                        .frame(maxWidth: .infinity, minHeight: 126, alignment: .leading)
                        .background(VANTATheme.surface, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 18).stroke(VANTATheme.border, lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var recentProjects: some View {
        VStack(alignment: .leading, spacing: 14) {
            VANTASectionHeader(title: "Recent Media")

            if let statusMessage = importModel.statusMessage {
                Label(statusMessage, systemImage: "checkmark.circle.fill")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(VANTATheme.teal)
                    .fixedSize(horizontal: false, vertical: true)
            }

            if importModel.isLoadingLibrary {
                VANTACard {
                    HStack(spacing: 10) {
                        ProgressView().tint(VANTATheme.cyan)
                        Text("Loading your local library…")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(VANTATheme.textSecondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            } else if importModel.recentMedia.isEmpty {
                VANTACard {
                    VStack(spacing: 10) {
                        Image(systemName: "film.stack")
                            .font(.system(size: 26, weight: .light))
                            .foregroundStyle(VANTATheme.textTertiary)
                            .accessibilityHidden(true)
                        Text("Your library is ready")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(VANTATheme.textPrimary)
                        Text("Videos you import will appear here. Your local files stay on this device.")
                            .font(.system(size: 12))
                            .foregroundStyle(VANTATheme.textSecondary)
                            .multilineTextAlignment(.center)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                }
            } else {
                VStack(spacing: 10) {
                    ForEach(importModel.recentMedia.prefix(5)) { media in
                        Button {
                            activeSheet = .media(media)
                        } label: {
                            RecentMediaRow(media: media)
                        }
                        .buttonStyle(.plain)
                        .accessibilityElement(children: .combine)
                        .accessibilityHint("Opens video preview and metadata.")
                    }
                }
            }
        }
    }
}

private enum HomeSheet: Identifiable {
    case tool(HomeTool)
    case media(ImportedMedia)

    var id: String {
        switch self {
        case .tool(let tool): return "tool-\(tool.id)"
        case .media(let media): return "media-\(media.id)"
        }
    }

    var isMedia: Bool {
        if case .media = self { return true }
        return false
    }
}

private enum HomeTool: String, CaseIterable, Identifiable {
    case compressor
    case aiStudio
    case advancedEncoder
    case presets

    var id: String { rawValue }

    var title: String {
        switch self {
        case .compressor: return "Compressor"
        case .aiStudio: return "AI Studio"
        case .advancedEncoder: return "Advanced Encoder"
        case .presets: return "Presets"
        }
    }

    var subtitle: String {
        switch self {
        case .compressor: return "Reduce video size"
        case .aiStudio: return "Enhance every frame"
        case .advancedEncoder: return "Fine-tune output"
        case .presets: return "Your encoding profiles"
        }
    }

    var symbol: String {
        switch self {
        case .compressor: return "arrow.down.right.and.arrow.up.left"
        case .aiStudio: return "sparkles"
        case .advancedEncoder: return "slider.horizontal.3"
        case .presets: return "square.stack.3d.up"
        }
    }

    var tint: Color {
        switch self {
        case .compressor: return VANTATheme.cyan
        case .aiStudio: return VANTATheme.violet
        case .advancedEncoder: return VANTATheme.blue
        case .presets: return VANTATheme.amber
        }
    }

    var explanation: String {
        switch self {
        case .compressor:
            return "Import a video to review it and compress it with the native NOVA engine."
        case .aiStudio:
            return "AI enhancement is planned. Model selection, device compatibility and verified on-device inference are not connected yet."
        case .advancedEncoder:
            return "Advanced controls will be generated from real encoder capabilities. No unsupported codec or quality options will be exposed."
        case .presets:
            return "Choose WhatsApp and YouTube upload profiles or return to Quality First."
        }
    }
}

private struct ToolInfoSheet: View {
    let tool: HomeTool

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Image(systemName: tool.symbol)
                .font(.system(size: 25, weight: .semibold))
                .foregroundStyle(tool.tint)
                .frame(width: 54, height: 54)
                .background(tool.tint.opacity(0.14), in: RoundedRectangle(cornerRadius: 16))

            Text(tool.title)
                .font(.system(size: 23, weight: .bold))
                .foregroundStyle(VANTATheme.textPrimary)

            Text(tool.explanation)
                .font(.system(size: 14))
                .foregroundStyle(VANTATheme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)

            Label("Not available in this beta build", systemImage: "clock")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(VANTATheme.amber)

            Spacer(minLength: 0)
        }
        .padding(24)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(VANTATheme.background.ignoresSafeArea())
    }
}

private struct RecentMediaRow: View {
    let media: ImportedMedia

    var body: some View {
        HStack(spacing: 12) {
            MediaThumbnailView(media: media, size: 48)

            VStack(alignment: .leading, spacing: 4) {
                Text(media.filename)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(VANTATheme.textPrimary)
                    .lineLimit(1)
                Text("\(media.formattedFileSize) · Imported locally")
                    .font(.system(size: 11))
                    .foregroundStyle(VANTATheme.textTertiary)
            }

            Spacer()

            Image(systemName: "chevron.right")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(VANTATheme.textTertiary)
        }
        .padding(12)
        .background(VANTATheme.surface, in: RoundedRectangle(cornerRadius: 16))
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(VANTATheme.border, lineWidth: 1))
        .contentShape(Rectangle())
    }
}

