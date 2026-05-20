import Foundation

struct ProcessingResult: Codable {
    let original: String
    let enhanced: String
    let claudePrompt: String
    let project: String
    let category: NoteCategory
}

enum ProcessingState: Equatable {
    case idle
    case recording
    case transcribing
    case enhancing
    case uploading
    case done(Note)
    case failed(String)

    var label: String {
        switch self {
        case .idle: return "Ready"
        case .recording: return "Recording..."
        case .transcribing: return "Transcribing with Whisper..."
        case .enhancing: return "Enhancing with Gemini..."
        case .uploading: return "Saving to Google Drive..."
        case .done: return "Saved"
        case .failed(let msg): return "Error: \(msg)"
        }
    }

    static func == (lhs: ProcessingState, rhs: ProcessingState) -> Bool {
        switch (lhs, rhs) {
        case (.idle, .idle), (.recording, .recording), (.transcribing, .transcribing),
             (.enhancing, .enhancing), (.uploading, .uploading): return true
        case (.done(let a), .done(let b)): return a.id == b.id
        case (.failed(let a), .failed(let b)): return a == b
        default: return false
        }
    }
}
