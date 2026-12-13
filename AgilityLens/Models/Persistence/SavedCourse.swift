import Foundation
import SwiftData

@Model
final class SavedCourse {
    @Attribute(.unique) var id: UUID
    var name: String
    var createdAt: Date
    var mapImageRelativePath: String
    var manifestData: Data
    var defaultCameraViewpointRaw: String
    var notes: String

    init(
        id: UUID = UUID(),
        name: String,
        createdAt: Date = Date(),
        mapImageRelativePath: String,
        manifest: [CourseManifestItem],
        defaultCameraViewpoint: CameraViewpoint = .auto,
        notes: String = ""
    ) {
        self.id = id
        self.name = name
        self.createdAt = createdAt
        self.mapImageRelativePath = mapImageRelativePath
        self.manifestData = (try? JSONEncoder().encode(manifest)) ?? Data()
        self.defaultCameraViewpointRaw = defaultCameraViewpoint.rawValue
        self.notes = notes
    }

    var mapImageURL: URL {
        MediaStorageService.url(forRelativePath: mapImageRelativePath)
    }

    var manifest: [CourseManifestItem] {
        get {
            (try? JSONDecoder().decode([CourseManifestItem].self, from: manifestData)) ?? []
        }
        set {
            manifestData = (try? JSONEncoder().encode(newValue)) ?? Data()
        }
    }

    var defaultCameraViewpoint: CameraViewpoint {
        get {
            CameraViewpoint(rawValue: defaultCameraViewpointRaw) ?? .auto
        }
        set {
            defaultCameraViewpointRaw = newValue.rawValue
        }
    }

    var obstacleCount: Int {
        manifest.count
    }

    func loadMapJPEGData() -> Data? {
        try? Data(contentsOf: mapImageURL)
    }
}
