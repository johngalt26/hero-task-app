import Foundation

struct BridgeGenerator: PlanGenerator {
    private let session: URLSession = .shared

    func generate(fromTranscript transcript: String) async throws -> GeneratedPlan {
        guard let url = URL(string: Config.bridgeURL + "/generate-plan") else {
            throw ClaudeAPIError.invalidResponse
        }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "content-type")
        request.timeoutInterval = 120
        // Optional shared token, only needed when the bridge runs with BRIDGE_TOKEN (LAN mode).
        if let token = UserDefaults.standard.string(forKey: "bridge_token")?
            .trimmingCharacters(in: .whitespacesAndNewlines), !token.isEmpty {
            request.setValue("Bearer \(token)", forHTTPHeaderField: "authorization")
        }
        request.httpBody = try JSONSerialization.data(withJSONObject: ["transcript": transcript])

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: request)
        } catch {
            throw ClaudeAPIError.bridgeUnreachable(error.localizedDescription)
        }

        guard let http = response as? HTTPURLResponse else {
            throw ClaudeAPIError.invalidResponse
        }
        guard (200...299).contains(http.statusCode) else {
            let body = String(data: data, encoding: .utf8) ?? "status \(http.statusCode)"
            throw ClaudeAPIError.apiError(body)
        }

        do {
            return try JSONDecoder().decode(GeneratedPlan.self, from: data)
        } catch {
            let raw = String(data: data, encoding: .utf8) ?? ""
            throw ClaudeAPIError.parseError("\(error.localizedDescription)\n\nRaw: \(raw.prefix(500))")
        }
    }
}
