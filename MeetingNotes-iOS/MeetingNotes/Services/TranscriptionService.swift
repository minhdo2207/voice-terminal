import Speech

actor TranscriptionService {
    enum TranscriptionError: LocalizedError {
        case notAuthorized
        case recognizerUnavailable
        case failed(String)

        var errorDescription: String? {
            switch self {
            case .notAuthorized:
                return "Speech recognition not authorized"
            case .recognizerUnavailable:
                return "Speech recognizer unavailable"
            case .failed(let message):
                return message
            }
        }
    }

    enum Backend {
        case appleSpeech
        case vibeVoiceASR(serverURL: String)
    }

    private let backend: Backend

    init(backend: Backend = .appleSpeech) {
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
        case .appleSpeech:
            return try await transcribeWithAppleSpeech(audioURL: audioURL)
        case .vibeVoiceASR(let serverURL):
            return try await transcribeWithVibeVoice(audioURL: audioURL, serverURL: serverURL)
        }
    }

    // MARK: - Apple Speech Framework

    private func transcribeWithAppleSpeech(audioURL: URL) async throws -> String {
        let status = SFSpeechRecognizer.authorizationStatus()
        guard status == .authorized else {
            throw TranscriptionError.notAuthorized
        }

        guard let recognizer = SFSpeechRecognizer(locale: Locale(identifier: "en-US")),
              recognizer.isAvailable else {
            throw TranscriptionError.recognizerUnavailable
        }

        let request = SFSpeechURLRecognitionRequest(url: audioURL)
        request.shouldReportPartialResults = false

        return try await withCheckedThrowingContinuation { continuation in
            recognizer.recognitionTask(with: request) { result, error in
                if let error {
                    continuation.resume(throwing: TranscriptionError.failed(error.localizedDescription))
                    return
                }
                if let result, result.isFinal {
                    continuation.resume(returning: result.bestTranscription.formattedString)
                }
            }
        }
    }

    // MARK: - VibeVoice-ASR API

    private func transcribeWithVibeVoice(audioURL: URL, serverURL: String) async throws -> String {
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
        body.append("--\(boundary)\r\n".data(using: .utf8)!)
        body.append("Content-Disposition: form-data; name=\"file\"; filename=\"audio.wav\"\r\n".data(using: .utf8)!)
        body.append("Content-Type: audio/wav\r\n\r\n".data(using: .utf8)!)
        body.append(audioData)
        body.append("\r\n--\(boundary)--\r\n".data(using: .utf8)!)
        request.httpBody = body

        let (data, response) = try await URLSession.shared.data(for: request)

        guard let httpResponse = response as? HTTPURLResponse, httpResponse.statusCode == 200 else {
            throw TranscriptionError.failed("Server returned error")
        }

        guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let text = json["text"] as? String else {
            throw TranscriptionError.failed("Invalid response format")
        }

        return text
    }
}
