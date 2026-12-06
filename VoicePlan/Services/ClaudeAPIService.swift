import Foundation

// Shared types used by all PlanGenerator implementations.

struct GeneratedPlan: Decodable {
    let title: String
    let tasks: [GeneratedTask]
}

struct GeneratedTask: Decodable {
    let title: String
    let priority: String
    let estimatedMinutes: Int
    let dueDate: String?
    let notes: String?
}

enum ClaudeAPIError: LocalizedError {
    case missingAPIKey
    case bridgeUnreachable(String)
    case invalidResponse
    case apiError(String)
    case parseError(String)

    var errorDescription: String? {
        switch self {
        case .missingAPIKey:
            return "API key không hợp lệ hoặc chưa được nhập. Vào Settings trong app để nhập Anthropic API key."
        case .bridgeUnreachable(let message):
            return "Không kết nối được Claude bridge tại \(Config.bridgeURL). Chạy `./scripts/start-bridge.sh` trên Mac.\n\n\(message)"
        case .invalidResponse:
            return "Response không hợp lệ."
        case .apiError(let message):
            return "Lỗi backend: \(message)"
        case .parseError(let message):
            return "Không parse được plan JSON: \(message)"
        }
    }
}
