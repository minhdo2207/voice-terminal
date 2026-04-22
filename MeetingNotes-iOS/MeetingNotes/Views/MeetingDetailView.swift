import SwiftUI

struct MeetingDetailView: View {
    @Bindable var meeting: Meeting
    @State private var isTranscribing = false
    @State private var isSummarizing = false
    @State private var showError = false
    @State private var errorMessage = ""
    @State private var selectedTab = 0

    var body: some View {
        VStack(spacing: 0) {
            // Tab picker
            Picker("View", selection: $selectedTab) {
                Text("Summary").tag(0)
                Text("Transcript").tag(1)
            }
            .pickerStyle(.segmented)
            .padding()

            TabView(selection: $selectedTab) {
                summaryTab.tag(0)
                transcriptTab.tag(1)
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
        }
        .navigationTitle(meeting.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    if meeting.transcript.isEmpty {
                        Button("Transcribe", systemImage: "text.bubble") {
                            Task { await transcribe() }
                        }
                    }

                    if !meeting.transcript.isEmpty && meeting.summary.isEmpty {
                        Button("Summarize", systemImage: "sparkles") {
                            Task { await summarize() }
                        }
                    }

                    if !meeting.summary.isEmpty {
                        ShareLink(
                            item: exportText(),
                            subject: Text(meeting.title),
                            message: Text("Meeting notes from \(meeting.date.formatted())")
                        )
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                }
            }
        }
        .alert("Error", isPresented: $showError) {
            Button("OK") {}
        } message: {
            Text(errorMessage)
        }
    }

    // MARK: - Summary Tab

    private var summaryTab: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                // Meeting info
                HStack {
                    Label(meeting.date.formatted(.dateTime.month().day().year().hour().minute()), systemImage: "calendar")
                    Spacer()
                    Label(formatDuration(meeting.duration), systemImage: "clock")
                }
                .font(.caption)
                .foregroundStyle(.secondary)

                Divider()

                if meeting.isProcessing {
                    HStack {
                        ProgressView()
                        Text(isTranscribing ? "Transcribing..." : "Summarizing...")
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(.top, 40)
                } else if meeting.summary.isEmpty {
                    VStack(spacing: 12) {
                        Image(systemName: "sparkles")
                            .font(.largeTitle)
                            .foregroundStyle(.secondary)

                        Text("No summary yet")
                            .font(.headline)
                            .foregroundStyle(.secondary)

                        if meeting.transcript.isEmpty {
                            Button("Transcribe & Summarize") {
                                Task {
                                    await transcribe()
                                    if !meeting.transcript.isEmpty {
                                        await summarize()
                                    }
                                }
                            }
                            .buttonStyle(.borderedProminent)
                        } else {
                            Button("Generate Summary") {
                                Task { await summarize() }
                            }
                            .buttonStyle(.borderedProminent)
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.top, 40)
                } else {
                    Text(meeting.summary)
                        .font(.body)
                        .textSelection(.enabled)

                    if !meeting.actionItems.isEmpty {
                        Divider()
                        Text("Action Items")
                            .font(.headline)
                        Text(meeting.actionItems)
                            .font(.body)
                            .textSelection(.enabled)
                    }
                }
            }
            .padding()
        }
    }

    // MARK: - Transcript Tab

    private var transcriptTab: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if meeting.transcript.isEmpty {
                    VStack(spacing: 12) {
                        Image(systemName: "text.bubble")
                            .font(.largeTitle)
                            .foregroundStyle(.secondary)

                        Text("No transcript yet")
                            .font(.headline)
                            .foregroundStyle(.secondary)

                        Button("Transcribe Audio") {
                            Task { await transcribe() }
                        }
                        .buttonStyle(.borderedProminent)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.top, 40)
                } else {
                    Text(meeting.transcript)
                        .font(.body)
                        .textSelection(.enabled)
                }
            }
            .padding()
        }
    }

    // MARK: - Actions

    private func transcribe() async {
        guard !meeting.audioFilePath.isEmpty else {
            errorMessage = "No audio file found"
            showError = true
            return
        }

        isTranscribing = true
        meeting.isProcessing = true

        let documentsPath = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let audioURL = documentsPath.appendingPathComponent(meeting.audioFilePath)

        let service = TranscriptionService()

        do {
            let transcript = try await service.transcribe(audioURL: audioURL)
            meeting.transcript = transcript
        } catch {
            errorMessage = error.localizedDescription
            showError = true
        }

        meeting.isProcessing = false
        isTranscribing = false
    }

    private func summarize() async {
        guard !meeting.transcript.isEmpty else {
            errorMessage = "Transcript is empty. Please transcribe the audio first."
            showError = true
            return
        }

        let apiKey = UserDefaults.standard.string(forKey: "anthropic_api_key") ?? ""
        guard !apiKey.isEmpty else {
            errorMessage = "Please set your Anthropic API key in Settings."
            showError = true
            return
        }

        isSummarizing = true
        meeting.isProcessing = true

        let service = ClaudeService(apiKey: apiKey)

        do {
            let notes = try await service.summarize(transcript: meeting.transcript)
            meeting.title = notes.title
            meeting.summary = notes.fullResponse
            meeting.actionItems = notes.actionItems
        } catch {
            errorMessage = error.localizedDescription
            showError = true
        }

        meeting.isProcessing = false
        isSummarizing = false
    }

    private func exportText() -> String {
        """
        # \(meeting.title)
        Date: \(meeting.date.formatted())
        Duration: \(formatDuration(meeting.duration))

        \(meeting.summary)

        ---

        ## Transcript
        \(meeting.transcript)
        """
    }

    private func formatDuration(_ duration: TimeInterval) -> String {
        let minutes = Int(duration) / 60
        let seconds = Int(duration) % 60
        return "\(minutes)m \(seconds)s"
    }
}
