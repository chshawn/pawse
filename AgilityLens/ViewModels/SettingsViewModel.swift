import Foundation
import Observation

@Observable
@MainActor
final class SettingsViewModel {
    var profile: HandlerProfile
    var apiKeyInput: String
    var hasStoredAPIKey: Bool
    var saveBannerMessage: String?
    var errorMessage: String?

    init() {
        self.profile = HandlerProfile.load()
        let stored = KeychainService.loadGeminiAPIKey()
        self.apiKeyInput = stored ?? ""
        self.hasStoredAPIKey = (stored != nil)
    }

    func saveProfile() {
        profile.save()
    }

    func saveAPIKey() {
        errorMessage = nil
        do {
            try KeychainService.saveGeminiAPIKey(apiKeyInput)
            let stored = KeychainService.loadGeminiAPIKey()
            hasStoredAPIKey = (stored != nil)
            saveBannerMessage = hasStoredAPIKey ? "API key saved securely to Keychain." : "API key removed from Keychain."
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func clearAPIKey() {
        apiKeyInput = ""
        saveAPIKey()
    }
}
