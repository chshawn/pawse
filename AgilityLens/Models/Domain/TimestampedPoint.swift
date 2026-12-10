import Foundation

struct TimestampedPoint: Codable, Identifiable, Hashable, Sendable {
    var id: String { "\(title)-\(timestampSec)" }
    let title: String
    let detail: String
    let timestampSec: Double

    enum CodingKeys: String, CodingKey {
        case title
        case detail
        case timestampSec
    }
}

enum TimeFormatting {
    static func formatSeconds(_ seconds: Double) -> String {
        let clamped = max(0, seconds)
        let mins = Int(clamped) / 60
        let secs = clamped.truncatingRemainder(dividingBy: 60)
        if mins > 0 {
            return String(format: "%d:%04.1f", mins, secs)
        } else {
            return String(format: "%.1fs", secs)
        }
    }

    static func formatPlayerTime(_ seconds: Double) -> String {
        let clamped = max(0, seconds)
        let mins = Int(clamped) / 60
        let secs = Int(clamped) % 60
        let hundredths = Int((clamped - floor(clamped)) * 100)
        return String(format: "%02d:%02d.%02d", mins, secs, hundredths)
    }
}
