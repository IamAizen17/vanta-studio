import PhotosUI
import SwiftUI

struct AIModelPlaygroundView: View {
    @ObservedObject private var processor = AIModelProcessingService.shared
    @State private var selectedModelID = ""
    @State private var firstPhoto: PhotosPickerItem?
    @State private var secondPhoto: PhotosPickerItem?
    @State private var firstImage: UIImage?
    @State private var secondImage: UIImage?
    @State private var resultImage: UIImage?
    @State private var isProcessing = false
    @State private var errorMessage: String?

    private var needsSecondFrame: Bool {
        selectedModelID == "glide_x2_half"
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 17) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("ON-DEVICE INFERENCE")
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .tracking(1.2).foregroundStyle(VANTATheme.cyan)
                    Text("AI Playground")
                        .font(.system(size: 27, weight: .bold, design: .rounded))
                        .foregroundStyle(VANTATheme.textPrimary)
                    Text("Run a bundled Core ML model locally on this device. Source media is not uploaded.")
                        .font(.system(size: 13)).foregroundStyle(VANTATheme.textSecondary)
                }

                if processor.availableModelIDs.isEmpty {
                    VANTACard {
                        Label("No converted models bundled", systemImage: "exclamationmark.triangle")
                            .font(.system(size: 13, weight: .semibold)).foregroundStyle(VANTATheme.amber)
                        Text("The build workflow must successfully convert a source model to a Core ML package before it appears here.")
                            .font(.system(size: 12)).foregroundStyle(VANTATheme.textSecondary)
                    }
                } else {
                    Picker("Model", selection: $selectedModelID) {
                        ForEach(processor.models.filter { processor.availableModelIDs.contains($0.id) }) { model in
                            Text(model.displayName).tag(model.id)
                        }
                    }
                    .pickerStyle(.menu)

                    VANTACard {
                        VStack(alignment: .leading, spacing: 12) {
                            Text(needsSecondFrame ? "FRAME A" : "SOURCE IMAGE")
                                .font(.system(size: 10, weight: .bold, design: .monospaced))
                                .foregroundStyle(VANTATheme.textTertiary)
                            PhotosPicker(selection: $firstPhoto, matching: .images) {
                                photoPickerLabel(firstImage, title: "Choose first frame")
                            }
                            if needsSecondFrame {
                                Text("FRAME B")
                                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                                    .foregroundStyle(VANTATheme.textTertiary)
                                PhotosPicker(selection: $secondPhoto, matching: .images) {
                                    photoPickerLabel(secondImage, title: "Choose second frame")
                                }
                            }
                        }
                    }

                    if let resultImage {
                        VANTACard {
                            VStack(alignment: .leading, spacing: 9) {
                                Text("MODEL OUTPUT").font(.system(size: 10, weight: .bold, design: .monospaced))
                                    .foregroundStyle(VANTATheme.cyan)
                                Image(uiImage: resultImage)
                                    .resizable().scaledToFit()
                                    .clipShape(RoundedRectangle(cornerRadius: 12))
                            }
                        }
                    }

                    Button {
                        runModel()
                    } label: {
                        HStack {
                            Spacer()
                            if isProcessing { ProgressView() } else { Text("Run On-Device Model") }
                            Spacer()
                        }
                        .font(.system(size: 13, weight: .bold))
                        .frame(minHeight: 48)
                        .foregroundStyle(VANTATheme.background)
                        .background(VANTATheme.cyan, in: RoundedRectangle(cornerRadius: 13))
                    }
                    .buttonStyle(.plain)
                    .disabled(isProcessing || firstImage == nil || (needsSecondFrame && secondImage == nil))

                    if let errorMessage {
                        Text(errorMessage).font(.system(size: 12)).foregroundStyle(VANTATheme.amber)
                    }
                }
            }
            .padding(VANTATheme.pageInset)
            .frame(maxWidth: 720, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
        .background(VANTATheme.background.ignoresSafeArea())
        .navigationTitle("AI Playground")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            processor.reloadManifest()
            if selectedModelID.isEmpty {
                selectedModelID = processor.availableModelIDs.first ?? ""
            }
        }
        .onChange(of: selectedModelID) { _ in
            resultImage = nil
            secondPhoto = nil
            secondImage = nil
        }
        .onChange(of: firstPhoto) { item in
            Task { firstImage = await loadImage(item) }
        }
        .onChange(of: secondPhoto) { item in
            Task { secondImage = await loadImage(item) }
        }
    }

    private func photoPickerLabel(_ image: UIImage?, title: String) -> some View {
        HStack(spacing: 12) {
            if let image {
                Image(uiImage: image).resizable().scaledToFill()
                    .frame(width: 58, height: 58).clipShape(RoundedRectangle(cornerRadius: 10))
            } else {
                Image(systemName: "photo.badge.plus")
                    .font(.system(size: 22)).foregroundStyle(VANTATheme.cyan)
                    .frame(width: 58, height: 58)
                    .background(VANTATheme.cyan.opacity(0.1), in: RoundedRectangle(cornerRadius: 10))
            }
            Text(image == nil ? title : "Change image")
                .font(.system(size: 12, weight: .semibold)).foregroundStyle(VANTATheme.textPrimary)
            Spacer()
            Image(systemName: "chevron.right").font(.system(size: 11, weight: .semibold))
                .foregroundStyle(VANTATheme.textTertiary)
        }
        .padding(10)
        .background(VANTATheme.surface, in: RoundedRectangle(cornerRadius: 13))
    }

    private func loadImage(_ item: PhotosPickerItem?) async -> UIImage? {
        guard let item, let data = try? await item.loadTransferable(type: Data.self) else { return nil }
        return UIImage(data: data)
    }

    private func runModel() {
        guard let first = firstImage?.cgImage else { return }
        Task {
            isProcessing = true
            errorMessage = nil
            defer { isProcessing = false }
            do {
                let output: CGImage
                if needsSecondFrame {
                    guard let second = secondImage?.cgImage else {
                        throw PlaygroundError.secondFrameRequired
                    }
                    output = try await processor.interpolate(first: first, second: second, modelID: selectedModelID)
                } else {
                    output = try await processor.upscale(first, modelID: selectedModelID)
                }
                resultImage = UIImage(cgImage: output)
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }
}

private enum PlaygroundError: LocalizedError {
    case secondFrameRequired
    var errorDescription: String? { "Choose the second frame before running interpolation." }
}
