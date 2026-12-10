import Foundation

struct CourseManifestItem: Codable, Identifiable, Hashable, Sendable {
    var id: UUID
    var number: Int
    var obstacleType: String
    var notes: String

    init(id: UUID = UUID(), number: Int, obstacleType: String, notes: String = "") {
        self.id = id
        self.number = number
        self.obstacleType = obstacleType
        self.notes = notes
    }

    enum CodingKeys: String, CodingKey {
        case number
        case obstacleType
        case notes
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.id = UUID()
        self.number = try container.decode(Int.self, forKey: .number)
        self.obstacleType = try container.decode(String.self, forKey: .obstacleType)
        self.notes = try container.decodeIfPresent(String.self, forKey: .notes) ?? ""
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(number, forKey: .number)
        try container.encode(obstacleType, forKey: .obstacleType)
        try container.encode(notes, forKey: .notes)
    }
}

enum CameraViewpoint: String, Codable, CaseIterable, Identifiable, Sendable {
    case auto = "Auto-detect"
    case bottom = "Bottom Edge of Map"
    case top = "Top Edge of Map"
    case left = "Left Edge of Map"
    case right = "Right Edge of Map"

    var id: String { rawValue }

    var promptDescription: String? {
        switch self {
        case .auto:
            return nil
        case .bottom:
            return "The camera is filming from the BOTTOM edge of the course map looking UP toward the top edge (left on the map is left in the video)."
        case .top:
            return "The camera is filming from the TOP edge of the course map looking DOWN toward the bottom edge (map left/right are flipped 180° in the video)."
        case .left:
            return "The camera is filming from the LEFT edge of the course map looking RIGHT across the ring."
        case .right:
            return "The camera is filming from the RIGHT edge of the course map looking LEFT across the ring."
        }
    }
}
