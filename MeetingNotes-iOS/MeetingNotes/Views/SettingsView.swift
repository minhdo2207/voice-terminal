import SwiftUI

struct SettingsView: View {
    @AppStorage("anthropic_api_key") private var apiKey = ""
    @AppStorage("vibevoice_server_url") private var vibeVoiceURL = ""
    @AppStorage("use_vibevoice_asr") private var useVibeVoice = false
    @State private var showingAPIKey = false

    var body: some View {
        NavigationStack {
            Form {
                Section("Claude API") {
                    HStack {
                        if showingAPIKey {
                            TextField("sk-ant-...", text: $apiKey)
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled()
                        } else {
                            SecureField("sk-ant-...", text: $apiKey)
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled()
                        }

                        Button {
                            showingAPIKey.toggle()
                        } label: {
                            Image(systemName: showingAPIKey ? "eye.slash" : "eye")
                        }
                    }

                    if apiKey.isEmpty {
                        Label("Required for meeting summarization", systemImage: "exclamationmark.triangle")
                            .font(.caption)
                            .foregroundStyle(.orange)
                    } else {
                        Label("API key set", systemImage: "checkmark.circle")
                            .font(.caption)
                            .foregroundStyle(.green)
                    }
                }

                Section("Transcription") {
                    Toggle("Use VibeVoice-ASR Server", isOn: $useVibeVoice)

                    if useVibeVoice {
                        TextField("http://192.168.1.100:8000", text: $vibeVoiceURL)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .keyboardType(.URL)

                        Text("Requires a server running VibeVoice-ASR with GPU. Falls back to Apple Speech if unavailable.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    } else {
                        Text("Using Apple Speech Framework (on-device, free)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }

                Section("About") {
                    LabeledContent("App", value: "MeetingNotes")
                    LabeledContent("Version", value: "1.0.0")
                    LabeledContent("Summarization", value: "Claude API")
                    LabeledContent("Transcription", value: useVibeVoice ? "VibeVoice-ASR" : "Apple Speech")
                }
            }
            .navigationTitle("Settings")
        }
    }
}

#Preview {
    SettingsView()
}
