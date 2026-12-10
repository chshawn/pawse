import Foundation
import SwiftData

@Model
final class ObstacleResult {
    @Attribute(.unique) var id: UUID
    var sequenceNumber: Int
    var obstacleType: String
    var startSec: Double
    var endSec: Double
    var aiStatusRaw: String
    var userOverrideStatusRaw: String?
    var confidenceRaw: String
    var faultDetail: String?
    var handlingNote: String
    var run: AgilityRun?

    init(
        id: UUID = UUID(),
        sequenceNumber: Int,
        obstacleType: String,
        startSec: Double,
        endSec: Double,
        aiStatus: TrafficLightStatus,
        userOverrideStatus: TrafficLightStatus? = nil,
        confidence: ConfidenceLevel,
        faultDetail: String? = nil,
        handlingNote: String
    ) {
        self.id = id
        self.sequenceNumber = sequenceNumber
        self.obstacleType = obstacleType
        self.startSec = startSec
        self.endSec = endSec
        self.aiStatusRaw = aiStatus.rawValue
        self.userOverrideStatusRaw = userOverrideStatus?.rawValue
        self.confidenceRaw = confidence.rawValue
        self.faultDetail = faultDetail
        self.handlingNote = handlingNote
    }

    var aiStatus: TrafficLightStatus {
        TrafficLightStatus(rawValue: aiStatusRaw) ?? .orange
    }

    var userOverrideStatus: TrafficLightStatus? {
        get {
            guard let userOverrideStatusRaw else { return nil }
            return TrafficLightStatus(rawValue: userOverrideStatusRaw)
        }
        set {
            userOverrideStatusRaw = newValue?.rawValue
        }
    }

    var effectiveStatus: TrafficLightStatus {
        userOverrideStatus ?? aiStatus
    }

    var isOverridden: Bool {
        userOverrideStatusRaw != nil
    }

    var confidence: ConfidenceLevel {
        ConfidenceLevel(rawValue: confidenceRaw) ?? .medium
    }

    /// Explicitly sets a human review override. Clears the override flag if matching the AI's original call.
    func setOverride(_ status: TrafficLightStatus) {
        if status == aiStatus {
            userOverrideStatus = nil
        } else {
            userOverrideStatus = status
        }
    }

    func resetOverride() {
        userOverrideStatus = nil
    }

    /// Cycles the traffic-light override locally. If cycling back to the original AI status, clears the override flag.
    func cycleOverride() {
        setOverride(effectiveStatus.next)
    }
}
