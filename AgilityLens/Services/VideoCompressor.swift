import AVFoundation
import Foundation

enum VideoCompressionError: LocalizedError {
    case missingVideoTrack
    case exportSessionCreationFailed
    case exportFailed(String)

    var errorDescription: String? {
        switch self {
        case .missingVideoTrack:
            return "The selected file does not contain a valid video track."
        case .exportSessionCreationFailed:
            return "Could not initialize local video compressor."
        case .exportFailed(let reason):
            return "Video compression failed: \(reason)"
        }
    }
}

enum VideoCompressor {
    /// Downscales a source video locally to max 1080p H.264/MP4 while preserving the original audio track
    /// (critical for hearing bar drops and verbal cue timing).
    static func compressTo1080pMP4(
        sourceURL: URL,
        destinationURL: URL
    ) async throws -> URL {
        let asset = AVURLAsset(url: sourceURL)
        let videoTracks = try await asset.loadTracks(withMediaType: .video)
        guard let videoTrack = videoTracks.first else {
            throw VideoCompressionError.missingVideoTrack
        }

        let naturalSize = try await videoTrack.load(.naturalSize)
        let transform = try await videoTrack.load(.preferredTransform)
        let transformedSize = naturalSize.applying(transform)
        let width = abs(transformedSize.width)
        let height = abs(transformedSize.height)
        let longestSide = max(width, height)

        // AVAssetExportPreset1920x1080 transcodes video to H.264 <= 1080p and preserves the audio track as AAC in MP4.
        // If the source is already <= 1080p, HighestQuality re-wraps/encodes cleanly to MP4 while keeping audio intact.
        let preferredPreset: String = longestSide > 1920
            ? AVAssetExportPreset1920x1080
            : AVAssetExportPresetHighestQuality

        let compatiblePresets = AVAssetExportSession.exportPresets(compatibleWith: asset)
        let chosenPreset: String
        if compatiblePresets.contains(preferredPreset) {
            chosenPreset = preferredPreset
        } else if compatiblePresets.contains(AVAssetExportPreset1920x1080) {
            chosenPreset = AVAssetExportPreset1920x1080
        } else {
            chosenPreset = AVAssetExportPresetMediumQuality
        }

        guard let exportSession = AVAssetExportSession(asset: asset, presetName: chosenPreset) else {
            throw VideoCompressionError.exportSessionCreationFailed
        }

        if FileManager.default.fileExists(atPath: destinationURL.path) {
            try FileManager.default.removeItem(at: destinationURL)
        }

        exportSession.shouldOptimizeForNetworkUse = true

        do {
            try await exportSession.export(to: destinationURL, as: .mp4)
        } catch {
            throw VideoCompressionError.exportFailed(error.localizedDescription)
        }

        return destinationURL
    }
}
