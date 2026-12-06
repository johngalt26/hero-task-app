import Foundation

enum Config {
    // MARK: - Generation backend
    // true  → dùng local Claude CLI bridge (không cần API key). Chạy `scripts/start-bridge.sh` trên Mac.
    // false → dùng Claude API trực tiếp (cần dán key bên dưới).
    static let useClaudeCLIBridge = true

    // Bridge server URL. Simulator thấy Mac localhost trực tiếp.
    // Nếu chạy trên iPhone thật, đổi thành LAN IP của Mac, vd "http://<your-mac-lan-ip>:8787".
    static let bridgeURL = "http://localhost:8787"

    // MARK: - Direct API mode (chỉ cần nếu useClaudeCLIBridge = false)
    // Lấy key tại: https://console.anthropic.com/settings/keys
    static let claudeAPIKey = ""
    static let claudeModel = "claude-sonnet-4-6"

    // MARK: - Speech
    // "vi-VN" cho tiếng Việt, "en-US" cho tiếng Anh.
    static let speechLocale = "vi-VN"
}
