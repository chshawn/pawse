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
