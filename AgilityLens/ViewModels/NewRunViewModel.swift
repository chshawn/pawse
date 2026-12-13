import CoreTransferable
import Foundation
import Observation
import PhotosUI
import SwiftUI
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
    case courseAndContext = 0
    case videoSelection = 1
    case analyzing = 2
}

@Observable
@MainActor
final class NewRunViewModel {
    var step: NewRunStep = .courseAndContext
    var runTitle: String = ""

    // Step 1: Decoupled Saved Course + Partial Scope + Run Context
    var selectedCourse: SavedCourse?
    var cameraViewpoint: CameraViewpoint = .auto
    var isPartialCourse: Bool = false
    var startObstacleNumber: Int = 1
    var endObstacleNumber: Int = 1
    var runContextNotes: String = ""

    // Step 2: Run Video
    var selectedVideoItem: PhotosPickerItem?
    var sourceVideoURL: URL?
    var isLoadingVideoItem: Bool = false
    var errorMessage: String?

    var hasAPIKey: Bool {
        KeychainService.loadGeminiAPIKey() != nil
    }

    var availableObstacleNumbers: [Int] {
        guard let selectedCourse else { return [] }
        let nums = selectedCourse.manifest.map(\.number).sorted()
        return nums
    }

    var activeObstacleRange: ClosedRange<Int>? {
        guard isPartialCourse, selectedCourse != nil, !availableObstacleNumbers.isEmpty else {
            return nil
        }
        let low = min(startObstacleNumber, endObstacleNumber)
        let high = max(startObstacleNumber, endObstacleNumber)
        return low...high
    }

    var scopeSummaryText: String {
        if let range = activeObstacleRange {
            return "Partial: #\(range.lowerBound)–#\(range.upperBound)"
        }
        if let selectedCourse {
            return "Full course (\(selectedCourse.obstacleCount) obstacles)"
        }
        return "Auto-detect from video"
    }

    func selectCourse(_ course: SavedCourse?) {
        selectedCourse = course
        if let course {
            cameraViewpoint = course.defaultCameraViewpoint
            let nums = course.manifest.map(\.number).sorted()
            if let first = nums.first, let last = nums.last {
                startObstacleNumber = first
                endObstacleNumber = last
            } else {
                isPartialCourse = false
            }
        } else {
            cameraViewpoint = .auto
            isPartialCourse = false
        }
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

    func buildJobRequest() -> AnalysisJobRequest? {
        guard let sourceVideoURL else {
            errorMessage = "Please select a run video first."
            return nil
        }

        let manifest = selectedCourse?.manifest
        let mapData = selectedCourse?.loadMapJPEGData()

        var title = runTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        if title.isEmpty, let course = selectedCourse {
            if let range = activeObstacleRange {
                title = "\(course.name) (#\(range.lowerBound)–#\(range.upperBound))"
            } else {
                title = course.name
            }
        }

        return AnalysisJobRequest(
            runTitle: title,
            sourceVideoURL: sourceVideoURL,
            mapJPEGData: mapData,
            existingMapRelativePath: selectedCourse?.mapImageRelativePath,
            verifiedManifest: (manifest?.isEmpty == false) ? manifest : nil,
            cameraViewpoint: cameraViewpoint,
            obstacleRange: activeObstacleRange,
            runContextNotes: runContextNotes
        )
    }
}
