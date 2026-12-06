import Foundation

struct OpenAIGenerator: PlanGenerator {
    private let apiKey: String
    private let model = "gpt-4o-mini"
    private let session: URLSession = .shared

    init(apiKey: String) {
        self.apiKey = apiKey
    }

    func generate(fromTranscript transcript: String) async throws -> GeneratedPlan {
        let body: [String: Any] = [
            "model": model,
            "messages": [
                ["role": "system", "content": systemPrompt],
                ["role": "user", "content": transcript]
            ],
            "response_format": ["type": "json_object"]
        ]

        var request = URLRequest(url: URL(string: "https://api.openai.com/v1/chat/completions")!)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "content-type")
        request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "authorization")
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
            struct Choice: Decodable {
                struct Message: Decodable { let content: String }
                let message: Message
            }
            let choices: [Choice]
        }
        let apiResponse = try JSONDecoder().decode(APIResponse.self, from: data)
        guard let text = apiResponse.choices.first?.message.content else {
            throw ClaudeAPIError.invalidResponse
        }
        guard let jsonData = text.data(using: .utf8) else {
            throw ClaudeAPIError.parseError("utf8 encoding failed")
        }
        do {
            return try JSONDecoder().decode(GeneratedPlan.self, from: jsonData)
        } catch {
            throw ClaudeAPIError.parseError("\(error.localizedDescription)\nRaw: \(text.prefix(300))")
        }
    }

    private var systemPrompt: String {
        """
        Bạn là trợ lý lập kế hoạch. Chuyển voice memo của user thành plan có cấu trúc JSON.
        CHỈ trả về JSON thuần đúng schema, KHÔNG thêm text nào khác.
        Schema: {"title":"string","tasks":[{"title":"string","priority":"high|medium|low","estimatedMinutes":number,"dueDate":"YYYY-MM-DD HH:mm" hoặc null,"notes":"string"}]}
        Trích 2-10 task. Giữ ngôn ngữ theo transcript gốc (tiếng Việt nếu user nói tiếng Việt).
        """
    }
}
