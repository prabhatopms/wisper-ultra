import SwiftUI

struct RecordingView: View {
    @EnvironmentObject var appState: AppState
    @State private var showResult = false
    @State private var completedNote: Note?

    var body: some View {
        NavigationStack {
            ZStack {
                Color(.systemGroupedBackground).ignoresSafeArea()

                switch appState.processingState {
                case .idle:
                    idleView
                case .recording:
                    recordingView
                case .done(let note):
                    Color.clear.onAppear {
                        completedNote = note
                        showResult = true
                    }
                case .failed(let msg):
                    errorView(message: msg)
                default:
                    processingView
                }
            }
            .navigationTitle("WisperUltra")
            .navigationBarTitleDisplayMode(.large)
            .sheet(item: $completedNote) { note in
                NoteDetailView(note: note)
                    .onDisappear { appState.resetToIdle() }
            }
            .onAppear {
                if appState.shouldStartRecording {
                    appState.shouldStartRecording = false
                    appState.startRecording()
                }
            }
        }
    }

    // MARK: - Idle

    private var idleView: some View {
        VStack(spacing: 40) {
            Spacer()
            Image(systemName: "waveform.circle")
                .font(.system(size: 80))
                .foregroundStyle(.blue)

            VStack(spacing: 8) {
                Text("Ready to Record")
                    .font(.title2.bold())
                Text("Tap the button below or say\n\"Hey Siri, record a note in WisperUltra\"")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }

            Spacer()
            recordButton
            Spacer()
        }
        .padding()
    }

    // MARK: - Recording

    private var recordingView: some View {
        VStack(spacing: 32) {
            Spacer()

            ZStack {
                ForEach(0..<3, id: \.self) { i in
                    pulseRing(index: i)
                }
                Circle()
                    .fill(Color.red)
                    .frame(width: 120, height: 120)
                    .overlay(
                        Image(systemName: "mic.fill")
                            .font(.system(size: 40))
                            .foregroundStyle(.white)
                    )
            }

            Text(formatDuration(appState.audioRecorder.recordingDuration))
                .font(.system(size: 48, weight: .thin, design: .monospaced))
                .foregroundStyle(.primary)

            Text("Recording... tap to finish")
                .font(.subheadline)
                .foregroundStyle(.secondary)

            Spacer()

            HStack(spacing: 32) {
                Button(role: .destructive) {
                    appState.cancelRecording()
                } label: {
                    Label("Cancel", systemImage: "xmark.circle.fill")
                        .font(.headline)
                        .padding(.horizontal, 24)
                        .padding(.vertical, 14)
                        .background(Color(.systemGray5))
                        .clipShape(Capsule())
                }
                .foregroundStyle(.red)

                Button {
                    Task { await appState.stopAndProcess() }
                } label: {
                    Label("Done", systemImage: "checkmark.circle.fill")
                        .font(.headline)
                        .padding(.horizontal, 32)
                        .padding(.vertical, 14)
                        .background(Color.blue)
                        .clipShape(Capsule())
                }
                .foregroundStyle(.white)
            }
            .padding(.bottom, 40)
        }
        .padding()
    }

    private func pulseRing(index: Int) -> some View {
        let size = 120 + CGFloat(index * 30)
        let opacity = 0.3 - Double(index) * 0.08
        let scale = 1.0 + CGFloat(appState.audioRecorder.metersLevel) * 0.3
        return Circle()
            .stroke(Color.red.opacity(opacity), lineWidth: 2)
            .frame(width: size, height: size)
            .scaleEffect(scale)
            .animation(.easeInOut(duration: 0.1), value: appState.audioRecorder.metersLevel)
    }

    // MARK: - Processing

    private var processingView: some View {
        VStack(spacing: 24) {
            Spacer()
            ProgressView()
                .scaleEffect(2)
                .tint(.blue)

            Text(appState.processingState.label)
                .font(.headline)
                .foregroundStyle(.primary)

            Text("This may take a few seconds...")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            Spacer()
        }
    }

    // MARK: - Error

    private func errorView(message: String) -> some View {
        VStack(spacing: 24) {
            Spacer()
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 60))
                .foregroundStyle(.orange)

            Text("Something went wrong")
                .font(.title3.bold())

            Text(message)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal)

            Button("Try Again") {
                appState.resetToIdle()
            }
            .buttonStyle(.borderedProminent)
            Spacer()
        }
        .padding()
    }

    // MARK: - Record Button

    private var recordButton: some View {
        Button {
            appState.startRecording()
        } label: {
            ZStack {
                Circle()
                    .fill(Color.red)
                    .frame(width: 80, height: 80)
                    .shadow(color: .red.opacity(0.4), radius: 12)

                Image(systemName: "mic.fill")
                    .font(.system(size: 32))
                    .foregroundStyle(.white)
            }
        }
    }

    private func formatDuration(_ duration: TimeInterval) -> String {
        let minutes = Int(duration) / 60
        let seconds = Int(duration) % 60
        return String(format: "%02d:%02d", minutes, seconds)
    }
}
