import Combine
import SwiftUI

enum CompressionEngineChoice: String, CaseIterable, Identifiable {
    case ffmpeg
    case nova

    var id: String { rawValue }
    var title: String { self == .ffmpeg ? "FFmpeg" : "NOVA" }
}

@MainActor
final class NOVACompressionViewModel: ObservableObject {
    @Published var profile: NOVACompressionProfile
    @Published var resolution: NOVAOutputResolution
    @Published var videoCodec: EngineVideoCodec
    @Published private(set) var selectedPresetID: String
    @Published var selectedEngine: CompressionEngineChoice = .nova
    @Published var encoderMode: EncoderExecutionMode = .automatic
    @Published private(set) var ffmpegCapabilities: EngineCapabilities?
    @Published private(set) var ffmpegStatus = "Checking native runtime"
    @Published var isAdvancedExpanded = false
    @Published var useCustomVideoBitrate = false
    @Published var customVideoBitrateMbps = 8.0
    @Published var includeAudio = true
    @Published var useCustomAudioBitrate = false
    @Published var audioBitrateKbps = 192.0
    let availableVideoCodecs: [EngineVideoCodec]
    @Published private(set) var progress = 0.0
    @Published private(set) var status = "Ready to compress"
    @Published private(set) var isRunning = false
    @Published private(set) var outputURL: URL?
    @Published private(set) var outputSize: Int64?
    @Published private(set) var errorMessage: String?
    @Published private(set) var photosSaveStatus = "Waiting to save to Photos"
    @Published private(set) var didSaveToPhotos = false
    @Published private(set) var isSavingToPhotos = false

    let media: ImportedMedia
    let inspection: MediaInspection
    private let worker = LocalEncodingWorker()
    private let ffmpegEngine = FFmpegEngine()
    private let historyStore = NOVAExportHistoryStore.shared
    private var backgroundExpirationRequested = false
    private var activeJobID: UUID?
    private var completedJobID: UUID?

    init(media: ImportedMedia, inspection: MediaInspection) {
        self.media = media
        self.inspection = inspection
        let preset = EncodingPresetCatalog.preset(for: EncodingPresetCatalog.selectedPresetID)
        let reportedCodecs = NOVAEncoderInventory.capabilities().supportedVideoCodecs
        let orderedCodecs = EngineVideoCodec.allCases.filter { reportedCodecs.contains($0) }
        self.availableVideoCodecs = orderedCodecs
        _selectedPresetID = Published(initialValue: preset.id)
        _profile = Published(initialValue: preset.profile)
        _resolution = Published(initialValue: preset.resolution)
        _videoCodec = Published(initialValue: orderedCodecs.contains(.h264) ? .h264 : (orderedCodecs.first ?? .h264))
        _includeAudio = Published(initialValue: inspection.audioTracks.count == 1)
        Task { await refreshFFmpegCapabilities() }
    }

    var selectedPreset: EncodingPreset {
        EncodingPresetCatalog.preset(for: selectedPresetID)
    }

    var availableVideoCodecsForSelectedPreset: [EngineVideoCodec] {
        let engineCodecs = selectedEngine == .ffmpeg
            ? Array(ffmpegCapabilities?.supportedVideoCodecs ?? [])
            : availableVideoCodecs
        return selectedPreset.platform.compatibleVideoCodecs.filter { engineCodecs.contains($0) }
    }

    var canSelectFFmpeg: Bool {
        guard let ffmpegCapabilities, !ffmpegCapabilities.supportedVideoCodecs.isEmpty else {
            return false
        }
        return !includeAudio || (
            inspection.audioTracks.count == 1 &&
            ffmpegCapabilities.supportedAudioModes.contains(.aac)
        )
    }

    var canIncludeAudio: Bool {
        inspection.audioTracks.count == 1 &&
        (selectedEngine != .ffmpeg || ffmpegCapabilities?.supportedAudioModes.contains(.aac) == true)
    }

    var canStart: Bool {
        !isRunning &&
        (selectedEngine != .ffmpeg || canSelectFFmpeg) &&
        availableVideoCodecsForSelectedPreset.contains(videoCodec) &&
        presetConstraintWarning == nil &&
        plan != nil
    }

    var availableExecutionModes: [EncoderExecutionMode] {
        let supported = selectedEngine == .ffmpeg
            ? ffmpegCapabilities?.supportedExecutionModes ?? []
            : Set([EncoderExecutionMode.automatic])
        return EncoderExecutionMode.allCases.filter { supported.contains($0) }
    }

    func refreshFFmpegCapabilities() async {
        do {
            let capabilities = try await ffmpegEngine.capabilities()
            ffmpegCapabilities = capabilities
            ffmpegStatus = capabilities.supportedVideoCodecs.isEmpty
                ? "No supported video encoder"
                : "Ready · \(capabilities.supportedVideoCodecs.map(\.displayName).sorted().joined(separator: ", "))"
        } catch {
            ffmpegCapabilities = nil
            ffmpegStatus = "Native runtime not linked"
        }
    }

    func selectEngine(_ engine: CompressionEngineChoice) {
        guard !isRunning else { return }
        if engine == .ffmpeg && !canSelectFFmpeg { return }
        selectedEngine = engine
        if !availableVideoCodecsForSelectedPreset.contains(videoCodec),
           let first = availableVideoCodecsForSelectedPreset.first {
            videoCodec = first
        }
        if !availableExecutionModes.contains(encoderMode) {
            encoderMode = .automatic
        }
    }

    var presetConstraintWarning: String? {
        guard availableVideoCodecsForSelectedPreset.contains(videoCodec) else {
            if selectedPreset.platform == .general {
                return "No compatible video encoder is available on this device."
            }
            return "This preset requires H.264, but this device does not report a compatible H.264 encoder. Choose a General preset or use a device with H.264 support."
        }
        if let maximumDuration = selectedPreset.maximumDuration,
           inspection.duration > maximumDuration {
            return "\(selectedPreset.title) supports clips up to \(Int(maximumDuration)) seconds. VANTA does not split videos automatically yet. Choose a longer-duration profile or trim the source first."
        }
        if let maximumBytes = selectedPreset.maximumEstimatedOutputBytes,
           let plan,
           plan.estimatedOutputBytes > maximumBytes {
            let limit = ByteCountFormatter.string(fromByteCount: maximumBytes, countStyle: .file)
            return "The estimated output exceeds this preset's \(limit) target. Choose a smaller compression profile or lower the output resolution."
        }
        return nil
    }

    func selectPreset(_ preset: EncodingPreset) {
        guard !isRunning else { return }
        selectedPresetID = preset.id
        profile = preset.profile
        resolution = preset.resolution
        if preset.platform != .general, availableVideoCodecsForSelectedPreset.contains(.h264) {
            videoCodec = .h264
        }
        EncodingPresetCatalog.select(preset)
    }

    var plan: NOVACompressionPlan? {
        guard let basePlan = NOVACompressionPlanner.makePlan(
            sourceFileSize: media.fileSize,
            duration: inspection.duration,
            sourceDimensions: VideoDimensions(width: inspection.width, height: inspection.height),
            frameRate: inspection.frameRate,
            audioTrackCount: inspection.audioTracks.count,
            profile: profile,
            resolution: resolution,
            sourceVideoBitrate: inspection.estimatedVideoBitrate,
            sourceAudioBitrate: inspection.audioTracks.first?.estimatedBitrate,
            audioChannelCount: inspection.audioTracks.first?.channelCount,
            maximumVideoBitrate: selectedPreset.targetVideoBitrate(frameRate: inspection.frameRate),
            maximumAudioBitrate: selectedPreset.maximumAudioBitrate
        ) else {
            return nil
        }

        let videoBitrate = useCustomVideoBitrate
            ? Int((customVideoBitrateMbps * 1_000_000).rounded())
            : basePlan.videoBitrate
        guard videoBitrate >= 64_000, videoBitrate <= 80_000_000 else { return nil }

        let audioBitrate: Int?
        if includeAudio && !inspection.audioTracks.isEmpty {
            if useCustomAudioBitrate {
                let selectedAudioBitrate = Int((audioBitrateKbps * 1_000).rounded())
                guard (64_000...320_000).contains(selectedAudioBitrate) else { return nil }
                audioBitrate = selectedAudioBitrate
            } else {
                audioBitrate = basePlan.audioBitrate
            }
        } else {
            audioBitrate = nil
        }

        let estimatedBytes = (Double(videoBitrate + (audioBitrate ?? 0)) * inspection.duration / 8 * 1.04)
        guard estimatedBytes.isFinite, estimatedBytes > 0, estimatedBytes < Double(Int64.max) else {
            return nil
        }

        return NOVACompressionPlan(
            dimensions: basePlan.dimensions,
            videoBitrate: videoBitrate,
            audioBitrate: audioBitrate,
            estimatedOutputBytes: Int64(estimatedBytes.rounded())
        )
    }

    var estimatedSavings: Int64? {
        guard let plan else { return nil }
        return max(0, media.fileSize - plan.estimatedOutputBytes)
    }

    func start() {
        guard canStart, let plan else { return }
        isRunning = true
        backgroundExpirationRequested = false
        errorMessage = nil
        outputURL = nil
        outputSize = nil
        completedJobID = nil
        photosSaveStatus = "Waiting to save to Photos"
        didSaveToPhotos = false
        progress = 0
        status = "Preparing \(selectedEngine.title)"

        let jobID = UUID()
        activeJobID = jobID
        BackgroundProcessingCoordinator.shared.begin(jobID: jobID) { [weak self] in
            self?.cancelForBackgroundExpiration()
        }

        Task {
            do {
                let directory = FileManager.default.urls(
                    for: .documentDirectory,
                    in: .userDomainMask
                )[0].appendingPathComponent("NOVA Exports", isDirectory: true)
                try FileManager.default.createDirectory(
                    at: directory,
                    withIntermediateDirectories: true
                )

                let baseName = URL(fileURLWithPath: media.filename)
                    .deletingPathExtension()
                    .lastPathComponent
                let preferredName = "\(baseName)_vantaoptimized"
                var output = directory.appendingPathComponent(preferredName).appendingPathExtension("mp4")
                var suffix = 2
                while FileManager.default.fileExists(atPath: output.path) {
                    output = directory
                        .appendingPathComponent("\(preferredName)_\(suffix)")
                        .appendingPathExtension("mp4")
                    suffix += 1
                }

                let configuration = EncodingConfiguration(
                    container: .mp4,
                    videoCodec: videoCodec,
                    audioMode: plan.audioBitrate == nil ? .none : .aac,
                    encoderMode: encoderMode,
                    averageVideoBitrate: plan.videoBitrate,
                    averageAudioBitrate: plan.audioBitrate,
                    outputDimensions: plan.dimensions,
                    outputFrameRate: nil
                )
                let request = EncodingRequest(
                    jobID: jobID,
                    inputURL: media.url,
                    outputURL: output,
                    configuration: configuration,
                    engineIdentifier: selectedEngine.rawValue
                )

                let result = try await worker.run(request) { [weak self] event in
                    Task { @MainActor in
                        self?.consume(event)
                    }
                }
                let attributes = try FileManager.default.attributesOfItem(atPath: result.outputURL.path)
                let size = (attributes[.size] as? NSNumber)?.int64Value ?? 0
                BackgroundProcessingCoordinator.shared.end(jobID: jobID)
                outputURL = result.outputURL
                outputSize = size
                progress = 1
                status = "Compression complete"
                isRunning = false
                activeJobID = nil
                completedJobID = jobID

                let record = NOVAExportRecord(
                    id: jobID.uuidString,
                    sourceFilename: media.filename,
                    outputFilename: result.outputURL.lastPathComponent,
                    outputFilePath: result.outputURL.path,
                    sourceBytes: media.fileSize,
                    outputBytes: size,
                    createdAt: Date(),
                    profile: "\(selectedEngine.title) · \(selectedPreset.title) · \(profile.title)",
                    resolution: resolution.title,
                    photosAssetLocalIdentifier: nil,
                    photosSaveError: nil
                )
                do {
                    try await historyStore.add(record)
                    try? await EncodingJobRecoveryStore.shared.remove(jobID: jobID)
                } catch {
                    photosSaveStatus = "Export complete, but history could not be saved: \(error.localizedDescription)"
                }
                await saveCompletedExportToPhotos(result.outputURL)
            } catch is CancellationError {
                BackgroundProcessingCoordinator.shared.end(jobID: jobID)
                status = backgroundExpirationRequested
                    ? "Paused by iOS. Retry this job from Queue."
                    : "Compression cancelled"
                isRunning = false
                activeJobID = nil
            } catch {
                BackgroundProcessingCoordinator.shared.end(jobID: jobID)
                errorMessage = error.localizedDescription
                status = "Compression failed"
                isRunning = false
                activeJobID = nil
            }
        }
    }

    func saveCompletedExportToPhotos(_ url: URL) async {
        guard !isSavingToPhotos, let completedJobID else { return }
        isSavingToPhotos = true
        photosSaveStatus = "Saving to Photos…"
        defer { isSavingToPhotos = false }

        do {
            let identifier = try await PhotosExportService.saveVideo(at: url)
            didSaveToPhotos = true
            photosSaveStatus = "Saved to Photos"
            do {
                try await historyStore.updatePhotosStatus(
                    id: completedJobID.uuidString,
                    assetIdentifier: identifier,
                    errorMessage: nil
                )
            } catch {
                photosSaveStatus = "Saved to Photos. History status could not be updated."
            }
        } catch {
            try? await historyStore.updatePhotosStatus(
                id: completedJobID.uuidString,
                assetIdentifier: nil,
                errorMessage: error.localizedDescription
            )
            photosSaveStatus = "Not saved to Photos: \(error.localizedDescription)"
        }
    }

    func cancel() {
        guard let activeJobID else { return }
        Task {
            await worker.cancel(jobID: activeJobID, engineIdentifier: selectedEngine.rawValue)
        }
    }

    private func cancelForBackgroundExpiration() {
        guard let activeJobID else { return }
        backgroundExpirationRequested = true
        status = "Paused by iOS. This job can be restarted from Queue."
        Task {
            await worker.cancel(
                jobID: activeJobID,
                engineIdentifier: selectedEngine.rawValue,
                preserveForRecovery: true
            )
        }
    }

    private func consume(_ event: EncodingEvent) {
        switch event {
        case .stateChanged(let state):
            switch state {
            case .preparing: status = "Preparing media"
            case .scanning: status = "Scanning video"
            case .encoding: status = "Encoding with \(selectedEngine.title)"
            case .finalizing: status = "Finalizing MP4"
            case .verifying: status = "Verifying output"
            case .completed: status = "Compression complete"
            case .cancelled: status = backgroundExpirationRequested ? "Paused by iOS. Retry from Queue" : "Compression cancelled"
            case .failed: status = "Compression failed"
            case .queued: status = "Queued"
            }
        case .progress(let value):
            if let fraction = value.fractionCompleted {
                progress = fraction
            }
        }
    }
}

struct NOVACompressionView: View {
    @Environment(\.dismiss) private var dismiss
    @StateObject private var model: NOVACompressionViewModel
    @State private var isExportPresented = false

    init(media: ImportedMedia, inspection: MediaInspection) {
        _model = StateObject(
            wrappedValue: NOVACompressionViewModel(media: media, inspection: inspection)
        )
    }

    var body: some View {
        GeometryReader { geometry in
            let isLandscapeWorkspace = geometry.size.width >= 760
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    if isLandscapeWorkspace {
                        HStack(alignment: .top, spacing: 16) {
                            header
                                .frame(maxWidth: .infinity, alignment: .leading)
                            sourceCard
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        HStack(alignment: .top, spacing: 16) {
                            VStack(spacing: 16) {
                                engineCard
                                presetCard
                                qualityCard
                            }
                            .frame(maxWidth: .infinity)
                            VStack(spacing: 16) {
                                codecCard
                                resolutionCard
                                advancedEncoderCard
                                estimateCard
                                actionArea
                            }
                            .frame(maxWidth: .infinity)
                        }
                    } else {
                        header
                        sourceCard
                        engineCard
                        presetCard
                        qualityCard
                        codecCard
                        resolutionCard
                        advancedEncoderCard
                        estimateCard
                        actionArea
                    }
                }
                .padding(VANTATheme.pageInset)
                .frame(maxWidth: isLandscapeWorkspace ? 1_120 : 720)
                .frame(maxWidth: .infinity)
            }
            .background(VANTATheme.background.ignoresSafeArea())
        }
        .navigationTitle("Video Encoder")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .navigationBarLeading) {
                Button("Back") { dismiss() }
                    .disabled(model.isRunning)
            }
        }
        .interactiveDismissDisabled(model.isRunning)
        .navigationDestination(isPresented: $isExportPresented) {
            if model.outputURL != nil {
                NOVAExportView(model: model)
            }
        }
        .onChange(of: model.outputURL) { outputURL in
            if outputURL != nil {
                isExportPresented = true
            }
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack(spacing: 8) {
                Image(systemName: model.selectedEngine == .ffmpeg ? "cpu" : "waveform.path")
                    .foregroundStyle(VANTATheme.cyan)
                Text("ENGINE \(model.selectedEngine == .ffmpeg ? "A" : "B") · \(model.selectedEngine.title.uppercased()) · ACTIVE")
                    .font(.system(size: 10, weight: .bold))
                    .tracking(1.2)
                    .foregroundStyle(VANTATheme.cyan)
            }
            Text("Choose a platform-ready encoding profile.")
                .font(.system(size: 23, weight: .bold, design: .rounded))
                .foregroundStyle(VANTATheme.textPrimary)
            Text("\(model.selectedEngine.title) re-encodes to MP4 using an encoder reported by its runtime. The original video is never overwritten.")
                .font(.system(size: 13))
                .foregroundStyle(VANTATheme.textSecondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var engineCard: some View {
        VANTACard {
            VStack(alignment: .leading, spacing: 10) {
                Button {
                    model.selectEngine(.ffmpeg)
                } label: {
                    HStack(spacing: 8) {
                        Label("ENGINE A · FFMPEG", systemImage: "cpu")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(model.selectedEngine == .ffmpeg ? VANTATheme.cyan : VANTATheme.textPrimary)
                        Spacer()
                        Text(model.canSelectFFmpeg ? "READY" : "NOT LINKED")
                            .font(.system(size: 9, weight: .bold))
                            .foregroundStyle(model.canSelectFFmpeg ? VANTATheme.teal : VANTATheme.amber)
                        Image(systemName: model.selectedEngine == .ffmpeg ? "checkmark.circle.fill" : "circle")
                            .foregroundStyle(model.selectedEngine == .ffmpeg ? VANTATheme.cyan : VANTATheme.textTertiary)
                    }
                    .contentShape(Rectangle())
                    .frame(minHeight: 36)
                }
                .buttonStyle(.plain)
                .disabled(!model.canSelectFFmpeg || model.isRunning)
                Text(model.ffmpegStatus)
                    .font(.system(size: 10))
                    .foregroundStyle(VANTATheme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)

                Divider().overlay(VANTATheme.border)

                Button {
                    model.selectEngine(.nova)
                } label: {
                    HStack(spacing: 8) {
                        Label("ENGINE B · NOVA", systemImage: "waveform.path")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(model.selectedEngine == .nova ? VANTATheme.cyan : VANTATheme.textPrimary)
                        Spacer()
                        Text("AVAILABLE")
                            .font(.system(size: 9, weight: .bold))
                            .foregroundStyle(VANTATheme.teal)
                        Image(systemName: model.selectedEngine == .nova ? "checkmark.circle.fill" : "circle")
                            .foregroundStyle(model.selectedEngine == .nova ? VANTATheme.cyan : VANTATheme.textTertiary)
                    }
                    .contentShape(Rectangle())
                    .frame(minHeight: 36)
                }
                .buttonStyle(.plain)
                .disabled(model.isRunning)
                Text("AVFoundation and VideoToolbox provide the active local MP4 encoding path.")
                    .font(.system(size: 10))
                    .foregroundStyle(VANTATheme.textSecondary)
            }
        }
    }

    private var sourceCard: some View {
        VANTACard {
            VStack(alignment: .leading, spacing: 10) {
                Label("SOURCE VIDEO", systemImage: "film")
                    .font(.system(size: 10, weight: .bold))
                    .tracking(1)
                    .foregroundStyle(VANTATheme.textTertiary)
                Text(model.media.filename)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(VANTATheme.textPrimary)
                    .lineLimit(2)
                HStack {
                    metric("Original size", value: model.media.formattedFileSize)
                    Spacer()
                    metric("Resolution", value: model.inspection.resolution)
                }
            }
        }
    }

    private var presetCard: some View {
        VANTACard {
            VStack(alignment: .leading, spacing: 10) {
                sectionTitle("ENCODING PRESET")
                Menu {
                    ForEach(EncodingPresetCatalog.all) { preset in
                        Button {
                            model.selectPreset(preset)
                        } label: {
                            if model.selectedPresetID == preset.id {
                                Label(preset.title, systemImage: "checkmark")
                            } else {
                                Text(preset.title)
                            }
                        }
                    }
                } label: {
                    HStack(spacing: 10) {
                        Image(systemName: model.selectedPreset.platform.symbol)
                            .foregroundStyle(VANTATheme.cyan)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(model.selectedPreset.title)
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundStyle(VANTATheme.textPrimary)
                            Text(model.selectedPreset.subtitle)
                                .font(.system(size: 11))
                                .foregroundStyle(VANTATheme.textTertiary)
                        }
                        Spacer()
                        Image(systemName: "chevron.up.chevron.down")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(VANTATheme.cyan)
                    }
                    .contentShape(Rectangle())
                    .frame(minHeight: 44)
                }
                .disabled(model.isRunning)
                Text(model.selectedPreset.detail)
                    .font(.system(size: 11))
                    .foregroundStyle(VANTATheme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var qualityCard: some View {
        VANTACard {
            VStack(alignment: .leading, spacing: 12) {
                sectionTitle("COMPRESSION PROFILE")
                ForEach(NOVACompressionProfile.allCases) { profile in
                    Button {
                        model.profile = profile
                    } label: {
                        HStack(spacing: 12) {
                            Image(systemName: model.profile == profile ? "largecircle.fill.circle" : "circle")
                                .foregroundStyle(model.profile == profile ? VANTATheme.cyan : VANTATheme.textTertiary)
                            VStack(alignment: .leading, spacing: 3) {
                                Text(profile.title)
                                    .font(.system(size: 14, weight: .semibold))
                                    .foregroundStyle(VANTATheme.textPrimary)
                                Text(profile.subtitle)
                                    .font(.system(size: 11))
                                    .foregroundStyle(VANTATheme.textTertiary)
                            }
                            Spacer()
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .disabled(model.isRunning)
                }
            }
        }
    }

    private var codecCard: some View {
        VANTACard {
            VStack(alignment: .leading, spacing: 10) {
                sectionTitle("VIDEO CODEC")
                if model.availableVideoCodecsForSelectedPreset.isEmpty {
                    let message = model.selectedPreset.platform == .general
                        ? "No supported video encoder is available on this device."
                        : "This preset requires H.264, but a compatible H.264 encoder is not available on this device."
                    Label(message, systemImage: "exclamationmark.triangle")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(VANTATheme.amber)
                } else {
                    Picker("Video codec", selection: $model.videoCodec) {
                        ForEach(model.availableVideoCodecsForSelectedPreset, id: \.self) { codec in
                            Text(codec.displayName).tag(codec)
                        }
                    }
                    .pickerStyle(.menu)
                    .disabled(model.isRunning || model.availableVideoCodecsForSelectedPreset.count < 2)
                    Text(model.videoCodec == .hevc
                         ? "HEVC is a newer codec with different compression characteristics. Playback support varies across apps and devices."
                         : "H.264 offers broad playback compatibility across devices and platforms.")
                        .font(.system(size: 11))
                        .foregroundStyle(VANTATheme.textTertiary)
                }
            }
        }
    }

    private var resolutionCard: some View {
        VANTACard {
            VStack(alignment: .leading, spacing: 12) {
                sectionTitle("OUTPUT RESOLUTION")
                Picker("Resolution", selection: $model.resolution) {
                    ForEach(NOVAOutputResolution.allCases) { resolution in
                        Text(resolution.title).tag(resolution)
                    }
                }
                .pickerStyle(.menu)
                .disabled(model.isRunning)
                Text("Resolution is never increased above the source. The original frame rate is preserved. Higher output sizes require compatible source dimensions and encoder support.")
                    .font(.system(size: 11))
                    .foregroundStyle(VANTATheme.textTertiary)
            }
        }
    }

    private var advancedEncoderCard: some View {
        VANTACard {
            DisclosureGroup(isExpanded: $model.isAdvancedExpanded) {
                VStack(alignment: .leading, spacing: 14) {
                    if model.availableExecutionModes.count > 1 {
                        Picker("Encoder mode", selection: $model.encoderMode) {
                            ForEach(model.availableExecutionModes, id: \.self) { mode in
                                Text(mode.rawValue.capitalized).tag(mode)
                            }
                        }
                        .pickerStyle(.menu)
                        .disabled(model.isRunning)
                    } else {
                        LabeledContent("Encoder mode", value: model.encoderMode.rawValue.capitalized)
                    }

                    Toggle("Override video bitrate", isOn: $model.useCustomVideoBitrate)
                        .font(.system(size: 12, weight: .medium))
                        .disabled(model.isRunning)

                    if model.useCustomVideoBitrate {
                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                Text("Video bitrate")
                                    .font(.system(size: 11, weight: .medium))
                                    .foregroundStyle(VANTATheme.textSecondary)
                                Spacer()
                                Text(String(format: "%.2f Mbps", model.customVideoBitrateMbps))
                                    .font(.system(size: 11, weight: .semibold, design: .monospaced))
                                    .foregroundStyle(VANTATheme.cyan)
                            }
                            Slider(value: $model.customVideoBitrateMbps, in: 0.25...80, step: 0.25)
                                .tint(VANTATheme.cyan)
                                .disabled(model.isRunning)
                        }
                    }

                    Toggle("Include source audio", isOn: $model.includeAudio)
                        .font(.system(size: 12, weight: .medium))
                        .disabled(
                            model.isRunning ||
                            !model.canIncludeAudio
                        )

                    if model.inspection.audioTracks.count > 1 {
                        Text("This source has multiple audio tracks. The current engines support one track per export, so audio is disabled for this job.")
                            .font(.system(size: 10))
                            .foregroundStyle(VANTATheme.textTertiary)
                    }

                    if model.includeAudio && model.canIncludeAudio {
                        Toggle("Override AAC audio bitrate", isOn: $model.useCustomAudioBitrate)
                            .font(.system(size: 12, weight: .medium))
                            .disabled(model.isRunning)
                    }

                    if model.includeAudio && model.useCustomAudioBitrate && model.canIncludeAudio {
                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                Text("AAC audio bitrate")
                                    .font(.system(size: 11, weight: .medium))
                                    .foregroundStyle(VANTATheme.textSecondary)
                                Spacer()
                                Text("\(Int(model.audioBitrateKbps)) kbps")
                                    .font(.system(size: 11, weight: .semibold, design: .monospaced))
                                    .foregroundStyle(VANTATheme.cyan)
                            }
                            Slider(value: $model.audioBitrateKbps, in: 64...320, step: 16)
                                .tint(VANTATheme.cyan)
                                .disabled(model.isRunning)
                        }
                    }

                    Text("Advanced values override the selected profile's bitrate targets. The source frame rate is preserved. Unsupported settings are rejected instead of silently changed.")
                        .font(.system(size: 10))
                        .foregroundStyle(VANTATheme.textTertiary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.top, 12)
            } label: {
                HStack {
                    Label("ADVANCED ENCODER", systemImage: "slider.horizontal.3")
                        .font(.system(size: 10, weight: .bold))
                        .tracking(1)
                        .foregroundStyle(VANTATheme.textPrimary)
                    Spacer()
                    Text("BITRATE · AUDIO")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundStyle(VANTATheme.textTertiary)
                }
                .contentShape(Rectangle())
            }
            .tint(VANTATheme.cyan)
            .disabled(model.isRunning)
        }
    }

    private var estimateCard: some View {
        VANTACard {
            VStack(alignment: .leading, spacing: 12) {
                sectionTitle("ESTIMATED OUTPUT")
                HStack(alignment: .firstTextBaseline) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Estimated file size")
                            .font(.system(size: 11))
                            .foregroundStyle(VANTATheme.textTertiary)
                        Text(model.plan.map { ByteCountFormatter.string(fromByteCount: $0.estimatedOutputBytes, countStyle: .file) } ?? "Unavailable")
                            .font(.system(size: 25, weight: .bold, design: .rounded))
                            .foregroundStyle(VANTATheme.textPrimary)
                    }
                    Spacer()
                    if let savings = model.estimatedSavings {
                        VStack(alignment: .trailing, spacing: 3) {
                            Text("Potentially saved")
                                .font(.system(size: 11))
                                .foregroundStyle(VANTATheme.textTertiary)
                            Text(ByteCountFormatter.string(fromByteCount: savings, countStyle: .file))
                                .font(.system(size: 15, weight: .bold, design: .rounded))
                                .foregroundStyle(VANTATheme.teal)
                        }
                    }
                }
                if let plan = model.plan {
                    Text("\(model.videoCodec.displayName) · \(plan.videoBitrate / 1_000) kbps video\(plan.audioBitrate.map { " · \($0 / 1_000) kbps AAC" } ?? "")")
                        .font(.system(size: 11, weight: .medium, design: .rounded))
                        .foregroundStyle(VANTATheme.textSecondary)
                }
                Text("Estimated size only. Platform bitrate values are upload recommendations, not guarantees. Re-encoding is lossy and destination apps may process the video again.")
                    .font(.system(size: 10))
                    .foregroundStyle(VANTATheme.textTertiary)
                if let warning = model.presetConstraintWarning {
                    Label(warning, systemImage: "exclamationmark.triangle.fill")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(VANTATheme.amber)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    @ViewBuilder
    private var actionArea: some View {
        if model.isRunning {
            VANTACard {
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        ProgressView()
                            .tint(VANTATheme.cyan)
                        Text(model.status)
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(VANTATheme.textPrimary)
                        Spacer()
                        Text("\(Int(model.progress * 100))%")
                            .font(.system(size: 13, weight: .bold, design: .rounded))
                            .foregroundStyle(VANTATheme.cyan)
                    }
                    ProgressView(value: model.progress)
                        .tint(VANTATheme.cyan)
                    Button("Cancel compression", role: .destructive) {
                        model.cancel()
                    }
                    .font(.system(size: 13, weight: .semibold))
                }
            }
        } else if let outputURL = model.outputURL, let outputSize = model.outputSize {
            VANTACard {
                VStack(alignment: .leading, spacing: 10) {
                    Label("Export complete", systemImage: "checkmark.circle.fill")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(VANTATheme.teal)
                    Text(outputURL.lastPathComponent)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(VANTATheme.textPrimary)
                    Text("Actual output: \(ByteCountFormatter.string(fromByteCount: outputSize, countStyle: .file))")
                        .font(.system(size: 12))
                        .foregroundStyle(VANTATheme.textSecondary)
                    Text(outputSize < model.media.fileSize
                         ? "Reduced by \(ByteCountFormatter.string(fromByteCount: model.media.fileSize - outputSize, countStyle: .file))."
                         : "Output is \(ByteCountFormatter.string(fromByteCount: outputSize - model.media.fileSize, countStyle: .file)) larger than the source.")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(outputSize < model.media.fileSize ? VANTATheme.teal : VANTATheme.amber)
                    ShareLink(item: outputURL) {
                        Label("Share compressed video", systemImage: "square.and.arrow.up")
                            .font(.system(size: 14, weight: .semibold))
                            .frame(maxWidth: .infinity)
                            .frame(height: 48)
                            .background(VANTATheme.cyan, in: RoundedRectangle(cornerRadius: 14))
                            .foregroundStyle(VANTATheme.background)
                    }
                    HStack(spacing: 8) {
                        Image(systemName: model.didSaveToPhotos ? "checkmark.circle.fill" : "photo")
                            .foregroundStyle(model.didSaveToPhotos ? VANTATheme.teal : VANTATheme.textSecondary)
                        Text(model.photosSaveStatus)
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(VANTATheme.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    if !model.didSaveToPhotos && !model.isSavingToPhotos {
                        Button {
                            Task { await model.saveCompletedExportToPhotos(outputURL) }
                        } label: {
                            Label("Save to Photos", systemImage: "photo.badge.plus")
                                .font(.system(size: 13, weight: .semibold))
                        }
                        .tint(VANTATheme.cyan)
                    }
                }
            }
        } else {
            VStack(spacing: 9) {
                Button {
                    model.start()
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "arrow.down.right.and.arrow.up.left")
                        Text("Compress with \(model.selectedEngine.title)")
                    }
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(VANTATheme.background)
                    .frame(maxWidth: .infinity)
                    .frame(height: 54)
                    .background(VANTATheme.cyan, in: RoundedRectangle(cornerRadius: 15))
                }
                .disabled(!model.canStart)
                if let errorMessage = model.errorMessage {
                    Text(errorMessage)
                        .font(.system(size: 12))
                        .foregroundStyle(VANTATheme.coral)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
    }

    private func metric(_ title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title)
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(VANTATheme.textTertiary)
            Text(value)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(VANTATheme.textPrimary)
        }
    }

    private func sectionTitle(_ title: String) -> some View {
        Text(title)
            .font(.system(size: 10, weight: .bold))
            .tracking(1)
            .foregroundStyle(VANTATheme.textTertiary)
    }
}
