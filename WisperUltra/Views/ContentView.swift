import SwiftUI

struct ContentView: View {
    @EnvironmentObject var appState: AppState

    var body: some View {
        TabView(selection: $appState.selectedTab) {
            RecordingView()
                .tabItem {
                    Label("Record", systemImage: "mic.fill")
                }
                .tag(0)

            ProjectsView()
                .tabItem {
                    Label("Projects", systemImage: "folder.fill")
                }
                .tag(1)

            AllNotesView()
                .tabItem {
                    Label("All Notes", systemImage: "doc.text.fill")
                }
                .tag(2)

            SettingsView()
                .tabItem {
                    Label("Settings", systemImage: "gear")
                }
                .tag(3)
        }
    }
}

struct AllNotesView: View {
    @EnvironmentObject var appState: AppState
    @State private var selectedNote: Note?
    @State private var searchText = ""

    var filteredNotes: [Note] {
        guard !searchText.isEmpty else { return appState.notes }
        return appState.notes.filter {
            $0.project.localizedCaseInsensitiveContains(searchText) ||
            $0.enhanced.localizedCaseInsensitiveContains(searchText) ||
            $0.original.localizedCaseInsensitiveContains(searchText)
        }
    }

    var body: some View {
        NavigationStack {
            Group {
                if appState.notes.isEmpty {
                    ContentUnavailableView(
                        "No Notes Yet",
                        systemImage: "mic.badge.plus",
                        description: Text("Your recorded notes will appear here.")
                    )
                } else {
                    noteList
                }
            }
            .navigationTitle("All Notes")
            .searchable(text: $searchText, prompt: "Search notes")
            .sheet(item: $selectedNote) { note in
                NoteDetailView(note: note)
            }
        }
    }

    private var noteList: some View {
        List {
            ForEach(filteredNotes) { note in
                Button { selectedNote = note } label: {
                    noteRow(note)
                }
                .buttonStyle(.plain)
            }
            .onDelete { indexSet in
                indexSet.forEach { i in
                    appState.deleteNote(filteredNotes[i])
                }
            }
        }
    }

    private func noteRow(_ note: Note) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Label(note.project, systemImage: note.category.systemImage)
                    .font(.caption.bold())
                    .foregroundStyle(note.category == .work ? .blue : .green)
                Spacer()
                Text(note.displayDate)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Text(note.enhanced)
                .font(.subheadline)
                .lineLimit(2)
                .foregroundStyle(.primary)
            HStack {
                Label(note.durationString, systemImage: "mic")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
                if note.isSynced {
                    Image(systemName: "checkmark.icloud.fill")
                        .foregroundStyle(.green)
                        .font(.caption)
                }
            }
        }
        .padding(.vertical, 4)
    }
}
