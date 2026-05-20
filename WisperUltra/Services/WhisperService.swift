import Foundation

final class WhisperService {
    private let apiKey: String

    init(apiKey: String) {
        self.apiKey = apiKey
    }

    func transcribe(audioURL: URL) async throws -> String {
        let url = URL(string: "https://api.openai.com/v1/audio/transcriptions")!
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")

        let boundary = "Boundary-\(UUID().uuidString)"
        request.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")

        let audioData = try Data(contentsOf: audioURL)
        request.httpBody = buildMultipartBody(
            boundary: boundary,
            audioData: audioData,
            filename: "recording.m4a",
            mimeType: "audio/m4a",
            model: "whisper-1"
        )

        let (data, response) = try await URLSession.shared.data(for: request)

        guard let httpResponse = response as? HTTPURLResponse else {
            throw WhisperError.invalidResponse
        }
        guard httpResponse.statusCode == 200 else {
            let body = String(data: data, encoding: .utf8) ?? "unknown"
            throw WhisperError.apiError(httpResponse.statusCode, body)
        }

        let result = try JSONDecoder().decode(WhisperResponse.self, from: data)
        return result.text
    }

    private func buildMultipartBody(
        boundary: String,
        audioData: Data,
        filename: String,
        mimeType: String,
        model: String
    ) -> Data {
        var body = Data()
        let crlf = "\r\n"

        func append(_ string: String) {
            body.append(Data(string.utf8))
        }

        append("--\(boundary)\(crlf)")
        append("Content-Disposition: form-data; name=\"model\"\(crlf)\(crlf)")
        append("\(model)\(crlf)")

        append("--\(boundary)\(crlf)")
        append("Content-Disposition: form-data; name=\"response_format\"\(crlf)\(crlf)")
        append("json\(crlf)")

        append("--\(boundary)\(crlf)")
        append("Content-Disposition: form-data; name=\"file\"; filename=\"\(filename)\"\(crlf)")
        append("Content-Type: \(mimeType)\(crlf)\(crlf)")
        body.append(audioData)
        append("\(crlf)")

        append("--\(boundary)--\(crlf)")
        return body
    }
}

private struct WhisperResponse: Codable {
    let text: String
}

enum WhisperError: LocalizedError {
    case invalidResponse
    case apiError(Int, String)

    var errorDescription: String? {
        switch self {
        case .invalidResponse: return "Invalid response from Whisper API"
        case .apiError(let code, let body): return "Whisper API error \(code): \(body)"
        }
    }
}
