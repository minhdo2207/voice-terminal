import SwiftUI
import SwiftData

struct RecordView: View {
    @Environment(\.modelContext) private var modelContext
    @State private var recorder = AudioRecorder()
    @State private var showError = false
    @State private var errorMessage = ""
    @State private var hasPermission = false
    @State private var navigateToMeeting: Meeting?

    var body: some View {
        NavigationStack {
            VStack(spacing: 40) {
                Spacer()

                // Timer
                Text(formatTime(recorder.recordingTime))
                    .font(.system(size: 56, weight: .light, design: .monospaced))
                    .foregroundStyle(recorder.isRecording ? .red : .primary)

                // Audio level indicator
                HStack(spacing: 3) {
                    ForEach(0..<20, id: \.self) { i in
                        RoundedRectangle(cornerRadius: 2)
                            .fill(barColor(for: i))
                            .frame(width: 8, height: barHeight(for: i))
                    }
                }
                .frame(height: 60)
                .animation(.easeOut(duration: 0.1), value: recorder.audioLevel)

                Spacer()

                // Record button
                Button {
                    if recorder.isRecording {
                        stopRecording()
                    } else {
                        startRecording()
                    }
                } label: {
                    ZStack {
                        Circle()
                            .fill(recorder.isRecording ? .red.opacity(0.2) : .red.opacity(0.1))
                            .frame(width: 100, height: 100)

                        Circle()
                            .fill(recorder.isRecording ? .red : .red.opacity(0.8))
                            .frame(width: recorder.isRecording ? 40 : 70, height: recorder.isRecording ? 40 : 70)
                            .clipShape(
                                RoundedRectangle(cornerRadius: recorder.isRecording ? 8 : 35)
                            )
                    }
                }
                .disabled(!hasPermission)

                Text(recorder.isRecording ? "Tap to stop" : "Tap to record")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                Spacer()
            }
            .navigationTitle("Record")
            .navigationDestination(item: $navigateToMeeting) { meeting in
                MeetingDetailView(meeting: meeting)
            }
            .task {
                hasPermission = await recorder.requestPermission()
                if !hasPermission {
                    errorMessage = "Microphone permission is required to record meetings."
                    showError = true
                }
            }
            .alert("Error", isPresented: $showError) {
                Button("OK") {}
            } message: {
                Text(errorMessage)
            }
        }
    }

    private func startRecording() {
        do {
            try recorder.startRecording()
        } catch {
            errorMessage = error.localizedDescription
            showError = true
        }
    }

    private func stopRecording() {
        guard let audioURL = recorder.stopRecording() else { return }

        let meeting = Meeting(
            title: "Meeting \(formattedDate(Date()))",
            date: Date(),
            duration: recorder.recordingTime,
            audioFilePath: audioURL.lastPathComponent
        )
        modelContext.insert(meeting)
        navigateToMeeting = meeting
    }

    private func barHeight(for index: Int) -> CGFloat {
        guard recorder.isRecording else { return 4 }
        let normalized = CGFloat(index) / 20.0
        let level = CGFloat(recorder.audioLevel)
        return normalized < level ? CGFloat.random(in: 15...55) * level : 4
    }

    private func barColor(for index: Int) -> Color {
        let normalized = CGFloat(index) / 20.0
        if normalized < 0.6 { return .green }
        if normalized < 0.8 { return .yellow }
        return .red
    }

    private func formatTime(_ time: TimeInterval) -> String {
        let minutes = Int(time) / 60
        let seconds = Int(time) % 60
        let centiseconds = Int((time.truncatingRemainder(dividingBy: 1)) * 100)
        return String(format: "%02d:%02d.%02d", minutes, seconds, centiseconds)
    }

    private func formattedDate(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "MMM d, HH:mm"
        return formatter.string(from: date)
    }
}

#Preview {
    RecordView()
        .modelContainer(for: Meeting.self, inMemory: true)
}
