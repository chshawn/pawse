import CoreTransferable
import Foundation
import Observation
import PhotosUI
import SwiftData
import SwiftUI
import UIKit
import UniformTypeIdentifiers

struct PickedMovieTransferable: Transferable {
    let url: URL

    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(contentType: .movie) { movie in
            SentTransferredFile(movie.url)
        } importing: { received in
            let tempURL = FileManager.default.temporaryDirectory
                .appendingPathComponent("picked_\(UUID().uuidString).\(received.file.pathExtension.isEmpty ? "mov" : received.file.pathExtension)")
            if FileManager.default.fileExists(atPath: tempURL.path) {
                try FileManager.default.removeItem(at: tempURL)
            }
            try FileManager.default.copyItem(at: received.file, to: tempURL)
            return Self(url: tempURL)
        }
    }
}

enum NewRunStep: Int, CaseIterable {
    case courseMap = 0
    case videoSelection = 1
    case analyzing = 2
}

@Observable
@MainActor
final class NewRunViewModel {
    var step: NewRunStep = .courseMap
    var runTitle: String = ""

    // Step A: Course Map
    var selectedMapPhotoItem: PhotosPickerItem?
    var mapJPEGData: Data?
    var mapPreviewImage: UIImage?
    var extractedManifest: [CourseManifestItem] = []
    var cameraViewpoint: CameraViewpoint = .auto
    var isExtractingMap: Bool = false
    var showManifestReviewSheet: Bool = false

    // Step B: Run Video
    var selectedVideoItem: PhotosPickerItem?
    var sourceVideoURL: URL?
    var isLoadingVideoItem: Bool = false

    // Step C: Pipeline Progress
    var isProcessing: Bool = false
    var pipelineStage: AnalysisPipelineStage = .compressing
    var statusMessage: String = ""
    var compressionProgress: Double = 0.0
    var uploadProgress: Double = 0.0
    var analysisStartTime: Date?
    var activeModelName: String = ""
    var activeFPS: Int = 5
    var errorMessage: String?

    private let geminiClient = GeminiClient()

    var hasAPIKey: Bool {
        KeychainService.loadGeminiAPIKey() != nil
    }

    func handleMapPhotoSelection() async {
        guard let item = selectedMapPhotoItem else { return }
        errorMessage = nil
        do {
            guard let rawData = try await item.loadTransferable(type: Data.self),
                  let uiImage = UIImage(data: rawData),
                  let jpeg = uiImage.jpegData(compressionQuality: 0.9) else {
                errorMessage = "Could not load the selected course map image."
                return
            }
            mapPreviewImage = uiImage
            mapJPEGData = jpeg
            await extractCourseManifest()
        } catch {
            errorMessage = "Failed to load course map: \(error.localizedDescription)"
        }
    }

    func extractCourseManifest() async {
        guard let jpeg = mapJPEGData else { return }
        guard let apiKey = KeychainService.loadGeminiAPIKey() else {
            errorMessage = GeminiClientError.missingAPIKey.localizedDescription
            return
        }

        isExtractingMap = true
        errorMessage = nil
        defer { isExtractingMap = false }

        do {
            let profile = HandlerProfile.load()
            let items = try await geminiClient.extractCourseMap(
                jpegData: jpeg,
                model: profile.selectedModel,
                apiKey: apiKey
            )
            extractedManifest = items
            showManifestReviewSheet = true
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func clearCourseMap() {
        selectedMapPhotoItem = nil
        mapJPEGData = nil
        mapPreviewImage = nil
        extractedManifest = []
        cameraViewpoint = .auto
        errorMessage = nil
    }

    func handleVideoSelection() async {
        guard let item = selectedVideoItem else { return }
        isLoadingVideoItem = true
        errorMessage = nil
        defer { isLoadingVideoItem = false }

        do {
            guard let movie = try await item.loadTransferable(type: PickedMovieTransferable.self) else {
                errorMessage = "Could not import the selected video."
                return
            }
            sourceVideoURL = movie.url
        } catch {
            errorMessage = "Failed to import video: \(error.localizedDescription)"
        }
    }

    func startFullAnalysis(context: ModelContext) async -> AgilityRun? {
        guard let sourceVideoURL else {
            errorMessage = "Please select a run video first."
            return nil
        }
        guard let apiKey = KeychainService.loadGeminiAPIKey() else {
            errorMessage = GeminiClientError.missingAPIKey.localizedDescription
            return nil
        }

        let profile = HandlerProfile.load()
        step = .analyzing
        isProcessing = true
        pipelineStage = .compressing
        compressionProgress = 0.0
        uploadProgress = 0.0
        analysisStartTime = Date()
        activeModelName = profile.selectedModel.rawValue
        activeFPS = Int(profile.videoFPS.rounded())
        errorMessage = nil

        // Keep the screen awake so auto-lock doesn't interrupt long uploads/analysis.
        UIApplication.shared.isIdleTimerDisabled = true

        // Request a background execution grace window in case the user switches apps or manually locks the phone.
        var backgroundTaskID: UIBackgroundTaskIdentifier = .invalid
        backgroundTaskID = UIApplication.shared.beginBackgroundTask(withName: "PawseVideoAnalysis") {
            if backgroundTaskID != .invalid {
                UIApplication.shared.endBackgroundTask(backgroundTaskID)
                backgroundTaskID = .invalid
            }
        }

        defer {
            isProcessing = false
            UIApplication.shared.isIdleTimerDisabled = false
            if backgroundTaskID != .invalid {
                UIApplication.shared.endBackgroundTask(backgroundTaskID)
                backgroundTaskID = .invalid
            }
        }

        let videoRelativePath = MediaStorageService.newVideoRelativePath()
        let compressedURL = MediaStorageService.url(forRelativePath: videoRelativePath)
        var savedMapRelativePath: String?

        do {
            // 1. Compress locally to <=1080p H.264/MP4 preserving audio
            pipelineStage = .compressing
            statusMessage = "Compressing to 1080p MP4 (preserving audio)..."
            _ = try await VideoCompressor.compressTo1080pMP4(
                sourceURL: sourceVideoURL,
                destinationURL: compressedURL,
                onProgress: { [weak self] progress in
                    Task { @MainActor [weak self] in
                        self?.compressionProgress = progress
                    }
                }
            )
            compressionProgress = 1.0

            // Save optional map image locally
            if let mapJPEGData {
                savedMapRelativePath = try MediaStorageService.saveMapImageData(mapJPEGData)
            }

            // 2. Upload via File API + poll + generateContent
            let manifestToSend = extractedManifest.isEmpty ? nil : extractedManifest
            let analysis = try await geminiClient.uploadAndAnalyzeVideo(
                videoURL: compressedURL,
                mapJPEGData: mapJPEGData,
                verifiedManifest: manifestToSend,
                cameraViewpoint: cameraViewpoint,
                profile: profile,
                apiKey: apiKey,
                onUploadProgress: { [weak self] progress in
                    Task { @MainActor [weak self] in
                        self?.uploadProgress = progress
                    }
                },
                onStageChange: { [weak self] stage, message in
                    Task { @MainActor [weak self] in
                        self?.pipelineStage = stage
                        self?.statusMessage = message
                    }
                }
            )

            // 3. Persist into SwiftData
            pipelineStage = .saving
            statusMessage = "Saving run report..."
            let title = runTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                ? "\(profile.dogName.isEmpty ? "Agility" : profile.dogName) • \(profile.ruleset.rawValue) Run"
                : runTitle.trimmingCharacters(in: .whitespacesAndNewlines)

            let obstacleModels = analysis.obstacles.map { dto in
                ObstacleResult(
                    sequenceNumber: dto.sequenceNumber,
                    obstacleType: dto.obstacleType,
                    startSec: dto.startSec,
                    endSec: dto.endSec,
                    aiStatus: dto.status,
                    confidence: dto.confidence,
                    faultDetail: dto.faultDetail,
                    handlingNote: dto.handlingNote
                )
            }

            let coachingModel = CoachingFeedback(
                crossMechanics: analysis.coaching.crossMechanics,
                cueTimingAndAudio: analysis.coaching.cueTimingAndAudio,
                courseLineEfficiency: analysis.coaching.courseLineEfficiency,
                strengths: analysis.coaching.strengths,
                topImprovements: analysis.coaching.topImprovements
            )

            let manifestData = manifestToSend.flatMap { try? JSONEncoder().encode($0) }

            let run = AgilityRun(
                title: title,
                createdAt: Date(),
                videoRelativePath: videoRelativePath,
                mapImageRelativePath: savedMapRelativePath,
                isMockRun: false,
                modelUsed: profile.selectedModel.rawValue,
                fpsUsed: profile.videoFPS,
                rulesetSnapshot: profile.summarySnapshot,
                runSummary: analysis.runSummary,
                courseManifestData: manifestData,
                obstacles: obstacleModels,
                coaching: coachingModel
            )

            context.insert(run)
            try context.save()

            // Remove temporary picked file
            try? FileManager.default.removeItem(at: sourceVideoURL)

            UINotificationFeedbackGenerator().notificationOccurred(.success)
            return run
        } catch {
            MediaStorageService.deleteFile(relativePath: videoRelativePath)
            MediaStorageService.deleteFile(relativePath: savedMapRelativePath)
            UINotificationFeedbackGenerator().notificationOccurred(.error)
            errorMessage = error.localizedDescription
            return nil
        }
    }
}
