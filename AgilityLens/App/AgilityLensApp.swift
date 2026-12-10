import AVFoundation
import SwiftData
import SwiftUI

@main
struct AgilityLensApp: App {
    init() {
        configureAudioSession()
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
        }
        .modelContainer(for: [
            AgilityRun.self,
            ObstacleResult.self,
            CoachingFeedback.self
        ])
    }

    private func configureAudioSession() {
        // Ensure bar drops and verbal cues play aloud even when the hardware mute switch is enabled.
        do {
            try AVAudioSession.sharedInstance().setCategory(.playback, mode: .moviePlayback)
            try AVAudioSession.sharedInstance().setActive(true)
        } catch {
            // Non-fatal on Simulator or if audio hardware is unavailable.
        }
    }
}
