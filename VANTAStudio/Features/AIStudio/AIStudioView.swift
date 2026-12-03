import SwiftUI

struct AIStudioView: View {
    @ObservedObject private var auth = AuthSessionStore.shared
    @StateObject private var modelLibrary = ModelLibraryStore.shared

    var body: some View {
        Group {
            if auth.isSignedIn {
                modelLibraryContent
            } else {
                signInRequiredContent
            }
        }
        .background(VANTATheme.background.ignoresSafeArea())
        .navigationTitle("AI Studio")
        .navigationBarTitleDisplayMode(.inline)
        .task(id: auth.isSignedIn) {
            await modelLibrary.refresh()
        }
    }

    private var signInRequiredContent: some View {
        VStack(alignment: .leading, spacing: 18) {
            Image(systemName: "lock.shield")
                .font(.system(size: 34, weight: .light))
                .foregroundStyle(VANTATheme.cyan)
            Text("Sign in required")
                .font(.system(size: 25, weight: .bold, design: .rounded))
                .foregroundStyle(VANTATheme.textPrimary)
            Text("A VANTA account is required to access AI features and download on-device models. Your local media library and NOVA compression remain available without signing in.")
                .font(.system(size: 13))
                .foregroundStyle(VANTATheme.textSecondary)
            NavigationLink {
                AccountView()
            } label: {
                HStack {
                    Spacer()
                    Text("Sign In or Create Account")
                        .font(.system(size: 14, weight: .bold))
                    Spacer()
                }
                .frame(minHeight: 50)
                .foregroundStyle(VANTATheme.background)
                .background(VANTATheme.cyan, in: RoundedRectangle(cornerRadius: 15))
            }
            .buttonStyle(.plain)
            Spacer()
        }
        .padding(VANTATheme.pageInset)
        .frame(maxWidth: 620, alignment: .leading)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    private var modelLibraryContent: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                NavigationLink {
                    AIModelPlaygroundView()
                } label: {
                    HStack(spacing: 10) {
                        Image(systemName: "play.rectangle.on.rectangle")
                            .font(.system(size: 18, weight: .semibold))
                            .foregroundStyle(VANTATheme.cyan)
                        VStack(alignment: .leading, spacing: 4) {
                            Text("AI Playground").font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(VANTATheme.textPrimary)
                            Text("Run bundled models on-device").font(.system(size: 11))
                                .foregroundStyle(VANTATheme.textSecondary)
                        }
                        Spacer()
                        Image(systemName: "chevron.right").font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(VANTATheme.textTertiary)
                    }
                    .padding(14)
                    .background(VANTATheme.surface, in: RoundedRectangle(cornerRadius: 15))
                }
                .buttonStyle(.plain)

                VStack(alignment: .leading, spacing: 6) {
                    Text("AI Model Library")
                        .font(.system(size: 27, weight: .bold, design: .rounded))
                        .foregroundStyle(VANTATheme.textPrimary)
                    Text("Download and verify the models used by VANTA's on-device enhancement tools.")
                        .font(.system(size: 13))
                        .foregroundStyle(VANTATheme.textSecondary)
                }

                HStack {
                    Label(auth.email ?? "Signed in", systemImage: "person.crop.circle")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(VANTATheme.textSecondary)
                    Spacer()
                    Button {
                        Task { await modelLibrary.refresh() }
                    } label: {
                        Label("Refresh", systemImage: "arrow.clockwise")
                            .font(.system(size: 11, weight: .semibold))
                    }
                    .disabled(modelLibrary.isLoading)
                }

                if modelLibrary.isLoading && modelLibrary.models.isEmpty {
                    ProgressView("Loading model catalogue")
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 30)
                } else {
                    ForEach(modelLibrary.models) { model in
                        modelCard(model)
                    }
                }

                if let status = modelLibrary.statusMessage {
                    Label(status, systemImage: "checkmark.circle.fill")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(VANTATheme.teal)
                }

                if let error = modelLibrary.errorMessage {
                    VStack(alignment: .leading, spacing: 8) {
                        Label("Model Library", systemImage: "exclamationmark.triangle")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(VANTATheme.amber)
                        Text(error)
                            .font(.system(size: 12))
                            .foregroundStyle(VANTATheme.textSecondary)
                        Button("Try Again") {
                            Task { await modelLibrary.refresh() }
                        }
                        .font(.system(size: 12, weight: .semibold))
                    }
                    .padding(14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(VANTATheme.surface, in: RoundedRectangle(cornerRadius: 15))
                }

                Text("Model files are downloaded directly from private Cloudflare R2 storage and verified before installation. Access is controlled by a signed 72-hour licence. Models marked pending conversion cannot run until their iOS inference package is validated.")
                    .font(.system(size: 11))
                    .foregroundStyle(VANTATheme.textTertiary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(VANTATheme.pageInset)
            .frame(maxWidth: 900, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
    }

    private func modelCard(_ model: AIModel) -> some View {
        let installed = modelLibrary.isInstalled(model)
        let isDownloading = modelLibrary.activeDownloadID == model.id

        return VANTACard {
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .top, spacing: 12) {
                    Image(systemName: model.feature == "upscaling" ? "arrow.up.left.and.arrow.down.right" : "square.stack.3d.forward.dottedline")
                        .font(.system(size: 19, weight: .semibold))
                        .foregroundStyle(VANTATheme.cyan)
                        .frame(width: 44, height: 44)
                        .background(VANTATheme.cyan.opacity(0.12), in: RoundedRectangle(cornerRadius: 13))
                    VStack(alignment: .leading, spacing: 4) {
                        Text(model.displayName)
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(VANTATheme.textPrimary)
                        Text(model.feature.replacingOccurrences(of: "_", with: " ").uppercased())
                            .font(.system(size: 9, weight: .bold, design: .monospaced))
                            .tracking(1)
                            .foregroundStyle(VANTATheme.cyan)
                        Text("\(model.precision.uppercased()) · \(model.format.uppercased()) · v\(model.version)\(model.scaleFactor.map { " · \($0)x" } ?? "")")
                            .font(.system(size: 10, weight: .medium))
                            .foregroundStyle(VANTATheme.textTertiary)
                    }
                    Spacer(minLength: 0)
                }

                HStack(spacing: 12) {
                    if let size = model.sizeBytes {
                        Label(ByteCountFormatter.string(fromByteCount: size, countStyle: .file), systemImage: "internaldrive")
                    } else {
                        Label("Size pending", systemImage: "internaldrive")
                    }
                    Label(model.accessTier.uppercased(), systemImage: model.accessTier == "pro" ? "crown" : model.accessTier == "special" ? "sparkles" : "person.crop.circle")
                }
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(VANTATheme.textSecondary)

                HStack {
                    if installed {
                        Label("Installed", systemImage: "checkmark.circle.fill")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(VANTATheme.teal)
                        Spacer()
                    } else if !model.downloadAvailable {
                        Label(model.runtimeEngine == "pending_conversion" ? "Conversion required" : "Not published yet", systemImage: "clock")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(VANTATheme.textTertiary)
                        Spacer()
                    } else if !modelLibrary.hasModelAccess(model) {
                        Label("Locked by licence", systemImage: "lock.fill")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(VANTATheme.amber)
                        Spacer()
                    } else {
                        Spacer()
                        Button {
                            Task { await modelLibrary.download(model) }
                        } label: {
                            HStack(spacing: 7) {
                                if isDownloading {
                                    ProgressView()
                                        .controlSize(.small)
                                } else {
                                    Image(systemName: "arrow.down.circle")
                                }
                                Text(isDownloading ? "Downloading" : "Download")
                            }
                            .font(.system(size: 12, weight: .semibold))
                            .padding(.horizontal, 15)
                            .frame(minHeight: 38)
                            .background(VANTATheme.cyan.opacity(0.14), in: Capsule())
                        }
                        .disabled(isDownloading || modelLibrary.activeDownloadID != nil)
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }
}
