import SwiftUI

struct ProjectsView: View {
    @EnvironmentObject var appState: AppState
    @State private var selectedProject: Project?
    @State private var searchText = ""

    var filteredProjects: [Project] {
        let all = appState.projects.sorted { $0.lastUpdated > $1.lastUpdated }
        guard !searchText.isEmpty else { return all }
        return all.filter { $0.name.localizedCaseInsensitiveContains(searchText) }
    }

    var body: some View {
        NavigationStack {
            Group {
                if appState.projects.isEmpty {
                    emptyState
                } else {
                    projectList
                }
            }
            .navigationTitle("Projects")
            .searchable(text: $searchText, prompt: "Search projects")
        }
    }

    private var projectList: some View {
        List {
            ForEach(NoteCategory.allCases) { category in
                let categoryProjects = filteredProjects.filter { $0.category == category }
                if !categoryProjects.isEmpty {
                    Section {
                        ForEach(categoryProjects) { project in
                            NavigationLink(destination: ProjectNotesView(project: project)) {
                                projectRow(project)
                            }
                        }
                    } header: {
                        Label(category.rawValue, systemImage: category.systemImage)
                    }
                }
            }
        }
    }

    private func projectRow(_ project: Project) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text(project.name)
                    .font(.headline)
                HStack(spacing: 4) {
                    Text("\(project.noteCount) note\(project.noteCount == 1 ? "" : "s")")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text("·")
                        .foregroundStyle(.secondary)
                    Text(project.lastUpdated, style: .relative)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            Spacer()
            if project.googleDriveFolderId != nil {
                Image(systemName: "checkmark.icloud.fill")
                    .foregroundStyle(.green)
                    .font(.caption)
            }
        }
        .padding(.vertical, 4)
    }

    private var emptyState: some View {
        ContentUnavailableView(
            "No Projects Yet",
            systemImage: "folder.badge.plus",
            description: Text("Record a voice note and WisperUltra will automatically create a project from it.")
        )
    }
}

struct ProjectNotesView: View {
    let project: Project
    @EnvironmentObject var appState: AppState
    @State private var selectedNote: Note?

    var notes: [Note] {
        appState.notes(for: project.name)
    }

    var body: some View {
        List {
            ForEach(notes) { note in
                Button { selectedNote = note } label: {
                    noteRow(note)
                }
                .buttonStyle(.plain)
            }
            .onDelete { indexSet in
                indexSet.forEach { i in
                    appState.deleteNote(notes[i])
                }
            }
        }
        .navigationTitle(project.name)
        .navigationBarTitleDisplayMode(.large)
        .overlay {
            if notes.isEmpty {
                ContentUnavailableView("No Notes", systemImage: "doc.text", description: Text("Notes for this project will appear here."))
            }
        }
        .sheet(item: $selectedNote) { note in
            NoteDetailView(note: note)
        }
    }

    private func noteRow(_ note: Note) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(note.displayDate)
                    .font(.caption.bold())
                    .foregroundStyle(.secondary)
                Spacer()
                Label(note.durationString, systemImage: "mic")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                if note.isSynced {
                    Image(systemName: "checkmark.icloud.fill")
                        .foregroundStyle(.green)
                        .font(.caption)
                }
            }
            Text(note.enhanced)
                .font(.subheadline)
                .lineLimit(3)
                .foregroundStyle(.primary)
        }
        .padding(.vertical, 6)
    }
}
