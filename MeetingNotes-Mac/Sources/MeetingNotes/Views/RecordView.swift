import SwiftUI

struct RecordView: View {
    @Environment(MeetingStore.self) private var store
    @State private var recorder = AudioRecorder()
    @State private var hasPermission = false
    @State private var showError = false
    @State private var errorMessage = ""
    @State private var selectedMeeting: Meeting?

    var body: some View {
        VStack(spacing: 32) {
            Spacer()

            // Timer display
            Text(formatTime(recorder.recordingTime))
                .font(.system(size: 64, weight: .light, design: .monospaced))
                .foregroundStyle(recorder.isRecording ? .red : .primary)

            // Waveform
            HStack(spacing: 3) {
                ForEach(0..<30, id: \.self) { i in
                    Capsule()
                        .fill(recorder.isRecording ? Color.red.opacity(0.8) : Color.secondary.opacity(0.3))
                        .frame(width: 4, height: barHeight(for: i))
                        .animation(.easeInOut(duration: 0.15).delay(Double(i) * 0.02), value: recorder.audioLevel)
                }
            }
            .frame(height: 60)

            // Record button
            Button {
                recorder.isRecording ? stopRecording() : startRecording()
            } label: {
                ZStack {
                    Circle()
                        .fill(Color.red.opacity(0.15))
                        .frame(width: 96, height: 96)
                    RoundedRectangle(cornerRadius: recorder.isRecording ? 10 : 48)
                        .fill(Color.red)
                        .frame(
                            width: recorder.isRecording ? 38 : 68,
                            height: recorder.isRecording ? 38 : 68
                        )
                        .animation(.spring(response: 0.3), value: recorder.isRecording)
                }
            }
            .buttonStyle(.plain)
            .disabled(!hasPermission)

            Text(recorder.isRecording ? "Click to stop recording" : "Click to start recording")
                .foregroundStyle(.secondary)

            Spacer()
        }
        .frame(maxWidth: .infinity)
        .task {
            hasPermission = await recorder.requestPermission()
            if !hasPermission {
                errorMessage = "Microphone access denied. Enable it in System Settings → Privacy & Security → Microphone."
                showError = true
            }
        }
        .alert("Error", isPresented: $showError) {
            Button("OK") {}
        } message: {
            Text(errorMessage)
        }
        .sheet(item: $selectedMeeting) { meeting in
            MeetingDetailView(meeting: meeting)
                .frame(minWidth: 600, minHeight: 500)
        }
    }

    private func startRecording() {
        do {
            _ = try recorder.startRecording()
        } catch {
            errorMessage = error.localizedDescription
            showError = true
        }
    }

    private func stopRecording() {
        guard let url = recorder.stopRecording() else { return }
        let meeting = Meeting(
            title: "Meeting \(formattedDate(Date()))",
            date: Date(),
            duration: recorder.recordingTime,
            audioFilePath: url.path
        )
        store.add(meeting)
        selectedMeeting = meeting
    }

    private func barHeight(for index: Int) -> CGFloat {
        guard recorder.isRecording else { return 4 }
        let t = Double(index) / 30.0
        let wave = sin(t * .pi * 3 + Date().timeIntervalSince1970 * 5) * 0.5 + 0.5
        return 4 + CGFloat(recorder.audioLevel) * CGFloat(wave) * 50
    }

    private func formatTime(_ t: TimeInterval) -> String {
        String(format: "%02d:%02d", Int(t) / 60, Int(t) % 60)
    }

    private func formattedDate(_ date: Date) -> String {
        let f = DateFormatter()
        f.dateFormat = "MMM d, HH:mm"
        return f.string(from: date)
    }
}
