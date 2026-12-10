import Foundation

enum MediaStorageService {
    private static let mediaDirectoryName = "AgilityLens/Media"

    static var mediaDirectory: URL {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        let dir = appSupport.appendingPathComponent(mediaDirectoryName, isDirectory: true)
        if !FileManager.default.fileExists(atPath: dir.path) {
            try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        }
        return dir
    }

    static func url(forRelativePath relativePath: String) -> URL {
        mediaDirectory.appendingPathComponent(relativePath)
    }

    static func newVideoRelativePath(prefix: String = "run") -> String {
        "\(prefix)_\(UUID().uuidString).mp4"
    }

    static func saveMapImageData(_ data: Data) throws -> String {
        let relativePath = "map_\(UUID().uuidString).jpg"
        let dest = url(forRelativePath: relativePath)
        try data.write(to: dest, options: .atomic)
        return relativePath
    }

    static func deleteFile(relativePath: String?) {
        guard let relativePath, !relativePath.isEmpty else { return }
        // Keep the shared mock video reusable across multiple mock runs if needed.
        if relativePath == SampleRunGenerator.sampleVideoFilename { return }
        let fileURL = url(forRelativePath: relativePath)
        try? FileManager.default.removeItem(at: fileURL)
    }
}
