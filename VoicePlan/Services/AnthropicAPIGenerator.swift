import Foundation

struct AnthropicAPIGenerator: PlanGenerator {
    private let apiKey: String
    private let model = "claude-sonnet-4-6"
    private let session: URLSession = .shared

    init(apiKey: String) {
        self.apiKey = apiKey
    }

    func generate(fromTranscript transcript: String) async throws -> GeneratedPlan {
        let prompt = buildPrompt(transcript: transcript)
        let body: [String: Any] = [
            "model": model,
            "max_tokens": 1024,
            "messages": [["role": "user", "content": prompt]]
        ]

        var request = URLRequest(url: URL(string: "https://api.anthropic.com/v1/messages")!)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "content-type")
        request.setValue(apiKey, forHTTPHeaderField: "x-api-key")
        request.setValue("2023-06-01", forHTTPHeaderField: "anthropic-version")
        request.timeoutInterval = 60
        request.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw ClaudeAPIError.invalidResponse
        }
        guard (200...299).contains(http.statusCode) else {
            let raw = String(data: data, encoding: .utf8) ?? "status \(http.statusCode)"
            if http.statusCode == 401 {
                throw ClaudeAPIError.missingAPIKey
            }
            throw ClaudeAPIError.apiError(raw.prefix(300).description)
        }

        struct APIResponse: Decodable {
            struct Content: Decodable { let text: String }
            let content: [Content]
        }
        let apiResponse = try JSONDecoder().decode(APIResponse.self, from: data)
        guard let text = apiResponse.content.first?.text else {
            throw ClaudeAPIError.invalidResponse
        }
        return try parseJSON(from: text)
    }

    private func buildPrompt(transcript: String) -> String {
        """
        Bạn là trợ lý lập kế hoạch. Chuyển voice memo sau thành plan có cấu trúc.
        CHỈ trả về JSON thuần, KHÔNG markdown fence, KHÔNG giải thích.
        Format: {"title":"...","tasks":[{"title":"...","priority":"high|medium|low","estimatedMinutes":30,"dueDate":"YYYY-MM-DD HH:mm" hoặc null,"notes":"..."}]}
        Trích 2-10 task, giữ ngôn ngữ theo transcript.

        Voice transcript:
        \"\"\"
        \(transcript)
        \"\"\"
        """
    }

    private func parseJSON(from text: String) throws -> GeneratedPlan {
        var t = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if t.hasPrefix("```") {
            if let nl = t.firstIndex(of: "\n") { t = String(t[t.index(after: nl)...]) }
            if t.hasSuffix("```") { t = String(t.dropLast(3)).trimmingCharacters(in: .whitespacesAndNewlines) }
        }
        if let first = t.firstIndex(of: "{"), let last = t.lastIndex(of: "}") {
            t = String(t[first...last])
        }
        guard let data = t.data(using: .utf8) else {
            throw ClaudeAPIError.parseError("utf8 encoding failed")
        }
        do {
            return try JSONDecoder().decode(GeneratedPlan.self, from: data)
        } catch {
            throw ClaudeAPIError.parseError("\(error.localizedDescription)\nRaw: \(t.prefix(300))")
        }
    }
}
