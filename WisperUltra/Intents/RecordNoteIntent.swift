import AppIntents
import SwiftUI

// Siri can trigger this via:
// "Hey Siri, record a note in WisperUltra"
// "Hey Siri, WisperUltra note"
// "Hey Siri, new note in WisperUltra"
struct RecordNoteIntent: AppIntent {
    static var title: LocalizedStringResource = "Record a Voice Note"
    static var description = IntentDescription(
        "Open WisperUltra and start recording a voice note. The note will be transcribed, enhanced with AI, and saved to Google Drive."
    )

    static var openAppWhenRun: Bool = true

    @MainActor
    func perform() async throws -> some IntentResult {
        NotificationCenter.default.post(name: .startRecordingFromIntent, object: nil)
        return .result()
    }
}

struct WisperUltraShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: RecordNoteIntent(),
            phrases: [
                "Record a note in \(.applicationName)",
                "New note in \(.applicationName)",
                "\(.applicationName) note",
                "Start \(.applicationName)"
            ],
            shortTitle: "Record Note",
            systemImageName: "mic.fill"
        )
    }
}

extension Notification.Name {
    static let startRecordingFromIntent = Notification.Name("com.wisperultra.startRecordingFromIntent")
}
