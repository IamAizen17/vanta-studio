import AVFoundation
import CoreMedia
import CryptoKit
import Foundation
import ImageIO
import UniformTypeIdentifiers

enum MediaInspectorError: LocalizedError, Sendable {
    case noVideoTrack
    case invalidDuration
    case inspectionFailed
    case thumbnailUnavailable

    var errorDescription: String? {
        switch self {
        case .noVideoTrack:
            return "This file does not contain a readable video track."
        case .invalidDuration:
            return "VANTA could not read the video's duration."
        case .inspectionFailed:
            return "VANTA could not inspect this video. Try importing it again."
        case .thumbnailUnavailable:
            return "A preview frame could not be generated for this video."
        }
    }
}

actor MediaInspector {
    static let shared = MediaInspector()

    private let fileManager = FileManager.default

    func inspect(_ media: ImportedMedia) async throws -> MediaInspection {
        do {
            let asset = AVURLAsset(url: media.url)
            let durationTime = try await asset.load(.duration)
            let duration = CMTimeGetSeconds(durationTime)

            guard duration.isFinite, duration >= 0 else {
                throw MediaInspectorError.invalidDuration
            }

            let videoTracks = try await asset.loadTracks(withMediaType: .video)
            guard let videoTrack = videoTracks.first else {
                throw MediaInspectorError.noVideoTrack
            }

            let naturalSize = try await videoTrack.load(.naturalSize)
            let preferredTransform = try await videoTrack.load(.preferredTransform)
            let nominalFrameRate = try await videoTrack.load(.nominalFrameRate)
            let videoDescriptions = try await videoTrack.load(.formatDescriptions)
            let displaySize = naturalSize.applying(preferredTransform)

            let frameRateValue = Double(nominalFrameRate)
            let frameRate = frameRateValue.isFinite && frameRateValue > 0
                ? frameRateValue
                : nil

            let videoCodec = videoDescriptions.first.map {
                Self.codecName(for: CMFormatDescriptionGetMediaSubType($0))
            } ?? "Unknown"

            let audioTracks = try await asset.loadTracks(withMediaType: .audio)
            var inspectedAudioTracks: [AudioTrackInspection] = []

            for (index, track) in audioTracks.enumerated() {
                let descriptions = try await track.load(.formatDescriptions)
                let description = descriptions.first
                let streamDescription = description.flatMap {
                    CMAudioFormatDescriptionGetStreamBasicDescription($0)?.pointee
                }

                let codec = description.map {
                    Self.codecName(for: CMFormatDescriptionGetMediaSubType($0))
                } ?? "Unknown"

                let channelCount = streamDescription.flatMap {
                    $0.mChannelsPerFrame > 0 ? Int($0.mChannelsPerFrame) : nil
                }
                let sampleRate = streamDescription.flatMap {
                    $0.mSampleRate.isFinite && $0.mSampleRate > 0 ? $0.mSampleRate : nil
                }

                inspectedAudioTracks.append(
                    AudioTrackInspection(
                        id: index,
                        codec: codec,
                        channelCount: channelCount,
                        sampleRate: sampleRate
                    )
                )
            }

            try Task.checkCancellation()

            let thumbnailURL: URL?
            do {
                thumbnailURL = try await thumbnail(for: media)
            } catch is CancellationError {
                throw CancellationError()
            } catch {
                thumbnailURL = nil
            }

            return MediaInspection(
                duration: duration,
                width: Self.pixelDimension(displaySize.width),
                height: Self.pixelDimension(displaySize.height),
                frameRate: frameRate,
                videoCodec: videoCodec,
                container: Self.containerName(for: media.url),
                audioTracks: inspectedAudioTracks,
                thumbnailURL: thumbnailURL
            )
        } catch is CancellationError {
            throw CancellationError()
        } catch let error as MediaInspectorError {
            throw error
        } catch {
            throw MediaInspectorError.inspectionFailed
        }
    }

    func thumbnail(for media: ImportedMedia) async throws -> URL {
        guard let cachesURL = fileManager.urls(
            for: .cachesDirectory,
            in: .userDomainMask
        ).first else {
            throw MediaInspectorError.thumbnailUnavailable
        }

        let directoryURL = cachesURL
            .appendingPathComponent("VANTAStudio/Thumbnails", isDirectory: true)
        try fileManager.createDirectory(
            at: directoryURL,
            withIntermediateDirectories: true
        )

        let cacheKey = SHA256.hash(
            data: Data(media.url.standardizedFileURL.absoluteString.utf8)
        )
        let filename = cacheKey.map { String(format: "%02x", $0) }.joined()
        let destinationURL = directoryURL.appendingPathComponent(filename).appendingPathExtension("jpg")

        if fileManager.fileExists(atPath: destinationURL.path) {
            return destinationURL
        }

        let temporaryURL = directoryURL
            .appendingPathComponent(".vanta-thumbnail-\(UUID().uuidString)")
            .appendingPathExtension("jpg")
        defer {
            try? fileManager.removeItem(at: temporaryURL)
        }

        try Task.checkCancellation()

        let asset = AVURLAsset(url: media.url)
        let generator = AVAssetImageGenerator(asset: asset)
        generator.appliesPreferredTrackTransform = true
        generator.maximumSize = CGSize(width: 1_280, height: 720)

        let generatedImage = try await generator.image(at: .zero)
        try Task.checkCancellation()

        guard let destination = CGImageDestinationCreateWithURL(
            temporaryURL as CFURL,
            UTType.jpeg.identifier as CFString,
            1,
            nil
        ) else {
            throw MediaInspectorError.thumbnailUnavailable
        }

        let options = [kCGImageDestinationLossyCompressionQuality: 0.82] as CFDictionary
        CGImageDestinationAddImage(destination, generatedImage.image, options)

        guard CGImageDestinationFinalize(destination) else {
            throw MediaInspectorError.thumbnailUnavailable
        }

        if fileManager.fileExists(atPath: destinationURL.path) {
            return destinationURL
        }

        try fileManager.moveItem(at: temporaryURL, to: destinationURL)
        return destinationURL
    }

    private static func pixelDimension(_ value: CGFloat) -> Int {
        let dimension = abs(value)
        guard dimension.isFinite, dimension < CGFloat(Int.max) else { return 0 }
        return Int(dimension.rounded())
    }

    private static func containerName(for url: URL) -> String {
        guard !url.pathExtension.isEmpty else { return "Unknown" }
        return UTType(filenameExtension: url.pathExtension)?.localizedDescription
            ?? url.pathExtension.uppercased()
    }

    private static func codecName(for code: FourCharCode) -> String {
        let bytes: [UInt8] = [
            UInt8((code >> 24) & 0xff),
            UInt8((code >> 16) & 0xff),
            UInt8((code >> 8) & 0xff),
            UInt8(code & 0xff)
        ]
        let identifier = String(bytes: bytes, encoding: .macOSRoman) ?? ""

        switch identifier {
        case "avc1", "avc3": return "H.264"
        case "hvc1", "hev1": return "HEVC"
        case "av01": return "AV1"
        case "mp4v": return "MPEG-4 Video"
        case "jpeg": return "Motion JPEG"
        case "apcn": return "Apple ProRes 422"
        case "apch": return "Apple ProRes 422 HQ"
        case "ap4h": return "Apple ProRes 4444"
        case "mp4a": return "AAC"
        case "ac-3": return "Dolby Digital"
        case "ec-3": return "Dolby Digital Plus"
        case "lpcm": return "Linear PCM"
        case "alac": return "Apple Lossless"
        case "Opus": return "Opus"
        default: return identifier.isEmpty ? "Unknown" : identifier
        }
    }
}
