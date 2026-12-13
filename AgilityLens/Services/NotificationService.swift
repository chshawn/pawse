import Foundation
import UserNotifications

enum NotificationService {
    static func requestPermissionIfNeeded() async {
        let center = UNUserNotificationCenter.current()
        let settings = await center.notificationSettings()
        guard settings.authorizationStatus == .notDetermined else { return }
        _ = try? await center.requestAuthorization(options: [.alert, .sound, .badge])
    }

    static func notifyAnalysisComplete(runTitle: String, greenCount: Int, orangeCount: Int, redCount: Int) {
        let content = UNMutableNotificationContent()
        content.title = "Pawse Analysis Ready"
        content.body = "\(runTitle) — \(greenCount) Clean, \(orangeCount) Fault?, \(redCount) Miss. Tap to review."
        content.sound = .default

        let request = UNNotificationRequest(
            identifier: "pawse-analysis-\(UUID().uuidString)",
            content: content,
            trigger: nil
        )
        UNUserNotificationCenter.current().add(request)
    }

    static func notifyAnalysisFailed(runTitle: String, reason: String) {
        let content = UNMutableNotificationContent()
        content.title = "Pawse Analysis Failed"
        content.body = "\(runTitle): \(reason)"
        content.sound = .default

        let request = UNNotificationRequest(
            identifier: "pawse-analysis-err-\(UUID().uuidString)",
            content: content,
            trigger: nil
        )
        UNUserNotificationCenter.current().add(request)
    }
}
