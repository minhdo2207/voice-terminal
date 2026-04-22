import SwiftUI

struct MeetingDetailView: View {
    @Bindable var meeting: Meeting  // uses @Observable
    @Environment(MeetingStore.self) private var store
    @State private var selectedTab = 0
    @State private var showError = false
    @State private var errorMessage = ""

    var body: some View {
        VStack(spacing: 0) {
            // Header
            HStack {
                VStack(alignment: .leading) {
                    TextField("Meeting title", text: $meeting.title)
                        .font(.title2).fontWeight(.semibold)
                        .textFieldStyle(.plain)
                    Text("\(meeting.date.formatted()) · \(formatDuration(meeting.duration))")
                        .font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                HStack(spacing: 8) {
                    if meeting.transcript.isEmpty {
                        Button("Transcribe") { Task { await transcribe() } }
                            .buttonStyle(.bordered)
                    }
                    if !meeting.transcript.isEmpty && meeting.summary.isEmpty {
                        Button("Summarize") { Task { await summarize() } }
                            .buttonStyle(.borderedProminent)
                    }
                    if !meeting.summary.isEmpty {
                        ShareLink(
                            item: exportText(),
                            subject: Text(meeting.title)
                        ) {
                            Label("Export", systemImage: "square.and.arrow.up")
                        }
                        .buttonStyle(.bordered)
                    }
                }
            }
            .padding()

            Divider()

            // Tab picker
            Picker("", selection: $selectedTab) {
                Text("Summary").tag(0)
                Text("Transcript").tag(1)
            }
            .pickerStyle(.segmented)
            .padding(.horizontal)
            .padding(.vertical, 8)

            // Content
            if meeting.isProcessing {
                VStack(spacing: 12) {
                    ProgressView()
                    Text("Processing…").foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if selectedTab == 0 {
                summaryTab
            } else {
                transcriptTab
            }
        }
        .alert("Error", isPresented: $showError) {
            Button("OK") {}
        } message: {
            Text(errorMessage)
        }
    }

    private var summaryTab: some View {
        ScrollView {
            if meeting.summary.isEmpty {
                VStack(spacing: 16) {
                    Image(systemName: "sparkles")
                        .font(.largeTitle).foregroundStyle(.secondary)
                    Text("No summary yet")
                        .foregroundStyle(.secondary)
                    if meeting.transcript.isEmpty {
                        Button("Transcribe & Summarize") {
                            Task {
                                await transcribe()
                                if !meeting.transcript.isEmpty { await summarize() }
                            }
                        }
                        .buttonStyle(.borderedProminent)
                    } else {
                        Button("Generate Summary") { Task { await summarize() } }
                            .buttonStyle(.borderedProminent)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .padding(.top, 60)
            } else {
                Text(meeting.summary)
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding()
            }
        }
    }

    private var transcriptTab: some View {
        ScrollView {
            if meeting.transcript.isEmpty {
                VStack(spacing: 16) {
                    Image(systemName: "text.bubble")
                        .font(.largeTitle).foregroundStyle(.secondary)
                    Text("No transcript yet")
                        .foregroundStyle(.secondary)
                    Button("Transcribe Audio") { Task { await transcribe() } }
                        .buttonStyle(.borderedProminent)
                }
                .frame(maxWidth: .infinity)
                .padding(.top, 60)
            } else {
                Text(meeting.transcript)
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding()
            }
        }
    }

    private func transcribe() async {
        guard !meeting.audioFilePath.isEmpty else {
            errorMessage = "No audio file found for this meeting."
            showError = true
            return
        }
        meeting.isProcessing = true
        let url = URL(fileURLWithPath: meeting.audioFilePath)
        let useVibeVoice = UserDefaults.standard.bool(forKey: "use_vibevoice_asr")
        let vibeURL = UserDefaults.standard.string(forKey: "vibevoice_server_url") ?? ""
        let locale = UserDefaults.standard.string(forKey: "transcription_locale") ?? "vi-VN"
        let backend: TranscriptionService.Backend = (useVibeVoice && !vibeURL.isEmpty)
            ? .vibeVoiceASR(serverURL: vibeURL) : .appleSpeech(locale: locale)
        let service = TranscriptionService(backend: backend)
        _ = await service.requestPermission()
        do {
            meeting.transcript = try await service.transcribe(audioURL: url)
            store.save()
        } catch {
            errorMessage = error.localizedDescription
            showError = true
        }
        meeting.isProcessing = false
    }

    private func summarize() async {
        let apiKey = UserDefaults.standard.string(forKey: "anthropic_api_key") ?? ""
        guard !apiKey.isEmpty else {
            errorMessage = "Set your Anthropic API key in Settings first."
            showError = true
            return
        }
        guard !meeting.transcript.isEmpty else {
            errorMessage = "Transcript is empty."
            showError = true
            return
        }
        meeting.isProcessing = true
        let service = ClaudeService(apiKey: apiKey)
        do {
            let notes = try await service.summarize(transcript: meeting.transcript)
            meeting.title = notes.title
            meeting.summary = notes.fullResponse
            meeting.actionItems = notes.actionItems
            store.save()
        } catch {
            errorMessage = error.localizedDescription
            showError = true
        }
        meeting.isProcessing = false
    }

    private func exportText() -> String {
        "# \(meeting.title)\nDate: \(meeting.date.formatted())\nDuration: \(formatDuration(meeting.duration))\n\n\(meeting.summary)\n\n---\n\n## Transcript\n\(meeting.transcript)"
    }

    private func formatDuration(_ d: TimeInterval) -> String {
        "\(Int(d) / 60)m \(Int(d) % 60)s"
    }
}
