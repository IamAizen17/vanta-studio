import AVFoundation
import AudioToolbox
import CoreMedia
import CoreVideo
import Foundation
import VideoToolbox

enum NOVAEngineError: LocalizedError, Sendable {
    case engineBusy
    case unsupportedExecutionMode
    case unsupportedFrameRateConversion
    case invalidInputOrOutputURL
    case outputAlreadyExists
    case outputDirectoryUnavailable
    case noVideoTrack
    case unsupportedVideoConfiguration
    case readerCreationFailed
    case writerCreationFailed
    case unsupportedVideoEncoder
    case unsupportedAudioConfiguration
    case mediaReadFailed
    case mediaWriteFailed
    case outputVerificationFailed
    case invalidOutputDimensions

    var errorDescription: String? {
        switch self {
        case .engineBusy:
            return "NOVA is already processing another job. Wait for it to finish or cancel it."
        case .unsupportedExecutionMode:
            return "NOVA currently selects the system encoder automatically. Explicit software or hardware selection is not available yet."
        case .unsupportedFrameRateConversion:
            return "The requested frame rate is invalid or higher than the source. Choose the source frame rate or a lower rate."
        case .invalidInputOrOutputURL:
            return "The input or output location is invalid."
        case .outputAlreadyExists:
            return "A file already exists at the selected output location."
        case .outputDirectoryUnavailable:
            return "The selected output folder is unavailable."
        case .noVideoTrack:
            return "The selected file does not contain a readable video track."
        case .unsupportedVideoConfiguration:
            return "NOVA currently supports one video track per source file."
        case .readerCreationFailed:
            return "NOVA could not prepare the source video for reading."
        case .writerCreationFailed:
            return "NOVA could not prepare the MP4 output."
        case .unsupportedVideoEncoder:
            return "This device does not currently expose the selected video encoder."
        case .unsupportedAudioConfiguration:
            return "The selected audio configuration is not supported by NOVA."
        case .mediaReadFailed:
            return "NOVA encountered an error while reading the source media."
        case .mediaWriteFailed:
            return "NOVA encountered an error while writing the output."
        case .outputVerificationFailed:
            return "The exported file did not pass media verification."
        case .invalidOutputDimensions:
            return "NOVA requires even output dimensions of at least 32 pixels for 4:2:0 video encoding."
        }
    }
}

enum NOVAEncoderInventory {
    static func capabilities() -> EngineCapabilities {
        var encoderList: CFArray?
        let status = VTCopyVideoEncoderList(nil, &encoderList)
        var hardwareCodecs = Set<EngineVideoCodec>()
        var softwareCodecs = Set<EngineVideoCodec>()

        if status == noErr, let encoderList {
            let entries = encoderList as NSArray
            for case let entry as NSDictionary in entries {
                guard
                    let codecNumber = entry[kVTVideoEncoderList_CodecType] as? NSNumber,
                    let hardwareNumber = entry[kVTVideoEncoderList_IsHardwareAccelerated] as? NSNumber
                else {
                    continue
                }

                let codecNumberValue = codecNumber.uint32Value
                let videoCodec: EngineVideoCodec
                switch codecNumberValue {
                case kCMVideoCodecType_H264:
                    videoCodec = .h264
                case kCMVideoCodecType_HEVC:
                    videoCodec = .hevc
                default:
                    continue
                }

                if hardwareNumber.boolValue {
                    hardwareCodecs.insert(videoCodec)
                } else {
                    softwareCodecs.insert(videoCodec)
                }
            }
        }

        let supported = hardwareCodecs.union(softwareCodecs)
        return EngineCapabilities(
            engineIdentifier: "nova",
            engineVersion: "0.2.0",
            supportedContainers: supported.isEmpty ? [] : [.mp4],
            supportedVideoCodecs: supported,
            softwareVideoCodecs: softwareCodecs,
            hardwareVideoCodecs: hardwareCodecs,
            supportedExecutionModes: supported.isEmpty ? [] : [.automatic],
            supportedAudioModes: supported.isEmpty ? [] : [.none, .aac],
            maximumWidth: nil,
            maximumHeight: nil,
            maximumVideoBitrate: nil,
            maximumAudioBitrate: nil,
            maximumFrameRate: nil,
            maximumConcurrentJobs: 1
        )
    }
}

actor NOVAEngine: EncodingEngine {
    private var activeOperations: [UUID: NOVAEncodingOperation] = [:]
    private var scheduledJobs = Set<UUID>()
    private var preparingJobs = Set<UUID>()
    private var cancelledJobs = Set<UUID>()
    private var isEncoding = false

    func capabilities() async throws -> EngineCapabilities {
        NOVAEncoderInventory.capabilities()
    }

    func prepare(jobID: UUID) {
        scheduledJobs.insert(jobID)
    }

    func discardPreparation(jobID: UUID) {
        scheduledJobs.remove(jobID)
        cancelledJobs.remove(jobID)
    }

    func encode(
        _ request: EncodingRequest,
        onEvent: @escaping @Sendable (EncodingEvent) -> Void
    ) async throws -> EncodingOutput {
        guard request.configuration.encoderMode == .automatic else {
            scheduledJobs.remove(request.jobID)
            cancelledJobs.remove(request.jobID)
            throw NOVAEngineError.unsupportedExecutionMode
        }
        guard request.inputURL.isFileURL,
              request.outputURL.isFileURL,
              request.inputURL.resolvingSymlinksInPath().standardizedFileURL != request.outputURL.resolvingSymlinksInPath().standardizedFileURL,
              request.outputURL.pathExtension.lowercased() == "mp4" else {
            scheduledJobs.remove(request.jobID)
            cancelledJobs.remove(request.jobID)
            throw NOVAEngineError.invalidInputOrOutputURL
        }
        guard !isEncoding else {
            scheduledJobs.remove(request.jobID)
            cancelledJobs.remove(request.jobID)
            throw NOVAEngineError.engineBusy
        }

        isEncoding = true
        scheduledJobs.remove(request.jobID)
        preparingJobs.insert(request.jobID)
        let inputAccess = request.inputURL.startAccessingSecurityScopedResource()
        let outputAccess = request.outputURL.startAccessingSecurityScopedResource()
        defer {
            activeOperations.removeValue(forKey: request.jobID)
            preparingJobs.remove(request.jobID)
            cancelledJobs.remove(request.jobID)
            isEncoding = false
            if inputAccess {
                request.inputURL.stopAccessingSecurityScopedResource()
            }
            if outputAccess {
                request.outputURL.stopAccessingSecurityScopedResource()
            }
        }

        try Task.checkCancellation()
        guard !cancelledJobs.contains(request.jobID) else {
            throw CancellationError()
        }
        let currentCapabilities = NOVAEncoderInventory.capabilities()
        let attributes = try FileManager.default.attributesOfItem(atPath: request.inputURL.path)
        let fileSize = (attributes[.size] as? NSNumber)?.int64Value ?? 0
        guard fileSize > 0 else {
            throw NOVAEngineError.invalidInputOrOutputURL
        }

        let inspection = try await MediaInspector.shared.inspect(
            ImportedMedia(
                id: request.jobID.uuidString,
                url: request.inputURL,
                filename: request.inputURL.lastPathComponent,
                fileSize: fileSize,
                importedAt: Date()
            )
        )
        try Task.checkCancellation()
        guard !cancelledJobs.contains(request.jobID) else {
            throw CancellationError()
        }
        let issues = EncodingConfigurationValidator.validate(
            request.configuration,
            capabilities: currentCapabilities,
            source: inspection
        )
        guard issues.isEmpty else {
            throw EncodingConfigurationError(issues: issues)
        }
        guard currentCapabilities.supportedVideoCodecs.contains(request.configuration.videoCodec) else {
            throw NOVAEngineError.unsupportedVideoEncoder
        }
        guard request.configuration.audioMode == .none ||
              request.configuration.audioMode == .aac else {
            throw NOVAEngineError.unsupportedAudioConfiguration
        }

        let operation = try await NOVAEncodingOperation.prepare(
            request: request,
            sourceInspection: inspection,
            onEvent: onEvent
        )
        try Task.checkCancellation()
        guard !cancelledJobs.contains(request.jobID) else {
            throw CancellationError()
        }
        activeOperations[request.jobID] = operation
        return try await operation.run()
    }

    func cancel(jobID: UUID) async {
        if let operation = activeOperations[jobID] {
            operation.cancel()
        } else if preparingJobs.contains(jobID) || scheduledJobs.contains(jobID) {
            cancelledJobs.insert(jobID)
        }
    }
}

struct EncodingConfigurationError: LocalizedError, Sendable {
    let issues: [EncodingValidationIssue]

    var errorDescription: String? {
        "The selected encoding settings are not supported by the active engine: " +
        issues.map { String(describing: $0) }.joined(separator: ", ")
    }
}

private final class NOVAEncodingOperation: @unchecked Sendable {
    private let request: EncodingRequest
    private let sourceInspection: MediaInspection
    private let onEvent: @Sendable (EncodingEvent) -> Void
    private let reader: AVAssetReader
    private let writer: AVAssetWriter
    private let videoReaderOutput: AVAssetReaderTrackOutput
    private let videoWriterInput: AVAssetWriterInput
    private let audioReaderOutput: AVAssetReaderTrackOutput?
    private let audioWriterInput: AVAssetWriterInput?
    private let temporaryOutputURL: URL
    private let sourceDuration: TimeInterval
    private let startedAt: Date
    private let lock = NSLock()
    private let videoQueue = DispatchQueue(label: "com.vantastudio.nova.video", qos: .userInitiated)
    private let audioQueue = DispatchQueue(label: "com.vantastudio.nova.audio", qos: .userInitiated)
    private var continuation: CheckedContinuation<EncodingOutput, Error>?
    private var completedTracks = 0
    private var terminal = false
    private var cancelled = false
    private var lastWrittenVideoTimestamp: CMTime?
    private var state: EncodingJobState = .preparing

    private init(
        request: EncodingRequest,
        sourceInspection: MediaInspection,
        reader: AVAssetReader,
        writer: AVAssetWriter,
        videoReaderOutput: AVAssetReaderTrackOutput,
        videoWriterInput: AVAssetWriterInput,
        audioReaderOutput: AVAssetReaderTrackOutput?,
        audioWriterInput: AVAssetWriterInput?,
        temporaryOutputURL: URL,
        sourceDuration: TimeInterval,
        onEvent: @escaping @Sendable (EncodingEvent) -> Void
    ) {
        self.request = request
        self.sourceInspection = sourceInspection
        self.reader = reader
        self.writer = writer
        self.videoReaderOutput = videoReaderOutput
        self.videoWriterInput = videoWriterInput
        self.audioReaderOutput = audioReaderOutput
        self.audioWriterInput = audioWriterInput
        self.temporaryOutputURL = temporaryOutputURL
        self.sourceDuration = sourceDuration
        self.startedAt = Date()
        self.onEvent = onEvent
    }

    static func prepare(
        request: EncodingRequest,
        sourceInspection: MediaInspection,
        onEvent: @escaping @Sendable (EncodingEvent) -> Void
    ) async throws -> NOVAEncodingOperation {
        let asset = AVURLAsset(url: request.inputURL)
        let durationTime = try await asset.load(.duration)
        let duration = CMTimeGetSeconds(durationTime)
        guard duration.isFinite, duration > 0 else {
            throw NOVAEngineError.invalidInputOrOutputURL
        }

        let videoTracks = try await asset.loadTracks(withMediaType: .video)
        guard let videoTrack = videoTracks.first else {
            throw NOVAEngineError.noVideoTrack
        }
        guard videoTracks.count == 1 else {
            throw NOVAEngineError.unsupportedVideoConfiguration
        }

        let preferredTransform = try await videoTrack.load(.preferredTransform)

        if let requestedRate = request.configuration.outputFrameRate {
            let sourceRate = sourceInspection.frameRate ?? 0
            guard requestedRate.isValid,
                  sourceRate.isFinite,
                  sourceRate > 0,
                  requestedRate.framesPerSecond <= sourceRate + 0.02 else {
                throw NOVAEngineError.unsupportedFrameRateConversion
            }
        }

        let outputDirectory = request.outputURL.deletingLastPathComponent()
        var isDirectory: ObjCBool = false
        guard FileManager.default.fileExists(
            atPath: outputDirectory.path,
            isDirectory: &isDirectory
        ), isDirectory.boolValue else {
            throw NOVAEngineError.outputDirectoryUnavailable
        }
        guard !FileManager.default.fileExists(atPath: request.outputURL.path) else {
            throw NOVAEngineError.outputAlreadyExists
        }

        let temporaryURL = outputDirectory
            .appendingPathComponent(".nova-\(request.jobID.uuidString)")
            .appendingPathExtension("partial.mp4")

        let reader: AVAssetReader
        do {
            reader = try AVAssetReader(asset: asset)
        } catch {
            throw NOVAEngineError.readerCreationFailed
        }

        let writer: AVAssetWriter
        do {
            writer = try AVAssetWriter(outputURL: temporaryURL, fileType: .mp4)
            writer.shouldOptimizeForNetworkUse = true
        } catch {
            throw NOVAEngineError.writerCreationFailed
        }

        let targetDisplay = request.configuration.outputDimensions ??
            VideoDimensions(width: sourceInspection.width, height: sourceInspection.height)
        let isQuarterTurn = abs(preferredTransform.b) > 0.5 || abs(preferredTransform.c) > 0.5
        let encodedWidth = isQuarterTurn ? targetDisplay.height : targetDisplay.width
        guard targetDisplay.isValidForYUV420 else {
            throw NOVAEngineError.invalidOutputDimensions
        }
        let encodedHeight = isQuarterTurn ? targetDisplay.width : targetDisplay.height

        let videoReaderOutput = AVAssetReaderTrackOutput(
            track: videoTrack,
            outputSettings: [
                kCVPixelBufferPixelFormatTypeKey as String:
                    kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange
            ]
        )
        videoReaderOutput.alwaysCopiesSampleData = false

        var compressionProperties: [String: Any] = [
            AVVideoAverageBitRateKey: request.configuration.averageVideoBitrate
        ]
        let outputCodec: AVVideoCodecType
        switch request.configuration.videoCodec {
        case .h264:
            outputCodec = .h264
            compressionProperties[AVVideoProfileLevelKey] = AVVideoProfileLevelH264HighAutoLevel
            compressionProperties[AVVideoAllowFrameReorderingKey] = true
            compressionProperties[AVVideoMaxKeyFrameIntervalDurationKey] = 2
            compressionProperties[AVVideoH264EntropyModeKey] = AVVideoH264EntropyModeCABAC
        case .hevc:
            outputCodec = .hevc
            compressionProperties[AVVideoAllowFrameReorderingKey] = true
            compressionProperties[AVVideoMaxKeyFrameIntervalDurationKey] = 2
        }
        let videoSettings: [String: Any] = [
            AVVideoCodecKey: outputCodec,
            AVVideoWidthKey: encodedWidth,
            AVVideoHeightKey: encodedHeight,
            AVVideoCompressionPropertiesKey: compressionProperties
        ]
        let videoWriterInput = AVAssetWriterInput(mediaType: .video, outputSettings: videoSettings)
        videoWriterInput.expectsMediaDataInRealTime = false
        videoWriterInput.transform = preferredTransform

        guard reader.canAdd(videoReaderOutput), writer.canAdd(videoWriterInput) else {
            throw NOVAEngineError.writerCreationFailed
        }
        reader.add(videoReaderOutput)
        writer.add(videoWriterInput)

        var audioReaderOutput: AVAssetReaderTrackOutput?
        var audioWriterInput: AVAssetWriterInput?

        if request.configuration.audioMode == .aac {
            let audioTracks = try await asset.loadTracks(withMediaType: .audio)
            guard audioTracks.count == 1,
                  let audioTrack = audioTracks.first,
                  let audioBitrate = request.configuration.averageAudioBitrate else {
                throw NOVAEngineError.unsupportedAudioConfiguration
            }

            let audioDescriptions = try await audioTrack.load(.formatDescriptions)
            let sourceAudioFormat = audioDescriptions.first?.audioStreamBasicDescription
            let sampleRate = sourceAudioFormat?.mSampleRate ?? 48_000
            let channelCount = sourceAudioFormat.map { Int($0.mChannelsPerFrame) } ?? 2
            guard sampleRate.isFinite, sampleRate > 0, channelCount > 0 else {
                throw NOVAEngineError.unsupportedAudioConfiguration
            }

            let audioOutput = AVAssetReaderTrackOutput(
                track: audioTrack,
                outputSettings: [
                    AVFormatIDKey: kAudioFormatLinearPCM,
                    AVSampleRateKey: sampleRate,
                    AVNumberOfChannelsKey: channelCount,
                    AVLinearPCMBitDepthKey: 16,
                    AVLinearPCMIsBigEndianKey: false,
                    AVLinearPCMIsFloatKey: false,
                    AVLinearPCMIsNonInterleaved: false
                ]
            )
            audioOutput.alwaysCopiesSampleData = false

            let audioInput = AVAssetWriterInput(
                mediaType: .audio,
                outputSettings: [
                    AVFormatIDKey: kAudioFormatMPEG4AAC,
                    AVSampleRateKey: sampleRate,
                    AVNumberOfChannelsKey: channelCount,
                    AVEncoderBitRateKey: audioBitrate
                ]
            )
            audioInput.expectsMediaDataInRealTime = false

            guard reader.canAdd(audioOutput), writer.canAdd(audioInput) else {
                throw NOVAEngineError.writerCreationFailed
            }
            reader.add(audioOutput)
            writer.add(audioInput)
            audioReaderOutput = audioOutput
            audioWriterInput = audioInput
        }

        guard writer.canApply(outputSettings: videoSettings, forMediaType: .video) else {
            throw NOVAEngineError.unsupportedVideoEncoder
        }

        return NOVAEncodingOperation(
            request: request,
            sourceInspection: sourceInspection,
            reader: reader,
            writer: writer,
            videoReaderOutput: videoReaderOutput,
            videoWriterInput: videoWriterInput,
            audioReaderOutput: audioReaderOutput,
            audioWriterInput: audioWriterInput,
            temporaryOutputURL: temporaryURL,
            sourceDuration: duration,
            onEvent: onEvent
        )
    }

    func run() async throws -> EncodingOutput {
        try Task.checkCancellation()
        return try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { continuation in
                lock.lock()
                guard !terminal else {
                    lock.unlock()
                    continuation.resume(throwing: CancellationError())
                    return
                }
                self.continuation = continuation
                lock.unlock()
                start()
            }
        } onCancel: {
            cancel()
        }
    }

    func cancel() {
        lock.lock()
        guard !terminal else {
            lock.unlock()
            return
        }
        cancelled = true
        lock.unlock()

        reader.cancelReading()
        writer.cancelWriting()
        complete(.failure(CancellationError()))
    }

    private func start() {
        onEvent(.stateChanged(.preparing))
        guard writer.startWriting() else {
            complete(.failure(writer.error ?? NOVAEngineError.writerCreationFailed))
            return
        }
        guard reader.startReading() else {
            complete(.failure(reader.error ?? NOVAEngineError.readerCreationFailed))
            return
        }

        writer.startSession(atSourceTime: .zero)
        transition(to: .encoding)

        videoWriterInput.requestMediaDataWhenReady(on: videoQueue) { [weak self] in
            self?.drain(
                output: self?.videoReaderOutput,
                input: self?.videoWriterInput,
                isVideo: true
            )
        }

        if let audioReaderOutput, let audioWriterInput {
            audioWriterInput.requestMediaDataWhenReady(on: audioQueue) { [weak self] in
                self?.drain(output: audioReaderOutput, input: audioWriterInput, isVideo: false)
            }
        }
    }

    private func drain(
        output: AVAssetReaderTrackOutput?,
        input: AVAssetWriterInput?,
        isVideo: Bool
    ) {
        guard let output, let input else {
            fail(NOVAEngineError.mediaReadFailed)
            return
        }

        while input.isReadyForMoreMediaData {
            lock.lock()
            let shouldStop = terminal || cancelled
            lock.unlock()
            if shouldStop { return }

            guard let sampleBuffer = output.copyNextSampleBuffer() else {
                if reader.status == .failed {
                    fail(reader.error ?? NOVAEngineError.mediaReadFailed)
                    return
                }
                input.markAsFinished()
                trackDidFinish()
                return
            }

            var shouldAppend = true
            if isVideo,
               let targetRate = request.configuration.outputFrameRate,
               targetRate.isValid {
                let timestamp = CMSampleBufferGetPresentationTimeStamp(sampleBuffer)
                if let previousTimestamp = lastWrittenVideoTimestamp {
                    let elapsed = CMTimeSubtract(timestamp, previousTimestamp)
                    let minimumInterval = CMTime(
                        value: Int64(targetRate.denominator),
                        timescale: Int32(targetRate.numerator)
                    )
                    shouldAppend = CMTimeCompare(elapsed, minimumInterval) >= 0
                }
                if shouldAppend {
                    lastWrittenVideoTimestamp = timestamp
                }
            }

            if shouldAppend {
                guard writer.status == .writing, input.append(sampleBuffer) else {
                    fail(writer.error ?? NOVAEngineError.mediaWriteFailed)
                    return
                }
            }

            if isVideo {
                let timestamp = CMTimeGetSeconds(CMSampleBufferGetPresentationTimeStamp(sampleBuffer))
                if timestamp.isFinite, sourceDuration > 0 {
                    let fraction = min(max(timestamp / sourceDuration, 0), 1)
                    onEvent(.progress(
                        EncodingProgress(
                            fractionCompleted: fraction,
                            framesPerSecond: nil,
                            estimatedTimeRemaining: nil,
                            encodedBytes: nil
                        )
                    ))
                }
            }
        }
    }

    private func trackDidFinish() {
        lock.lock()
        guard !terminal else {
            lock.unlock()
            return
        }
        completedTracks += 1
        let expectedTracks = audioReaderOutput == nil ? 1 : 2
        let shouldFinalize = completedTracks == expectedTracks
        lock.unlock()

        guard shouldFinalize else { return }
        transition(to: .finalizing)
        writer.finishWriting { [weak self] in
            guard let self else { return }
            guard self.writer.status == .completed else {
                self.fail(self.writer.error ?? NOVAEngineError.mediaWriteFailed)
                return
            }
            Task {
                await self.verifyAndFinalize()
            }
        }
    }

    private func verifyAndFinalize() async {
        transition(to: .verifying)
        do {
            let outputAsset = AVURLAsset(url: temporaryOutputURL)
            let durationTime = try await outputAsset.load(.duration)
            let duration = CMTimeGetSeconds(durationTime)
            let tracks = try await outputAsset.loadTracks(withMediaType: .video)
            guard let videoTrack = tracks.first else {
                throw NOVAEngineError.outputVerificationFailed
            }

            let (size, transform, descriptions) = try await videoTrack.load(
                .naturalSize,
                .preferredTransform,
                .formatDescriptions
            )
            let expectedCodecSubtype: FourCharCode
            switch request.configuration.videoCodec {
            case .h264:
                expectedCodecSubtype = kCMVideoCodecType_H264
            case .hevc:
                expectedCodecSubtype = kCMVideoCodecType_HEVC
            }
            guard descriptions.contains(where: {
                CMFormatDescriptionGetMediaSubType($0) == expectedCodecSubtype
            }) else {
                throw NOVAEngineError.outputVerificationFailed
            }

            let displaySize = size.applying(transform)
            let actualWidth = Int(abs(displaySize.width).rounded())
            let actualHeight = Int(abs(displaySize.height).rounded())
            let expectedDimensions = request.configuration.outputDimensions ??
                VideoDimensions(width: sourceInspection.width, height: sourceInspection.height)
            let durationTolerance = max(1.0, sourceDuration * 0.02)

            guard duration.isFinite,
                  duration > 0,
                  abs(duration - sourceDuration) <= durationTolerance,
                  actualWidth == expectedDimensions.width,
                  actualHeight == expectedDimensions.height else {
                throw NOVAEngineError.outputVerificationFailed
            }

            if request.configuration.audioMode == .aac {
                let audioTracks = try await outputAsset.loadTracks(withMediaType: .audio)
                guard let audioTrack = audioTracks.first else {
                    throw NOVAEngineError.outputVerificationFailed
                }
                let audioDescriptions = try await audioTrack.load(.formatDescriptions)
                guard audioDescriptions.contains(where: {
                    CMFormatDescriptionGetMediaSubType($0) == kAudioFormatMPEG4AAC
                }) else {
                    throw NOVAEngineError.outputVerificationFailed
                }
            }

            let elapsed = max(Date().timeIntervalSince(startedAt), 0)
            try commitOutput(elapsedTime: elapsed)
        } catch is CancellationError {
            complete(.failure(CancellationError()))
        } catch {
            fail(error)
        }
    }

    private func commitOutput(elapsedTime: TimeInterval) throws {
        lock.lock()
        guard !terminal, !cancelled else {
            lock.unlock()
            throw CancellationError()
        }
        guard !FileManager.default.fileExists(atPath: request.outputURL.path) else {
            lock.unlock()
            throw NOVAEngineError.outputAlreadyExists
        }

        do {
            try FileManager.default.moveItem(at: temporaryOutputURL, to: request.outputURL)
        } catch {
            lock.unlock()
            throw error
        }

        terminal = true
        state = .completed
        let continuation = self.continuation
        self.continuation = nil
        lock.unlock()

        onEvent(.stateChanged(.completed))
        continuation?.resume(
            returning: EncodingOutput(
                outputURL: request.outputURL,
                elapsedTime: elapsedTime
            )
        )
    }

    private func transition(to next: EncodingJobState) {
        lock.lock()
        guard !terminal, state.canTransition(to: next) else {
            lock.unlock()
            return
        }
        state = next
        lock.unlock()
        onEvent(.stateChanged(next))
    }

    private func fail(_ error: Error) {
        reader.cancelReading()
        writer.cancelWriting()
        complete(.failure(error))
    }

    private func complete(_ result: Result<EncodingOutput, Error>) {
        lock.lock()
        guard !terminal else {
            lock.unlock()
            return
        }
        terminal = true
        let terminalState: EncodingJobState?
        if case .failure(let error) = result {
            let isCancellation = error is CancellationError || cancelled
            terminalState = isCancellation ? .cancelled : .failed
            state = terminalState ?? state
        } else {
            terminalState = nil
        }
        let continuation = self.continuation
        self.continuation = nil
        lock.unlock()

        if case .failure = result {
            try? FileManager.default.removeItem(at: temporaryOutputURL)
        }
        if let terminalState {
            onEvent(.stateChanged(terminalState))
        }
        continuation?.resume(with: result)
    }
}
