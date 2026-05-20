import SwiftUI

struct NoteDetailView: View {
    let note: Note
    @Environment(\.dismiss) private var dismiss
    @State private var selectedTab = 1
    @State private var copiedTab: Int? = nil

    private let tabs = [
        (0, "Original", "doc.text"),
        (1, "Enhanced", "sparkles"),
        (2, "Claude Prompt", "terminal")
    ]

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                headerBanner
                tabPicker
                tabContent
            }
            .navigationTitle(note.project)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }

    private var headerBanner: some View {
        HStack {
            Label(note.category.rawValue, systemImage: note.category.systemImage)
                .font(.caption.bold())
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
                .background(note.category == .work ? Color.blue.opacity(0.12) : Color.green.opacity(0.12))
                .foregroundStyle(note.category == .work ? .blue : .green)
                .clipShape(Capsule())

            Spacer()

            Text(note.displayDate)
                .font(.caption)
                .foregroundStyle(.secondary)

            Image(systemName: note.isSynced ? "checkmark.icloud.fill" : "icloud.slash")
                .foregroundStyle(note.isSynced ? .green : .secondary)
                .font(.caption)
        }
        .padding(.horizontal)
        .padding(.vertical, 10)
        .background(Color(.secondarySystemGroupedBackground))
    }

    private var tabPicker: some View {
        Picker("Version", selection: $selectedTab) {
            ForEach(tabs, id: \.0) { tab in
                Label(tab.1, systemImage: tab.2).tag(tab.0)
            }
        }
        .pickerStyle(.segmented)
        .padding()
    }

    private var tabContent: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                let content = contentForTab(selectedTab)

                HStack {
                    Spacer()
                    Button {
                        UIPasteboard.general.string = content
                        copiedTab = selectedTab
                        DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
                            copiedTab = nil
                        }
                    } label: {
                        Label(
                            copiedTab == selectedTab ? "Copied!" : "Copy",
                            systemImage: copiedTab == selectedTab ? "checkmark" : "doc.on.doc"
                        )
                        .font(.subheadline)
                        .foregroundStyle(copiedTab == selectedTab ? .green : .blue)
                    }
                    .animation(.easeInOut(duration: 0.2), value: copiedTab)
                }

                Text(content)
                    .font(.body)
                    .textSelection(.enabled)
                    .padding()
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color(.secondarySystemGroupedBackground))
                    .clipShape(RoundedRectangle(cornerRadius: 12))

                if selectedTab == 2 {
                    claudePromptTip
                }
            }
            .padding()
        }
        .background(Color(.systemGroupedBackground))
    }

    private var claudePromptTip: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "info.circle.fill")
                .foregroundStyle(.blue)
            Text("Copy this prompt and paste it directly into Claude Code.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding()
        .background(Color.blue.opacity(0.07))
        .clipShape(RoundedRectangle(cornerRadius: 10))
    }

    private func contentForTab(_ tab: Int) -> String {
        switch tab {
        case 0: return note.original
        case 1: return note.enhanced
        case 2: return note.claudePrompt
        default: return ""
        }
    }
}
