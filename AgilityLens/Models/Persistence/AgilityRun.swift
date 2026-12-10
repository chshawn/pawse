import Foundation
import SwiftData

@Model
final class AgilityRun {
    @Attribute(.unique) var id: UUID
    var title: String
    var createdAt: Date
    var videoRelativePath: String
    var mapImageRelativePath: String?
    var isMockRun: Bool
    var modelUsed: String
    var fpsUsed: Double
    var rulesetSnapshot: String
    var runSummary: String
    var courseManifestData: Data?

    @Relationship(deleteRule: .cascade, inverse: \ObstacleResult.run)
    var obstacles: [ObstacleResult] = []

    @Relationship(deleteRule: .cascade, inverse: \CoachingFeedback.run)
    var coaching: CoachingFeedback?

    init(
        id: UUID = UUID(),
        title: String,
        createdAt: Date = Date(),
        videoRelativePath: String,
        mapImageRelativePath: String? = nil,
        isMockRun: Bool = false,
        modelUsed: String,
        fpsUsed: Double,
        rulesetSnapshot: String,
        runSummary: String,
        courseManifestData: Data? = nil,
        obstacles: [ObstacleResult] = [],
        coaching: CoachingFeedback? = nil
    ) {
        self.id = id
        self.title = title
        self.createdAt = createdAt
        self.videoRelativePath = videoRelativePath
        self.mapImageRelativePath = mapImageRelativePath
        self.isMockRun = isMockRun
        self.modelUsed = modelUsed
        self.fpsUsed = fpsUsed
        self.rulesetSnapshot = rulesetSnapshot
        self.runSummary = runSummary
        self.courseManifestData = courseManifestData
        self.obstacles = obstacles
        self.coaching = coaching
    }

    var sortedObstacles: [ObstacleResult] {
        obstacles.sorted { $0.sequenceNumber < $1.sequenceNumber }
    }

    var greenCount: Int {
        obstacles.filter { $0.effectiveStatus == .green }.count
    }

    var orangeCount: Int {
        obstacles.filter { $0.effectiveStatus == .orange }.count
    }

    var redCount: Int {
        obstacles.filter { $0.effectiveStatus == .red }.count
    }

    var videoURL: URL {
        MediaStorageService.url(forRelativePath: videoRelativePath)
    }

    var mapImageURL: URL? {
        guard let mapImageRelativePath else { return nil }
        return MediaStorageService.url(forRelativePath: mapImageRelativePath)
    }

    var decodedCourseManifest: [CourseManifestItem] {
        guard let courseManifestData,
              let items = try? JSONDecoder().decode([CourseManifestItem].self, from: courseManifestData) else {
            return []
        }
        return items
    }
}
