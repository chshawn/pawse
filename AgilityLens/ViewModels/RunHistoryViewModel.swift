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
        for run in runs {
            MediaStorageService.deleteFile(relativePath: run.videoRelativePath)
            MediaStorageService.deleteFile(relativePath: run.mapImageRelativePath)
            context.delete(run)
        }
        try? context.save()
    }
}
