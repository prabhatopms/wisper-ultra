import Foundation

// Receives the raw Whisper transcript and produces all three note versions + metadata.
final class GeminiService {
    private let apiKey: String
    private let model = "gemini-2.0-flash"

    init(apiKey: String) {
        self.apiKey = apiKey
    }

    func enhance(transcript: String) async throws -> ProcessingResult {
        let url = URL(string: "https://generativelanguage.googleapis.com/v1beta/models/\(model):generateContent?key=\(apiKey)")!
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        let body: [String: Any] = [
            "contents": [[
                "parts": [["text": buildPrompt(transcript: transcript)]]
            ]],
            "generationConfig": [
                "response_mime_type": "application/json",
                "temperature": 0.3
            ]
        ]
        request.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
            let body = String(data: data, encoding: .utf8) ?? "unknown"
            throw GeminiError.apiError(body)
        }

        let geminiResponse = try JSONDecoder().decode(GeminiResponse.self, from: data)
        guard let text = geminiResponse.candidates.first?.content.parts.first?.text else {
            throw GeminiError.emptyResponse
        }

        return try parseResult(from: text)
    }

    private func buildPrompt(transcript: String) -> String {
        """
        You are a voice note processor. The user recorded a voice note that was transcribed by Whisper. \
        Process it into three versions plus metadata.

        RAW TRANSCRIPT:
        \(transcript)

        Return a JSON object with exactly these fields:

        {
          "original": "Clean up the transcript — fix punctuation and run-ons, keep ALL content and meaning intact.",
          "enhanced": "Remove filler words (um, uh, like, you know), inner monologue (I was thinking, I mean), and repetition. Rewrite as clean, concise prose. Keep every distinct idea.",
          "claude_prompt": "Rewrite as a clear, specific, actionable instruction for Claude Code. Imperative voice, precise about file names and technical details. Start with an action verb.",
          "project": "Project name explicitly mentioned (e.g. 'DF in Studio Canvas'). Use 'General' if none mentioned.",
          "category": "Work or Personal"
        }

        Return ONLY valid JSON. No markdown, no explanation.
        """
    }

    private func parseResult(from text: String) throws -> ProcessingResult {
        let cleaned = text
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "```json", with: "")
            .replacingOccurrences(of: "```", with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)

        guard let jsonData = cleaned.data(using: .utf8) else {
            throw GeminiError.parseError(text)
        }

        struct RawResult: Codable {
            let original: String
            let enhanced: String
            let claude_prompt: String
            let project: String
            let category: String
        }

        let raw = try JSONDecoder().decode(RawResult.self, from: jsonData)
        return ProcessingResult(
            original: raw.original,
            enhanced: raw.enhanced,
            claudePrompt: raw.claude_prompt,
            project: raw.project,
            category: raw.category.lowercased() == "personal" ? .personal : .work
        )
    }
}

private struct GeminiResponse: Codable {
    struct Candidate: Codable {
        struct Content: Codable {
            struct Part: Codable { let text: String? }
            let parts: [Part]
        }
        let content: Content
    }
    let candidates: [Candidate]
}

enum GeminiError: LocalizedError {
    case apiError(String)
    case emptyResponse
    case parseError(String)

    var errorDescription: String? {
        switch self {
        case .apiError(let body): return "Gemini API error: \(body)"
        case .emptyResponse: return "Gemini returned an empty response"
        case .parseError(let raw): return "Could not parse Gemini response: \(raw.prefix(200))"
        }
    }
}
