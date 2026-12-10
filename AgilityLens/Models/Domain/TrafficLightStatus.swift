import SwiftUI

enum TrafficLightStatus: String, Codable, CaseIterable, Identifiable, Sendable {
    case green
    case orange
    case red

    var id: String { rawValue }

    var label: String {
        switch self {
        case .green: return "Clean"
        case .orange: return "Potential Fault"
        case .red: return "Fault / Off-Course"
        }
    }

    var shortLabel: String {
        switch self {
        case .green: return "Clean"
        case .orange: return "Fault?"
        case .red: return "Miss/E"
        }
    }

    var color: Color {
        switch self {
        case .green: return .green
        case .orange: return .orange
        case .red: return .red
        }
    }

    var systemImage: String {
        switch self {
        case .green: return "checkmark.circle.fill"
        case .orange: return "exclamationmark.triangle.fill"
        case .red: return "xmark.octagon.fill"
        }
    }

    /// Cycles Green -> Orange -> Red -> Green for quick tap-to-override.
    var next: TrafficLightStatus {
        switch self {
        case .green: return .orange
        case .orange: return .red
        case .red: return .green
        }
    }
}

enum ConfidenceLevel: String, Codable, CaseIterable, Sendable {
    case high
    case medium
    case low

    var label: String {
        rawValue.capitalized
    }

    var color: Color {
        switch self {
        case .high: return .secondary
        case .medium: return .orange
        case .low: return .red
        }
    }
}
