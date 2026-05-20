import Foundation

struct Note: Identifiable, Codable, Hashable {
    let id: UUID
    let timestamp: Date
    let project: String
    let category: NoteCategory
    let original: String
    let enhanced: String
    let claudePrompt: String
    let audioDurationSeconds: TimeInterval
    var googleDriveFolderId: String?
    var isSynced: Bool

    init(
        id: UUID = UUID(),
        timestamp: Date = Date(),
        project: String,
        category: NoteCategory,
        original: String,
        enhanced: String,
        claudePrompt: String,
        audioDurationSeconds: TimeInterval,
        googleDriveFolderId: String? = nil,
        isSynced: Bool = false
    ) {
        self.id = id
        self.timestamp = timestamp
        self.project = project
        self.category = category
        self.original = original
        self.enhanced = enhanced
        self.claudePrompt = claudePrompt
        self.audioDurationSeconds = audioDurationSeconds
        self.googleDriveFolderId = googleDriveFolderId
        self.isSynced = isSynced
    }
}

enum NoteCategory: String, Codable, CaseIterable, Identifiable {
    case work = "Work"
    case personal = "Personal"

    var id: String { rawValue }

    var systemImage: String {
        switch self {
        case .work: return "briefcase.fill"
        case .personal: return "person.fill"
        }
    }
}

extension Note {
    var folderName: String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd_HH-mm-ss"
        return formatter.string(from: timestamp)
    }

    var displayDate: String {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .short
        return formatter.string(from: timestamp)
    }

    var durationString: String {
        let minutes = Int(audioDurationSeconds) / 60
        let seconds = Int(audioDurationSeconds) % 60
        return minutes > 0 ? "\(minutes)m \(seconds)s" : "\(seconds)s"
    }
}
