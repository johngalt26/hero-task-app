import Foundation

enum Config {
    // MARK: - Generation backend
    // iOS:   luôn dùng local Claude CLI bridge (BridgeGenerator). Chạy `scripts/start-bridge.sh` trên Mac.
    // macOS: dùng API key nhập trong Settings (OpenAI / Anthropic); nếu không có key thì gọi thẳng
    //        `claude` CLI qua login shell (DirectCLIGenerator), không cần bridge.

    // Bridge server URL. Simulator thấy Mac localhost trực tiếp.
    // LƯU Ý: bridge mặc định CHỈ listen trên 127.0.0.1 (localhost-only). iPhone thật KHÔNG kết nối được
    // chỉ bằng cách đổi URL này thành LAN IP của Mac. Muốn dùng iPhone thật, phải chạy bridge với
    // HOST=<LAN IP> và BRIDGE_TOKEN=<token> (xem README / scripts/claude-bridge.mjs), rồi nhập cùng token
    // trong Settings → API của app, và đổi URL này thành "http://<your-mac-lan-ip>:8787".
    static let bridgeURL = "http://localhost:8787"

    // MARK: - API keys
    // KHÔNG dán key vào file này (file được commit). Nhập key trong màn hình Settings → API của app
    // (lưu local qua AppStorage / UserDefaults). Giữ giá trị này rỗng.
    static let claudeAPIKey = ""
    static let claudeModel = "claude-sonnet-4-6"

    // MARK: - Speech
    // "vi-VN" cho tiếng Việt, "en-US" cho tiếng Anh.
    static let speechLocale = "vi-VN"
}
