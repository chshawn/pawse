import Foundation
import Observation
import SwiftData

@Observable
@MainActor
final class RunHistoryViewModel {
    var isLoadingSample: Bool = false
    var errorMessage: String?

    func loadSampleRun(context: ModelContext) async -> AgilityRun? {
        guard !isLoadingSample else { return nil }
        isLoadingSample = true
        errorMessage = nil
        defer { isLoadingSample = false }

        do {
            let profile = HandlerProfile.load()
            let sampleRun = try await SampleRunGenerator.createSampleRun(profile: profile)
            context.insert(sampleRun)
            try context.save()
            return sampleRun
        } catch {
            errorMessage = "Could not create sample run: \(error.localizedDescription)"
            return nil
        }
    }

    func deleteRuns(_ runs: [AgilityRun], context: ModelContext) {
        // Keep map images that belong to any SavedCourse so deleting a run never breaks a saved course.
        let savedCourses = (try? context.fetch(FetchDescriptor<SavedCourse>())) ?? []
        let protectedMapPaths = Set(savedCourses.map(\.mapImageRelativePath))

        for run in runs {
            MediaStorageService.deleteFile(relativePath: run.videoRelativePath)
            if let mapPath = run.mapImageRelativePath, !protectedMapPaths.contains(mapPath) {
                MediaStorageService.deleteFile(relativePath: mapPath)
            }
            context.delete(run)
        }
        try? context.save()
    }
}
