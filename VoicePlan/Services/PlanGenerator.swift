import Foundation

protocol PlanGenerator: Sendable {
    func generate(fromTranscript transcript: String) async throws -> GeneratedPlan
}

enum PlanGeneratorFactory {
    static func make() -> any PlanGenerator {
        #if os(macOS)
        let provider = UserDefaults.standard.string(forKey: "llm_provider") ?? "openai"
        let openaiKey = UserDefaults.standard.string(forKey: "openai_api_key") ?? ""
        let anthropicKey = UserDefaults.standard.string(forKey: "anthropic_api_key") ?? Config.claudeAPIKey
        if provider == "openai", !openaiKey.isEmpty {
            return OpenAIGenerator(apiKey: openaiKey)
        }
        if provider == "anthropic", !anthropicKey.isEmpty {
            return AnthropicAPIGenerator(apiKey: anthropicKey)
        }
        if !openaiKey.isEmpty { return OpenAIGenerator(apiKey: openaiKey) }
        if !anthropicKey.isEmpty { return AnthropicAPIGenerator(apiKey: anthropicKey) }
        return DirectCLIGenerator()
        #else
        return BridgeGenerator()
        #endif
    }
}
