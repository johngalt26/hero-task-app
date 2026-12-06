#if os(macOS)
import Foundation

struct DirectCLIGenerator: PlanGenerator {
    func generate(fromTranscript transcript: String) async throws -> GeneratedPlan {
        let prompt = buildPrompt(transcript: transcript)
        let output = try await runClaudeCLI(prompt: prompt)
        return try parseJSON(from: output)
    }

    private func runClaudeCLI(prompt: String) async throws -> String {
        let process = Process()
        // Launchd starts the .app with a minimal PATH that misses fnm/nvm/brew, so `env claude`
        // fails. Use a login shell so ~/.zshrc is sourced and `claude` resolves correctly.
        // Pass the prompt via $1 so quoting/newlines in the transcript stay intact.
        process.executableURL = URL(fileURLWithPath: "/bin/zsh")
        process.arguments = ["-l", "-c", "claude -p \"$1\"", "voiceplan", prompt]
        process.environment = ProcessInfo.processInfo.environment

        let stdout = Pipe()
        let stderr = Pipe()
        process.standardOutput = stdout
        process.standardError = stderr

        return try await withCheckedThrowingContinuation { continuation in
            process.terminationHandler = { proc in
                let outData = stdout.fileHandleForReading.readDataToEndOfFile()
                let errData = stderr.fileHandleForReading.readDataToEndOfFile()
                let outStr = String(data: outData, encoding: .utf8) ?? ""
                let errStr = String(data: errData, encoding: .utf8) ?? ""
                if proc.terminationStatus == 0 {
                    continuation.resume(returning: outStr)
                } else {
                    let msg = errStr.isEmpty ? outStr : errStr
                    continuation.resume(throwing: ClaudeAPIError.apiError(
                        "claude CLI exited \(proc.terminationStatus): \(msg.prefix(300))"
                    ))
                }
            }
            do {
                try process.run()
            } catch {
                continuation.resume(throwing: ClaudeAPIError.apiError(
                    "Không chạy được claude CLI: \(error.localizedDescription). Kiểm tra claude có trong PATH không."
                ))
            }
        }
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
            if let nl = t.firstIndex(of: "\n") {
                t = String(t[t.index(after: nl)...])
            }
            if t.hasSuffix("```") {
                t = String(t.dropLast(3)).trimmingCharacters(in: .whitespacesAndNewlines)
            }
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
#endif
