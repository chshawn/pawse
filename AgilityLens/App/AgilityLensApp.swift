import AVFoundation
import SwiftData
import SwiftUI
import UIKit

final class PawseAppDelegate: NSObject, UIApplicationDelegate {
    func application(
        _ application: UIApplication,
        handleEventsForBackgroundURLSession identifier: String,
        completionHandler: @escaping () -> Void
    ) {
        if identifier == BackgroundURLSessionManager.sessionIdentifier {
            BackgroundURLSessionManager.shared.registerSystemCompletionHandler(completionHandler)
        } else {
            completionHandler()
        }
    }
}

@main
struct AgilityLensApp: App {
    @UIApplicationDelegateAdaptor(PawseAppDelegate.self) private var appDelegate
    @State private var analysisManager = ActiveAnalysisManager()

    init() {
        configureAudioSession()
        // Ensure background URLSession is initialized early so iOS can reattach background transfers.
        _ = BackgroundURLSessionManager.shared
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(analysisManager)
        }
        .modelContainer(for: [
            AgilityRun.self,
            ObstacleResult.self,
            CoachingFeedback.self,
            SavedCourse.self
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
