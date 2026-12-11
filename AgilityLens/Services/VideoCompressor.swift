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
        destinationURL: URL,
        onProgress: (@Sendable (Double) -> Void)? = nil
    ) async throws -> URL {
        let asset = AVURLAsset(url: sourceURL)
        let videoTracks = try await asset.loadTracks(withMediaType: .video)
        guard !videoTracks.isEmpty else {
            throw VideoCompressionError.missingVideoTrack
        }

        // Always prefer AVAssetExportPreset1920x1080 when compatible so 1080p60/4K iPhone footage
        // is compressed to a reasonable H.264 bitrate while keeping up to 1080p video + original AAC audio.
        let compatiblePresets = AVAssetExportSession.exportPresets(compatibleWith: asset)
        let chosenPreset: String
        if compatiblePresets.contains(AVAssetExportPreset1920x1080) {
            chosenPreset = AVAssetExportPreset1920x1080
        } else if compatiblePresets.contains(AVAssetExportPreset1280x720) {
            chosenPreset = AVAssetExportPreset1280x720
        } else if compatiblePresets.contains(AVAssetExportPresetHighestQuality) {
            chosenPreset = AVAssetExportPresetHighestQuality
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

        let progressTask: Task<Void, Never>? = onProgress.map { callback in
            Task {
                for await state in exportSession.states(updateInterval: 0.2) {
                    if case .exporting(let progress) = state {
                        callback(min(1.0, max(0.0, progress.fractionCompleted)))
                    }
                }
            }
        }
        defer { progressTask?.cancel() }

        do {
            try await exportSession.export(to: destinationURL, as: .mp4)
            onProgress?(1.0)
        } catch {
            throw VideoCompressionError.exportFailed(error.localizedDescription)
        }

        return destinationURL
    }
}
