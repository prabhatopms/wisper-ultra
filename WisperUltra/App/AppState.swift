import Combine
import Foundation
import SwiftUI

@MainActor
final class AppState: ObservableObject {
    @Published var notes: [Note] = []
    @Published var projects: [Project] = []
    @Published var processingState: ProcessingState = .idle
    @Published var selectedTab: Int = 0
    @Published var shouldStartRecording = false

    let audioRecorder = AudioRecorderService()
    let driveService: GoogleDriveService
    private var whisperService: WhisperService?
    private var geminiService: GeminiService?

    private var cancellables = Set<AnyCancellable>()
    private let notesKey = "wisperultra_notes"
    private let projectsKey = "wisperultra_projects"

    init() {
        let openAIKey = KeychainHelper.load(key: "openai_api_key") ?? ""
        let geminiKey = KeychainHelper.load(key: "gemini_api_key") ?? ""
        let googleClientId = KeychainHelper.load(key: "google_client_id") ?? ""

        whisperService = openAIKey.isEmpty ? nil : WhisperService(apiKey: openAIKey)
        geminiService = geminiKey.isEmpty ? nil : GeminiService(apiKey: geminiKey)
        driveService = GoogleDriveService(clientId: googleClientId)

        loadLocalData()
        observeSiriIntent()
    }

    func refreshServices() {
        let openAIKey = KeychainHelper.load(key: "openai_api_key") ?? ""
        let geminiKey = KeychainHelper.load(key: "gemini_api_key") ?? ""
        whisperService = openAIKey.isEmpty ? nil : WhisperService(apiKey: openAIKey)
        geminiService = geminiKey.isEmpty ? nil : GeminiService(apiKey: geminiKey)
    }

    // MARK: - Recording Pipeline

    func startRecording() {
        guard processingState == .idle else { return }
        do {
            try audioRecorder.startRecording()
            processingState = .recording
        } catch {
            processingState = .failed(error.localizedDescription)
        }
    }

    func stopAndProcess() async {
        guard let audioURL = audioRecorder.stopRecording() else {
            processingState = .failed("No audio recorded")
            return
        }
        let duration = audioRecorder.recordingDuration

        guard let whisper = whisperService else {
            processingState = .failed("OpenAI API key not configured. Add it in Settings.")
            return
        }
        guard let gemini = geminiService else {
            processingState = .failed("Gemini API key not configured. Add it in Settings.")
            return
        }

        processingState = .transcribing
        do {
            let transcript = try await whisper.transcribe(audioURL: audioURL)

            processingState = .enhancing
            let result = try await gemini.enhance(transcript: transcript)

            var note = Note(
                project: result.project,
                category: result.category,
                original: result.original,
                enhanced: result.enhanced,
                claudePrompt: result.claudePrompt,
                audioDurationSeconds: duration
            )

            if driveService.isAuthenticated {
                processingState = .uploading
                let folderId = try await driveService.saveNote(note)
                note = Note(
                    id: note.id,
                    timestamp: note.timestamp,
                    project: note.project,
                    category: note.category,
                    original: note.original,
                    enhanced: note.enhanced,
                    claudePrompt: note.claudePrompt,
                    audioDurationSeconds: note.audioDurationSeconds,
                    googleDriveFolderId: folderId,
                    isSynced: true
                )
            }

            saveNote(note)
            processingState = .done(note)
        } catch {
            processingState = .failed(error.localizedDescription)
        }
    }

    func cancelRecording() {
        audioRecorder.cancelRecording()
        processingState = .idle
    }

    func resetToIdle() {
        processingState = .idle
    }

    // MARK: - Local Persistence

    private func saveNote(_ note: Note) {
        notes.insert(note, at: 0)
        upsertProject(name: note.project, category: note.category)
        persistNotes()
    }

    private func upsertProject(name: String, category: NoteCategory) {
        if let index = projects.firstIndex(where: { $0.name == name }) {
            projects[index].noteCount += 1
            projects[index].lastUpdated = Date()
        } else {
            projects.append(Project(name: name, category: category, noteCount: 1))
        }
        persistProjects()
    }

    func deleteNote(_ note: Note) {
        notes.removeAll { $0.id == note.id }
        persistNotes()
    }

    private func persistNotes() {
        if let data = try? JSONEncoder().encode(notes) {
            UserDefaults.standard.set(data, forKey: notesKey)
        }
    }

    private func persistProjects() {
        if let data = try? JSONEncoder().encode(projects) {
            UserDefaults.standard.set(data, forKey: projectsKey)
        }
    }

    private func loadLocalData() {
        if let data = UserDefaults.standard.data(forKey: notesKey),
           let decoded = try? JSONDecoder().decode([Note].self, from: data) {
            notes = decoded
        }
        if let data = UserDefaults.standard.data(forKey: projectsKey),
           let decoded = try? JSONDecoder().decode([Project].self, from: data) {
            projects = decoded
        }
    }

    // MARK: - Siri Intent Observer

    private func observeSiriIntent() {
        NotificationCenter.default.publisher(for: .startRecordingFromIntent)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                self?.shouldStartRecording = true
                self?.selectedTab = 0
            }
            .store(in: &cancellables)
    }

    // MARK: - Notes by Project

    func notes(for project: String) -> [Note] {
        notes.filter { $0.project == project }
    }
}
