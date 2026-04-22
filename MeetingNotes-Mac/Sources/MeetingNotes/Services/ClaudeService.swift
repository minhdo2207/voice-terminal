import Foundation

actor ClaudeService {
    struct MeetingNotes {
        var title: String
        var summary: String
        var actionItems: String
        var fullResponse: String
    }

    enum ClaudeError: LocalizedError {
        case noAPIKey, requestFailed(String), invalidResponse
        var errorDescription: String? {
            switch self {
            case .noAPIKey: return "Anthropic API key not set. Add it in Settings."
            case .requestFailed(let m): return "Claude API: \(m)"
            case .invalidResponse: return "Invalid response from Claude"
            }
        }
    }

    private let apiKey: String

    init(apiKey: String) {
        self.apiKey = apiKey
    }

    func summarize(transcript: String) async throws -> MeetingNotes {
        guard !apiKey.isEmpty else { throw ClaudeError.noAPIKey }

        let system = """
        You are a meeting notes assistant. Given a transcript, produce structured notes:

        # Title
        Short descriptive title.

        ## Summary
        3-5 bullet points of key discussions.

        ## Action Items
        - [ ] Task — @assignee (if mentioned)

        ## Decisions
        Important decisions made.

        ## Follow-ups
        Things to follow up on.

        Use Markdown. Be concise and actionable.
        """

        // OAuth tokens require a specific first system block identifying as Claude Code.
        let isOAuth = apiKey.hasPrefix("sk-ant-oat")
        let systemBlocks: [[String: Any]] = isOAuth
            ? [
                ["type": "text", "text": "You are Claude Code, Anthropic's official CLI for Claude."],
                ["type": "text", "text": system]
            ]
            : [["type": "text", "text": system]]

        let body: [String: Any] = [
            "model": "claude-sonnet-4-5",
            "max_tokens": 2048,
            "system": systemBlocks,
            "messages": [["role": "user", "content": "Transcript:\n\n\(transcript)"]]
        ]

        var req = URLRequest(url: URL(string: "https://api.anthropic.com/v1/messages")!)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue("2023-06-01", forHTTPHeaderField: "anthropic-version")

        // Two auth modes:
        //  - sk-ant-oat-... (OAuth bearer from Claude Code Pro/Max subscription)
        //  - sk-ant-api-... or anything else (regular API key)
        if apiKey.hasPrefix("sk-ant-oat") {
            req.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
            req.setValue("oauth-2025-04-20", forHTTPHeaderField: "anthropic-beta")
        } else {
            req.setValue(apiKey, forHTTPHeaderField: "x-api-key")
        }
        req.httpBody = try JSONSerialization.data(withJSONObject: body)
        req.timeoutInterval = 60

        let (data, response) = try await URLSession.shared.data(for: req)
        guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
            let msg = String(data: data, encoding: .utf8) ?? "Unknown error"
            throw ClaudeError.requestFailed(msg)
        }
        guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let content = json["content"] as? [[String: Any]],
              let text = content.first?["text"] as? String else {
            throw ClaudeError.invalidResponse
        }
        return parse(text)
    }

    private func parse(_ text: String) -> MeetingNotes {
        var title = "Meeting Notes"
        var summary = ""
        var actionItems = ""
        var section = ""

        for line in text.components(separatedBy: "\n") {
            if line.hasPrefix("# ") && !line.hasPrefix("## ") {
                title = String(line.dropFirst(2)).trimmingCharacters(in: .whitespaces)
            } else if line.hasPrefix("## Summary") { section = "summary" }
            else if line.hasPrefix("## Action") { section = "actions" }
            else if line.hasPrefix("## ") { section = "other" }
            else {
                if section == "summary" { summary += line + "\n" }
                else if section == "actions" { actionItems += line + "\n" }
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
