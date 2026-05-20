import Foundation

struct Project: Identifiable, Codable, Hashable {
    let id: UUID
    var name: String
    var category: NoteCategory
    var googleDriveFolderId: String?
    var noteCount: Int
    var lastUpdated: Date

    init(
        id: UUID = UUID(),
        name: String,
        category: NoteCategory = .work,
        googleDriveFolderId: String? = nil,
        noteCount: Int = 0,
        lastUpdated: Date = Date()
    ) {
        self.id = id
        self.name = name
        self.category = category
        self.googleDriveFolderId = googleDriveFolderId
        self.noteCount = noteCount
        self.lastUpdated = lastUpdated
    }
}

extension Project {
    static let general = Project(name: "General", category: .personal)
}
