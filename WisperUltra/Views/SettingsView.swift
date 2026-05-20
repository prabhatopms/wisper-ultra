import SwiftUI

struct SettingsView: View {
    @EnvironmentObject var appState: AppState
    @Environment(\.openURL) private var openURL

    @State private var openAIKey = KeychainHelper.load(key: "openai_api_key") ?? ""
    @State private var geminiKey = KeychainHelper.load(key: "gemini_api_key") ?? ""
    @State private var googleClientId = KeychainHelper.load(key: "google_client_id") ?? ""
    @State private var showSaved = false
    @State private var driveError: String?

    var body: some View {
        NavigationStack {
            Form {
                apiKeysSection
                googleDriveSection
                siriSection
                aboutSection
            }
            .navigationTitle("Settings")
        }
    }

    // MARK: - API Keys

    private var apiKeysSection: some View {
        Section {
            SecureEntryRow(
                label: "OpenAI API Key",
                placeholder: "sk-...",
                value: $openAIKey,
                icon: "waveform",
                iconColor: .green
            )
            SecureEntryRow(
                label: "Gemini API Key",
                placeholder: "AIza...",
                value: $geminiKey,
                icon: "sparkle",
                iconColor: .blue
            )

            Button {
                saveAPIKeys()
            } label: {
                HStack {
                    Spacer()
                    Label(showSaved ? "Saved!" : "Save API Keys", systemImage: showSaved ? "checkmark" : "square.and.arrow.down")
                        .foregroundStyle(showSaved ? .green : .blue)
                        .bold()
                    Spacer()
                }
            }
        } header: {
            Text("API Keys")
        } footer: {
            Text("OpenAI key for Whisper transcription (platform.openai.com). Gemini key for enhancement (aistudio.google.com). Both stored in the iOS Keychain.")
        }
    }

    // MARK: - Google Drive

    private var googleDriveSection: some View {
        Section {
            SecureEntryRow(
                label: "Google Client ID",
                placeholder: "xxxx.apps.googleusercontent.com",
                value: $googleClientId,
                icon: "g.circle.fill",
                iconColor: .blue
            )

            if appState.driveService.isAuthenticated {
                HStack {
                    Image(systemName: "checkmark.icloud.fill")
                        .foregroundStyle(.green)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Connected to Google Drive")
                            .font(.subheadline)
                        if let email = appState.driveService.userEmail {
                            Text(email)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    Spacer()
                    Button("Sign Out") {
                        appState.driveService.signOut()
                    }
                    .foregroundStyle(.red)
                    .font(.subheadline)
                }
            } else {
                Button {
                    saveGoogleClientId()
                    connectToDrive()
                } label: {
                    HStack {
                        Image(systemName: "g.circle.fill")
                            .foregroundStyle(.blue)
                        Text("Connect Google Drive")
                            .bold()
                    }
                }
            }

            if let error = driveError {
                Text(error)
                    .font(.caption)
                    .foregroundStyle(.red)
            }
        } header: {
            Text("Google Drive")
        } footer: {
            Text("Notes are saved to WisperUltra/ in your Google Drive, organized by category and project.")
        }
    }

    // MARK: - Siri

    private var siriSection: some View {
        Section {
            HStack {
                Image(systemName: "waveform")
                    .foregroundStyle(.purple)
                    .frame(width: 30)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Siri Shortcut")
                        .font(.subheadline.bold())
                    Text("\"Hey Siri, record a note in WisperUltra\"")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(.vertical, 4)

            Text("This shortcut is registered automatically. You can customize it in Settings > Siri & Search > WisperUltra.")
                .font(.caption)
                .foregroundStyle(.secondary)
        } header: {
            Text("Siri")
        }
    }

    // MARK: - About

    private var aboutSection: some View {
        Section("About") {
            LabeledContent("Version", value: "1.0.0")
            LabeledContent("Transcription", value: "OpenAI Whisper")
            LabeledContent("Enhancement", value: "Gemini 2.0 Flash")
            LabeledContent("Storage", value: "Google Drive")
        }
    }

    // MARK: - Actions

    private func saveAPIKeys() {
        KeychainHelper.save(key: "openai_api_key", value: openAIKey)
        KeychainHelper.save(key: "gemini_api_key", value: geminiKey)
        appState.refreshServices()
        showSaved = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) { showSaved = false }
    }

    private func saveGoogleClientId() {
        KeychainHelper.save(key: "google_client_id", value: googleClientId)
    }

    private func connectToDrive() {
        Task {
            do {
                guard let scene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
                      let window = scene.windows.first else { return }
                try await appState.driveService.authenticate(presentingAnchor: window)
                driveError = nil
            } catch {
                driveError = error.localizedDescription
            }
        }
    }
}

struct SecureEntryRow: View {
    let label: String
    let placeholder: String
    @Binding var value: String
    let icon: String
    let iconColor: Color
    @State private var isVisible = false

    var body: some View {
        HStack {
            Image(systemName: icon)
                .foregroundStyle(iconColor)
                .frame(width: 30)
            if isVisible {
                TextField(placeholder, text: $value)
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.never)
            } else {
                SecureField(label, text: $value, prompt: Text(placeholder))
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.never)
            }
            Button {
                isVisible.toggle()
            } label: {
                Image(systemName: isVisible ? "eye.slash" : "eye")
                    .foregroundStyle(.secondary)
            }
            .buttonStyle(.plain)
        }
    }
}
