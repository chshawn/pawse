import Foundation
import Observation
import SwiftData
import UIKit

struct AnalysisJobRequest {
    let runTitle: String
    let sourceVideoURL: URL
    let mapJPEGData: Data?
    let existingMapRelativePath: String?
    let verifiedManifest: [CourseManifestItem]?
    let cameraViewpoint: CameraViewpoint
    let obstacleRange: ClosedRange<Int>?
    let runContextNotes: String
}

/// App-wide coordinator that runs video compression, background URLSession upload, and Gemini analysis
/// independently of modal sheet lifecycle, so users can minimize Pawse, browse other runs, switch apps,
/// or lock their iPhone while waiting.
@Observable
@MainActor
final class ActiveAnalysisManager {
    var isRunning: Bool = false
    var activeJobTitle: String = ""
    var pipelineStage: AnalysisPipelineStage = .compressing
    var statusMessage: String = ""
    var compressionProgress: Double = 0.0
    var uploadProgress: Double = 0.0
    var startTime: Date?
    var activeModelName: String = ""
    var activeFPS: Int = 5
    var errorMessage: String?
    var lastCompletedRun: AgilityRun?

    private let geminiClient = GeminiClient()
    private var currentTask: Task<AgilityRun?, Never>?
    private var lastRequest: AnalysisJobRequest?

    func startAnalysis(
        request: AnalysisJobRequest,
        modelContext: ModelContext,
        onComplete: ((AgilityRun) -> Void)? = nil
    ) {
        guard !isRunning else { return }
        lastRequest = request
        errorMessage = nil
        lastCompletedRun = nil

        currentTask = Task { [weak self] in
            guard let self else { return nil }
            let run = await self.execute(request: request, modelContext: modelContext)
            if let run {
                onComplete?(run)
            }
            return run
        }
    }

    func retryLast(modelContext: ModelContext, onComplete: ((AgilityRun) -> Void)? = nil) {
        guard let lastRequest else { return }
        startAnalysis(request: lastRequest, modelContext: modelContext, onComplete: onComplete)
    }

    func clearError() {
        errorMessage = nil
    }

    private func execute(request: AnalysisJobRequest, modelContext: ModelContext) async -> AgilityRun? {
        guard let apiKey = KeychainService.loadGeminiAPIKey() else {
            errorMessage = GeminiClientError.missingAPIKey.localizedDescription
            return nil
        }

        await NotificationService.requestPermissionIfNeeded()

        let profile = HandlerProfile.load()
        let resolvedTitle = request.runTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? "\(profile.dogName.isEmpty ? "Agility" : profile.dogName) • \(profile.ruleset.rawValue) Run"
            : request.runTitle.trimmingCharacters(in: .whitespacesAndNewlines)

        isRunning = true
        activeJobTitle = resolvedTitle
        pipelineStage = .compressing
        compressionProgress = 0.0
        uploadProgress = 0.0
        startTime = Date()
        activeModelName = profile.selectedModel.rawValue
        activeFPS = Int(profile.videoFPS.rounded())
        errorMessage = nil

        // Request background task grace window for local compression & polling steps.
        // Heavy upload + generateContent run on URLSessionConfiguration.background (nsurlsessiond).
        var backgroundTaskID: UIBackgroundTaskIdentifier = .invalid
        backgroundTaskID = UIApplication.shared.beginBackgroundTask(withName: "PawseVideoAnalysis") {
            if backgroundTaskID != .invalid {
                UIApplication.shared.endBackgroundTask(backgroundTaskID)
                backgroundTaskID = .invalid
            }
        }

        defer {
            isRunning = false
            if backgroundTaskID != .invalid {
                UIApplication.shared.endBackgroundTask(backgroundTaskID)
                backgroundTaskID = .invalid
            }
        }

        let videoRelativePath = MediaStorageService.newVideoRelativePath()
        let compressedURL = MediaStorageService.url(forRelativePath: videoRelativePath)
        var createdMapRelativePath: String?

        do {
            // 1. Compress locally to <=1080p H.264/MP4 preserving audio
            pipelineStage = .compressing
            statusMessage = "Compressing to 1080p MP4 (preserving audio)..."
            _ = try await VideoCompressor.compressTo1080pMP4(
                sourceURL: request.sourceVideoURL,
                destinationURL: compressedURL,
                onProgress: { [weak self] progress in
                    Task { @MainActor [weak self] in
                        self?.compressionProgress = progress
                    }
                }
            )
            compressionProgress = 1.0

            // Reuse SavedCourse's map file path if available, otherwise save a copy locally
            let finalMapRelativePath: String?
            if let existingPath = request.existingMapRelativePath {
                finalMapRelativePath = existingPath
            } else if let mapData = request.mapJPEGData {
                let saved = try MediaStorageService.saveMapImageData(mapData)
                createdMapRelativePath = saved
                finalMapRelativePath = saved
            } else {
                finalMapRelativePath = nil
            }

            // 2. Upload via Background URLSession + Poll + Analyze via Background URLSession
            let analysis = try await geminiClient.uploadAndAnalyzeVideo(
                videoURL: compressedURL,
                mapJPEGData: request.mapJPEGData,
                verifiedManifest: request.verifiedManifest,
                cameraViewpoint: request.cameraViewpoint,
                obstacleRange: request.obstacleRange,
                runContextNotes: request.runContextNotes,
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

            let manifestData = request.verifiedManifest.flatMap { try? JSONEncoder().encode($0) }

            let run = AgilityRun(
                title: resolvedTitle,
                createdAt: Date(),
                videoRelativePath: videoRelativePath,
                mapImageRelativePath: finalMapRelativePath,
                isMockRun: false,
                modelUsed: profile.selectedModel.rawValue,
                fpsUsed: profile.videoFPS,
                rulesetSnapshot: profile.summarySnapshot,
                runSummary: analysis.runSummary,
                courseManifestData: manifestData,
                obstacles: obstacleModels,
                coaching: coachingModel
            )

            modelContext.insert(run)
            try modelContext.save()

            lastCompletedRun = run

            // Notify user (shows on Lock Screen or if user switched to another app)
            NotificationService.notifyAnalysisComplete(
                runTitle: resolvedTitle,
                greenCount: run.greenCount,
                orangeCount: run.orangeCount,
                redCount: run.redCount
            )
            UINotificationFeedbackGenerator().notificationOccurred(.success)
            return run
        } catch {
            MediaStorageService.deleteFile(relativePath: videoRelativePath)
            MediaStorageService.deleteFile(relativePath: createdMapRelativePath)
            errorMessage = error.localizedDescription
            NotificationService.notifyAnalysisFailed(runTitle: resolvedTitle, reason: error.localizedDescription)
            UINotificationFeedbackGenerator().notificationOccurred(.error)
            return nil
        }
    }
}
