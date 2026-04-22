import SwiftUI

struct SettingsView: View {
    @AppStorage("anthropic_api_key") private var apiKey = ""
    @AppStorage("vibevoice_server_url") private var vibeVoiceURL = ""
    @AppStorage("use_vibevoice_asr") private var useVibeVoice = false
    @AppStorage("transcription_locale") private var transcriptionLocale = "vi-VN"
    @State private var showingAPIKey = false

    private let supportedLocales: [(String, String)] = [
        ("vi-VN", "🇻🇳 Tiếng Việt"),
        ("en-US", "🇺🇸 English (US)"),
        ("en-GB", "🇬🇧 English (UK)"),
        ("ja-JP", "🇯🇵 日本語"),
        ("ko-KR", "🇰🇷 한국어"),
        ("zh-CN", "🇨🇳 中文 (简体)"),
        ("fr-FR", "🇫🇷 Français"),
        ("es-ES", "🇪🇸 Español"),
        ("de-DE", "🇩🇪 Deutsch"),
    ]

    var body: some View {
        Form {
            Section("Claude API") {
                HStack {
                    Group {
                        if showingAPIKey {
                            TextField("sk-ant-...", text: $apiKey)
                        } else {
                            SecureField("sk-ant-...", text: $apiKey)
                        }
                    }
                    .textFieldStyle(.roundedBorder)
                    .autocorrectionDisabled()

                    Button {
                        showingAPIKey.toggle()
                    } label: {
                        Image(systemName: showingAPIKey ? "eye.slash" : "eye")
                    }
                    .buttonStyle(.plain)
                }

                if apiKey.isEmpty {
                    Label("Required for meeting summarization", systemImage: "exclamationmark.triangle")
                        .foregroundStyle(.orange)
                        .font(.caption)
                } else {
                    Label("API key configured", systemImage: "checkmark.circle.fill")
                        .foregroundStyle(.green)
                        .font(.caption)
                }
            }

            Section("Transcription") {
                Picker("Language", selection: $transcriptionLocale) {
                    ForEach(supportedLocales, id: \.0) { locale, name in
                        Text(name).tag(locale)
                    }
                }
                .pickerStyle(.menu)

                Text("Language of the meeting audio. Apple Speech transcribes in this language.")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                Divider()

                Toggle("Use VibeVoice-ASR Server", isOn: $useVibeVoice)

                if useVibeVoice {
                    TextField("http://192.168.1.100:8000", text: $vibeVoiceURL)
                        .textFieldStyle(.roundedBorder)
                        .autocorrectionDisabled()

                    Text("Requires a VibeVoice-ASR server with GPU. Falls back to Apple Speech if unreachable.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                } else {
                    Text("Using Apple Speech Framework (on-device, free, no GPU needed).")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            Section("About") {
                LabeledContent("App", value: "MeetingNotes")
                LabeledContent("Version", value: "1.0.0")
                LabeledContent("Platform", value: "macOS 14+")
                LabeledContent("Summarization", value: "Claude API (Anthropic)")
                LabeledContent("Transcription", value: useVibeVoice ? "VibeVoice-ASR" : "Apple Speech")
            }
        }
        .formStyle(.grouped)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .navigationTitle("Settings")
    }
}
