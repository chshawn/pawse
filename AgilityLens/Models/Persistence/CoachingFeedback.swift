import Foundation
import SwiftData

@Model
final class CoachingFeedback {
    @Attribute(.unique) var id: UUID
    var crossMechanics: String
    var cueTimingAndAudio: String
    var courseLineEfficiency: String
    var strengthsData: Data
    var topImprovementsData: Data
    var run: AgilityRun?

    init(
        id: UUID = UUID(),
        crossMechanics: String,
        cueTimingAndAudio: String,
        courseLineEfficiency: String,
        strengths: [TimestampedPoint],
        topImprovements: [TimestampedPoint]
    ) {
        self.id = id
        self.crossMechanics = crossMechanics
        self.cueTimingAndAudio = cueTimingAndAudio
        self.courseLineEfficiency = courseLineEfficiency
        self.strengthsData = (try? JSONEncoder().encode(strengths)) ?? Data()
        self.topImprovementsData = (try? JSONEncoder().encode(topImprovements)) ?? Data()
    }

    var strengths: [TimestampedPoint] {
        (try? JSONDecoder().decode([TimestampedPoint].self, from: strengthsData)) ?? []
    }

    var topImprovements: [TimestampedPoint] {
        (try? JSONDecoder().decode([TimestampedPoint].self, from: topImprovementsData)) ?? []
    }
}
