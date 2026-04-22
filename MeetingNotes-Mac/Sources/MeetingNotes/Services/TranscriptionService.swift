import Speech

actor TranscriptionService {
    enum Backend {
        case appleSpeech(locale: String)
        case vibeVoiceASR(serverURL: String)
    }

    enum TranscriptionError: LocalizedError {
        case notAuthorized
        case recognizerUnavailable
        case failed(String)

        var errorDescription: String? {
            switch self {
            case .notAuthorized: return "Speech recognition not authorized"
            case .recognizerUnavailable: return "Speech recognizer unavailable for this language"
            case .failed(let msg): return msg
            }
        }
    }

    private let backend: Backend

    init(backend: Backend = .appleSpeech(locale: "vi-VN")) {
        self.backend = backend
    }

    func requestPermission() async -> Bool {
        await withCheckedContinuation { continuation in
            SFSpeechRecognizer.requestAuthorization { status in
                continuation.resume(returning: status == .authorized)
            }
        }
    }

    func transcribe(audioURL: URL) async throws -> String {
        switch backend {
        case .appleSpeech(let locale):
            return try await transcribeApple(audioURL: audioURL, localeIdentifier: locale)
        case .vibeVoiceASR(let serverURL):
            return try await transcribeVibeVoice(audioURL: audioURL, serverURL: serverURL)
        }
    }

    private func transcribeApple(audioURL: URL, localeIdentifier: String) async throws -> String {
        guard SFSpeechRecognizer.authorizationStatus() == .authorized else {
            throw TranscriptionError.notAuthorized
        }
        guard let recognizer = SFSpeechRecognizer(locale: Locale(identifier: localeIdentifier)),
              recognizer.isAvailable else {
            throw TranscriptionError.recognizerUnavailable
        }
        let request = SFSpeechURLRecognitionRequest(url: audioURL)
        request.shouldReportPartialResults = false

        return try await withCheckedThrowingContinuation { continuation in
            recognizer.recognitionTask(with: request) { result, error in
                if let error {
                    continuation.resume(throwing: TranscriptionError.failed(error.localizedDescription))
                } else if let result, result.isFinal {
                    continuation.resume(returning: result.bestTranscription.formattedString)
                }
            }
        }
    }

    private func transcribeVibeVoice(audioURL: URL, serverURL: String) async throws -> String {
        guard let url = URL(string: "\(serverURL)/transcribe") else {
            throw TranscriptionError.failed("Invalid server URL")
        }
        let audioData = try Data(contentsOf: audioURL)
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.timeoutInterval = 300
        let boundary = UUID().uuidString
        request.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")
        var body = Data()
        body.append("--\(boundary)\r\nContent-Disposition: form-data; name=\"file\"; filename=\"audio.wav\"\r\nContent-Type: audio/wav\r\n\r\n".data(using: .utf8)!)
        body.append(audioData)
        body.append("\r\n--\(boundary)--\r\n".data(using: .utf8)!)
        request.httpBody = body
        let (data, _) = try await URLSession.shared.data(for: request)
        guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let text = json["text"] as? String else {
            throw TranscriptionError.failed("Invalid response")
        }
        return text
    }
}
