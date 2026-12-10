import Foundation

enum GeminiModelOption: String, Codable, CaseIterable, Identifiable, Sendable {
    case gemini4Neon = "gemini-4-neon"
    case gemini4Carbon = "gemini-4-carbon"
    case gemini4Hydrogen = "gemini-4-hydrogen"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .gemini4Neon: return "Gemini 4 Neon (Default)"
        case .gemini4Carbon: return "Gemini 4 Carbon"
        case .gemini4Hydrogen: return "Gemini 4 Hydrogen"
        }
    }

    var subtitle: String {
        switch self {
        case .gemini4Neon: return "Balanced speed & video reasoning"
        case .gemini4Carbon: return "Deep analysis & nuanced handling critique"
        case .gemini4Hydrogen: return "Fastest turnaround"
        }
    }
}

enum DogHeightClass: String, Codable, CaseIterable, Identifiable, Sendable {
    case small = "Small (8\"-12\" / S)"
    case medium = "Medium (16\" / M)"
    case intermediate = "Intermediate (20\" / I)"
    case large = "Large (20\"-24\" / L)"

    var id: String { rawValue }
}

enum DogSpeedProfile: String, Codable, CaseIterable, Identifiable, Sendable {
    case steady = "Steady / Deliberate"
    case moderate = "Moderate / Balanced"
    case fast = "Fast / High-Drive"
    case veryFast = "Very Fast / Wide-Striding"

    var id: String { rawValue }
}

enum ContactCriteria: String, Codable, CaseIterable, Identifiable, Sendable {
    case twoOnTwoOff = "2o2o (Two-on, Two-off)"
    case runningContacts = "Running Contacts"
    case noseTouch = "Nose Touch / Four-on-the-Floor"
    case stopContact = "Stopped Contact (General)"

    var id: String { rawValue }
}

enum HandlingSystem: String, Codable, CaseIterable, Identifiable, Sendable {
    case oneMindDogs = "OneMind Dogs (OMD)"
    case handling360 = "Handling360 (H360)"
    case fciClassic = "FCI / European Classic"
    case custom = "Custom / Hybrid"

    var id: String { rawValue }
}

enum AgilityRuleset: String, Codable, CaseIterable, Identifiable, Sendable {
    case fci = "FCI"
    case akc = "AKC"
    case uki = "UKI"
    case usdaa = "USDAA"
    case general = "General"

    var id: String { rawValue }
}

struct HandlerProfile: Codable, Equatable, Sendable {
    var selectedModel: GeminiModelOption = .gemini4Neon
    var videoFPS: Double = 5.0
    var dogName: String = "Kip"
    var dogHeightClass: DogHeightClass = .large
    var dogSpeedProfile: DogSpeedProfile = .fast
    var contactCriteria: ContactCriteria = .runningContacts
    var handlingSystem: HandlingSystem = .oneMindDogs
    var customHandlingNotes: String = ""
    var ruleset: AgilityRuleset = .fci

    var summarySnapshot: String {
        "\(ruleset.rawValue) • \(dogHeightClass.rawValue.components(separatedBy: " ").first ?? "") • \(contactCriteria.rawValue)"
    }

    private static let storageKey = "agilitylens.handlerProfile.v1"

    static func load() -> HandlerProfile {
        guard let data = UserDefaults.standard.data(forKey: storageKey),
              let decoded = try? JSONDecoder().decode(HandlerProfile.self, from: data) else {
            return HandlerProfile()
        }
        return decoded
    }

    func save() {
        if let data = try? JSONEncoder().encode(self) {
            UserDefaults.standard.set(data, forKey: Self.storageKey)
        }
    }
}
