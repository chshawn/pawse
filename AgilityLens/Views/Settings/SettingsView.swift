import SwiftUI

struct SettingsView: View {
    @State private var viewModel = SettingsViewModel()
    @State private var showKeyText = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack {
                        Group {
                            if showKeyText {
                                TextField("Paste Gemini API Key", text: $viewModel.apiKeyInput)
                            } else {
                                SecureField("Paste Gemini API Key", text: $viewModel.apiKeyInput)
                            }
                        }
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .font(.callout.monospaced())

                        Button {
                            showKeyText.toggle()
                        } label: {
                            Image(systemName: showKeyText ? "eye.slash" : "eye")
                                .foregroundStyle(.secondary)
                        }
                        .buttonStyle(.plain)
                    }

                    HStack {
                        Button("Save to Keychain") {
                            viewModel.saveAPIKey()
                        }
                        .buttonStyle(.borderedProminent)
                        .controlSize(.small)

                        if viewModel.hasStoredAPIKey {
                            Spacer()
                            Button("Remove", role: .destructive) {
                                viewModel.clearAPIKey()
                            }
                            .controlSize(.small)
                        }
                    }

                    if let banner = viewModel.saveBannerMessage {
                        Label(banner, systemImage: "checkmark.shield.fill")
                            .font(.caption)
                            .foregroundStyle(.green)
                    }
                    if let error = viewModel.errorMessage {
                        Label(error, systemImage: "exclamationmark.triangle.fill")
                            .font(.caption)
                            .foregroundStyle(.red)
                    }
                } header: {
                    Text("Gemini API Key")
                } footer: {
                    Text("Stored securely in your device Keychain. Required for live course map and video analysis (not needed for Sample Mock Mode).")
                }

                Section {
                    Picker("Model", selection: $viewModel.profile.selectedModel) {
                        ForEach(GeminiModelOption.allCases) { option in
                            VStack(alignment: .leading) {
                                Text(option.displayName)
                                Text(option.subtitle)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            .tag(option)
                        }
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text("Video Sampling Rate")
                            Spacer()
                            Text("\(Int(viewModel.profile.videoFPS)) FPS")
                                .font(.headline.monospacedDigit())
                                .foregroundStyle(.tint)
                        }
                        Slider(value: $viewModel.profile.videoFPS, in: 2...6, step: 1)
                        Text("Higher FPS improves bar-drop & contact-zone detection at higher token cost.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 2)
                } header: {
                    Text("Analysis Engine")
                }

                Section {
                    TextField("Dog Name", text: $viewModel.profile.dogName)

                    Picker("Height Class", selection: $viewModel.profile.dogHeightClass) {
                        ForEach(DogHeightClass.allCases) { heightClass in
                            Text(heightClass.rawValue).tag(heightClass)
                        }
                    }

                    Picker("Speed Profile", selection: $viewModel.profile.dogSpeedProfile) {
                        ForEach(DogSpeedProfile.allCases) { speed in
                            Text(speed.rawValue).tag(speed)
                        }
                    }

                    Picker("Contact Criteria", selection: $viewModel.profile.contactCriteria) {
                        ForEach(ContactCriteria.allCases) { contact in
                            Text(contact.rawValue).tag(contact)
                        }
                    }

                    Picker("Handling System", selection: $viewModel.profile.handlingSystem) {
                        ForEach(HandlingSystem.allCases) { system in
                            Text(system.rawValue).tag(system)
                        }
                    }

                    Picker("Organization Ruleset", selection: $viewModel.profile.ruleset) {
                        ForEach(AgilityRuleset.allCases) { ruleset in
                            Text(ruleset.rawValue).tag(ruleset)
                        }
                    }

                    VStack(alignment: .leading, spacing: 4) {
                        Text("Custom Handling Notes")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        TextField(
                            "e.g. Verbal 'dig' for tight wraps, 'go' for extension...",
                            text: $viewModel.profile.customHandlingNotes,
                            axis: .vertical
                        )
                        .lineLimit(2...4)
                    }
                } header: {
                    Text("Handler & Dog Profile")
                } footer: {
                    Text("These preferences are injected into every Gemini analysis prompt so scoring and handling feedback match your criteria.")
                }
            }
            .navigationTitle("Settings")
            .onChange(of: viewModel.profile) { _, _ in
                viewModel.saveProfile()
            }
        }
    }
}
