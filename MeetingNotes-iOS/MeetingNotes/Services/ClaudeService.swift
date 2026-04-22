import Foundation

actor ClaudeService {
    struct MeetingNotes {
        var title: String
        var summary: String
        var actionItems: String
        var fullResponse: String
    }

    enum ClaudeError: LocalizedError {
        case noAPIKey
        case requestFailed(String)
        case invalidResponse

        var errorDescription: String? {
            switch self {
            case .noAPIKey:
                return "ANTHROPIC_API_KEY not set. Go to Settings to add your API key."
            case .requestFailed(let message):
                return "Claude API error: \(message)"
            case .invalidResponse:
                return "Invalid response from Claude API"
            }
        }
    }

    private let apiKey: String

    init(apiKey: String) {
        self.apiKey = apiKey
    }

    func summarize(transcript: String) async throws -> MeetingNotes {
        guard !apiKey.isEmpty else {
            throw ClaudeError.noAPIKey
        }

        let systemPrompt = """
        You are a meeting notes assistant. Given a transcript of a meeting, create structured notes with:

        # Title
        A short, descriptive title for the meeting.

        ## Summary
        3-5 bullet points of key discussions.

        ## Action Items
        - [ ] Task description — @assignee (if mentioned)

        ## Decisions
        Important decisions that were made.

        ## Follow-ups
        Things to follow up on after the meeting.

        Keep it concise and actionable. Use Markdown formatting.
        """

        let requestBody: [String: Any] = [
            "model": "claude-sonnet-4-5-20250514",
            "max_tokens": 2048,
            "system": systemPrompt,
            "messages": [
                ["role": "user", "content": "Here is the meeting transcript:\n\n\(transcript)"]
            ]
        ]

        guard let url = URL(string: "https://api.anthropic.com/v1/messages") else {
            throw ClaudeError.requestFailed("Invalid URL")
        }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(apiKey, forHTTPHeaderField: "x-api-key")
        request.setValue("2023-06-01", forHTTPHeaderField: "anthropic-version")
        request.httpBody = try JSONSerialization.data(withJSONObject: requestBody)
        request.timeoutInterval = 60

        let (data, response) = try await URLSession.shared.data(for: request)

        guard let httpResponse = response as? HTTPURLResponse else {
            throw ClaudeError.invalidResponse
        }

        guard httpResponse.statusCode == 200 else {
            let errorBody = String(data: data, encoding: .utf8) ?? "Unknown error"
            throw ClaudeError.requestFailed("HTTP \(httpResponse.statusCode): \(errorBody)")
        }

        guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let content = json["content"] as? [[String: Any]],
              let firstBlock = content.first,
              let text = firstBlock["text"] as? String else {
            throw ClaudeError.invalidResponse
        }

        return parseNotes(from: text)
    }

    private func parseNotes(from text: String) -> MeetingNotes {
        var title = "Meeting Notes"
        var summary = ""
        var actionItems = ""

        let lines = text.components(separatedBy: "\n")
        var currentSection = ""

        for line in lines {
            if line.hasPrefix("# ") && !line.hasPrefix("## ") {
                title = String(line.dropFirst(2)).trimmingCharacters(in: .whitespaces)
            } else if line.hasPrefix("## Summary") {
                currentSection = "summary"
            } else if line.hasPrefix("## Action Items") {
                currentSection = "actions"
            } else if line.hasPrefix("## ") {
                currentSection = "other"
            } else {
                switch currentSection {
                case "summary":
                    summary += line + "\n"
                case "actions":
                    actionItems += line + "\n"
                default:
                    break
                }
            }
        }

        return MeetingNotes(
            title: title,
            summary: summary.trimmingCharacters(in: .whitespacesAndNewlines),
            actionItems: actionItems.trimmingCharacters(in: .whitespacesAndNewlines),
            fullResponse: text
        )
    }
}
