import AVFoundation
import SwiftUI

private enum QueueSection: String, CaseIterable, Identifiable {
    case history = "History"
    case library = "Library"
    case recovery = "Recovery"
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
    @State private var recoverableJobs: [EncodingRecoveryRecord] = []
    @State private var retryingJobID: UUID?
    @State private var recoveryMessage: String?
    @State private var recoveryAlertTitle = "Recovery"
    @State private var recoveryAlertMessage: String?
    @State private var recoveryRecordToDelete: EncodingRecoveryRecord?
    @State private var isDeleteRecoveryConfirmationPresented = false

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
            } else if selectedSection == .library {
                MediaLibraryView()
            } else {
                recoveryContent
            }
        }
        .background(VANTATheme.background.ignoresSafeArea())
        .navigationTitle("Queue")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            await model.refresh()
            await refreshRecoveryJobs()
        }
        .alert(
            recoveryAlertTitle,
            isPresented: Binding(
                get: { recoveryAlertMessage != nil },
                set: { if !$0 { recoveryAlertMessage = nil } }
            )
        ) {
            Button("OK", role: .cancel) { recoveryAlertMessage = nil }
        } message: {
            Text(recoveryAlertMessage ?? "")
        }
        .confirmationDialog(
            "Remove recovery entry?",
            isPresented: $isDeleteRecoveryConfirmationPresented,
            titleVisibility: .visible
        ) {
            Button("Delete Recovery Entry", role: .destructive) {
                Task { await deleteRecoveryRecord() }
            }
            Button("Cancel", role: .cancel) {
                recoveryRecordToDelete = nil
            }
        } message: {
            Text("Only the recovery entry is removed. Original videos and any completed output files are kept.")
        }
        .onAppear {
            Task { await refreshRecoveryJobs() }
        }
    }

    private var recoveryContent: some View {
        VStack(spacing: 0) {
            HStack {
                Text("RECOVERY")
                    .font(.system(size: 10, weight: .bold))
                    .tracking(1)
                    .foregroundStyle(VANTATheme.textTertiary)
                Spacer()
                Text("\\(recoverableJobs.count) recoverable")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(VANTATheme.textSecondary)
            }
            .padding(.horizontal, VANTATheme.pageInset)
            .padding(.vertical, 10)

            if recoverableJobs.isEmpty {
                VANTACard {
                    VStack(spacing: 10) {
                        Image(systemName: "checkmark.shield")
                            .font(.system(size: 28, weight: .light))
                            .foregroundStyle(VANTATheme.teal)
                        Text("No jobs need recovery")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(VANTATheme.textPrimary)
                        Text("Interrupted and failed jobs will appear here so you can retry them.")
                            .font(.system(size: 12))
                            .foregroundStyle(VANTATheme.textSecondary)
                            .multilineTextAlignment(.center)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 18)
                }
                .padding(.horizontal, VANTATheme.pageInset)
                .frame(maxHeight: .infinity)
            } else {
                List {
                    ForEach(recoverableJobs) { record in
                        recoveryRow(record)
                            .listRowBackground(VANTATheme.surface)
                            .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                                Button(role: .destructive) {
                                    requestDelete(record)
                                } label: {
                                    Label("Delete", systemImage: "trash")
                                }
                                .disabled(retryingJobID == record.id)
                            }
                            .contextMenu {
                                Button(role: .destructive) {
                                    requestDelete(record)
                                } label: {
                                    Label("Delete Recovery Entry", systemImage: "trash")
                                }
                                .disabled(retryingJobID == record.id)
                            }
                    }
                }
                .listStyle(.insetGrouped)
                .scrollContentBackground(.hidden)
                .refreshable { await refreshRecoveryJobs() }
            }

            if let recoveryMessage {
                Text(recoveryMessage)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(VANTATheme.textSecondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, VANTATheme.pageInset)
                    .padding(.vertical, 8)
            }
        }
    }

    private func recoveryRow(_ record: EncodingRecoveryRecord) -> some View {
        let outputExists = FileManager.default.fileExists(atPath: record.request.outputURL.path)
        let status = outputExists
            ? "History pending"
            : (record.state == .interrupted ? "Interrupted" : "Retry required")
        return HStack(spacing: 10) {
            Image(systemName: outputExists ? "checkmark.circle.fill" : "exclamationmark.arrow.circlepath")
                .font(.system(size: 17, weight: .medium))
                .foregroundStyle(outputExists ? VANTATheme.teal : VANTATheme.amber)
                .frame(width: 36, height: 36)
                .background(
                    (outputExists ? VANTATheme.teal : VANTATheme.amber).opacity(0.12),
                    in: RoundedRectangle(cornerRadius: 10)
                )
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 3) {
                Text(record.request.inputURL.lastPathComponent)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(VANTATheme.textPrimary)
                    .lineLimit(1)
                Text("\\(status) · \\(record.updatedAt.formatted(date: .abbreviated, time: .shortened))")
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(VANTATheme.textTertiary)
                    .lineLimit(1)
                if let lastError = record.lastError, !lastError.isEmpty {
                    Text(lastError)
                        .font(.system(size: 10))
                        .foregroundStyle(VANTATheme.textSecondary)
                        .lineLimit(1)
                }
            }

            Spacer(minLength: 4)

            Button {
                retry(record)
            } label: {
                Image(systemName: outputExists ? "arrow.uturn.backward" : "arrow.clockwise")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(VANTATheme.background)
                    .frame(width: 34, height: 34)
                    .background(VANTATheme.cyan, in: RoundedRectangle(cornerRadius: 10))
            }
            .buttonStyle(.plain)
            .disabled(
                retryingJobID != nil ||
                (!FileManager.default.fileExists(atPath: record.request.inputURL.path) && !outputExists)
            )
            .accessibilityLabel(outputExists ? "Restore to History" : "Retry encoding")
        }
        .padding(.vertical, 3)
        .contentShape(Rectangle())
    }

    private func requestDelete(_ record: EncodingRecoveryRecord) {
        guard retryingJobID != record.id else { return }
        recoveryRecordToDelete = record
        isDeleteRecoveryConfirmationPresented = true
    }

    private func deleteRecoveryRecord() async {
        guard let record = recoveryRecordToDelete else { return }
        recoveryRecordToDelete = nil
        do {
            try await EncodingJobRecoveryStore.shared.remove(jobID: record.id)
            recoverableJobs.removeAll { $0.id == record.id }
            recoveryMessage = "Recovery entry removed. Video files were not deleted."
        } catch {
            recoveryMessage = "Could not remove recovery entry: \\(error.localizedDescription)"
        }
    }

    private func refreshRecoveryJobs() async {
        do {
            recoverableJobs = try await EncodingJobRecoveryStore.shared.recoverableJobs()
        } catch {
            recoverableJobs = []
            recoveryMessage = "Could not load recovery jobs: \(error.localizedDescription)"
        }
    }

    private func retry(_ record: EncodingRecoveryRecord) {
        guard retryingJobID == nil else { return }
        retryingJobID = record.id
        recoveryMessage = nil
        let worker = LocalEncodingWorker.shared
        let outputAlreadyExists = FileManager.default.fileExists(atPath: record.request.outputURL.path)
        if !outputAlreadyExists {
            BackgroundProcessingCoordinator.shared.begin(jobID: record.id) {
                await worker.cancel(
                    jobID: record.id,
                    engineIdentifier: record.request.engineIdentifier,
                    preserveForRecovery: true
                )
            }
        }

        Task {
            defer {
                if !outputAlreadyExists {
                    BackgroundProcessingCoordinator.shared.end(jobID: record.id)
                }
                retryingJobID = nil
            }
            do {
                let result: EncodingOutput
                if outputAlreadyExists {
                    let asset = AVURLAsset(url: record.request.outputURL)
                    let duration = CMTimeGetSeconds(try await asset.load(.duration))
                    let tracks = try await asset.loadTracks(withMediaType: .video)
                    guard duration.isFinite, duration > 0, !tracks.isEmpty else {
                        throw FFmpegEngineError.outputVerificationFailed
                    }
                    result = EncodingOutput(outputURL: record.request.outputURL, elapsedTime: 0)
                } else {
                    result = try await worker.run(record.request) { _ in }
                }

                let existingHistory = try await NOVAExportHistoryStore.shared.records()
                    .first(where: { $0.id == record.id.uuidString })
                var photosIdentifier = existingHistory?.photosAssetLocalIdentifier
                    ?? record.photosAssetLocalIdentifier
                var photosError: String?

                if photosIdentifier == nil {
                    do {
                        let identifier = try await PhotosExportService.saveVideo(at: result.outputURL)
                        photosIdentifier = identifier
                        try await EncodingJobRecoveryStore.shared.updatePhotosAsset(
                            jobID: record.id,
                            identifier: identifier
                        )
                    } catch {
                        photosError = error.localizedDescription
                        try? await EncodingJobRecoveryStore.shared.update(
                            jobID: record.id,
                            state: .completed,
                            error: photosError
                        )
                    }
                }

                let sourceAttributes = try? FileManager.default.attributesOfItem(atPath: record.request.inputURL.path)
                let outputAttributes = try FileManager.default.attributesOfItem(atPath: result.outputURL.path)
                let sourceBytes = (sourceAttributes?[.size] as? NSNumber)?.int64Value ?? 0
                let outputBytes = (outputAttributes[.size] as? NSNumber)?.int64Value ?? 0
                let historyRecord = NOVAExportRecord(
                    id: record.id.uuidString,
                    sourceFilename: record.request.inputURL.lastPathComponent,
                    outputFilename: result.outputURL.lastPathComponent,
                    outputFilePath: result.outputURL.path,
                    sourceBytes: sourceBytes,
                    outputBytes: outputBytes,
                    createdAt: Date(),
                    profile: "Recovered video",
                    resolution: record.request.configuration.outputDimensions.map { "\($0.width) × \($0.height)" } ?? "Original",
                    photosAssetLocalIdentifier: photosIdentifier,
                    photosSaveError: photosError
                )
                try await NOVAExportHistoryStore.shared.add(historyRecord)

                await model.refresh()
                await refreshRecoveryJobs()
                if photosIdentifier != nil {
                    try await EncodingJobRecoveryStore.shared.remove(jobID: record.id)
                    await refreshRecoveryJobs()
                    recoveryMessage = "Recovered video saved to Photos and added to History."
                    recoveryAlertTitle = "Recovery successful"
                    recoveryAlertMessage = "Your recovered video was saved to Photos and added to History."
                } else {
                    recoveryMessage = "Video recovered, but saving to Photos failed. Retry to try saving it again."
                    recoveryAlertTitle = "Recovered, Photos save failed"
                    recoveryAlertMessage = "The video was recovered and added to History, but VANTA could not save it to Photos. Check Photos permission and retry from Recovery.\n\n\(photosError ?? "Photos save failed.")"
                }
            } catch {
                await refreshRecoveryJobs()
                let detail = error.localizedDescription
                if let workerError = error as? LocalEncodingWorkerError,
                   case .workerBusy = workerError {
                    recoveryMessage = "Another encoding job is active. Wait for it to finish before retrying."
                } else if recoverableJobs.first(where: { $0.id == record.id })?.state == .interrupted {
                    recoveryMessage = "iOS ended background execution. This job is still available to retry."
                } else {
                    recoveryMessage = "Recovery failed: \(detail)"
                }
                recoveryAlertTitle = "Recovery failed"
                recoveryAlertMessage = detail
            }
        }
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
                            Text("Videos compressed with Vanta Studio will appear here with their original and exported sizes.")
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
