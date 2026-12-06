#if os(macOS)
import SwiftUI
import SwiftData

// Compact recording UI shown in the menu bar popover.
// onDismiss: called after successful plan generation or when user taps X.
struct MenuBarCaptureView: View {
    @Environment(\.modelContext) private var modelContext
    let onDismiss: () -> Void

    @State private var recognizer = SpeechRecognizer()
    @State private var isGenerating = false
    @State private var errorMessage: String?

    private let generator: any PlanGenerator = PlanGeneratorFactory.make()

    var body: some View {
        VStack(spacing: 14) {
            header

            micButton

            transcriptArea

            if let msg = errorMessage {
                Text(msg)
                    .font(.caption2)
                    .foregroundStyle(.red)
                    .multilineTextAlignment(.center)
                    .lineLimit(3)
            }

            generateButton
        }
        .padding(16)
        .frame(width: 320)
        .onDisappear {
            recognizer.stopRecording()
        }
        .onChange(of: recognizer.errorMessage) { _, newValue in
            if let newValue { errorMessage = newValue }
        }
    }

    private var header: some View {
        HStack {
            Label("Hero Task", systemImage: "mic.fill")
                .font(.headline)
            Spacer()
            Button {
                recognizer.stopRecording()
                onDismiss()
            } label: {
                Image(systemName: "xmark.circle.fill")
                    .font(.title3)
                    .foregroundStyle(.secondary)
            }
            .buttonStyle(.plain)
        }
    }

    private var micButton: some View {
        Button {
            Task {
                if recognizer.isRecording {
                    recognizer.stopRecording()
                } else {
                    errorMessage = nil
                    await recognizer.startRecording()
                }
            }
        } label: {
            ZStack {
                Circle()
                    .fill(recognizer.isRecording ? Color.red.gradient : Color.blue.gradient)
                    .frame(width: 80, height: 80)
                    .shadow(color: (recognizer.isRecording ? Color.red : Color.blue).opacity(0.35), radius: 12)
                Image(systemName: recognizer.isRecording ? "stop.fill" : "mic.fill")
                    .font(.system(size: 28))
                    .foregroundStyle(.white)
            }
        }
        .buttonStyle(.plain)
        .scaleEffect(recognizer.isRecording ? 1.05 : 1.0)
        .animation(.easeInOut(duration: 0.6).repeatForever(autoreverses: true), value: recognizer.isRecording)
        .disabled(isGenerating)
    }

    private var transcriptArea: some View {
        Group {
            if recognizer.transcript.isEmpty && !recognizer.isRecording {
                Text("Nhấn mic → nói → tạo plan\nHotkey: ⌘⇧V")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            } else {
                ScrollView {
                    Text(recognizer.transcript.isEmpty ? "Đang nghe..." : recognizer.transcript)
                        .font(.callout)
                        .foregroundStyle(recognizer.transcript.isEmpty ? .secondary : .primary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(8)
                }
                .frame(height: 90)
                .background(Color(NSColor.controlBackgroundColor))
                .clipShape(RoundedRectangle(cornerRadius: 8))
            }
        }
    }

    private var generateButton: some View {
        Button {
            Task { await generatePlan() }
        } label: {
            HStack(spacing: 6) {
                if isGenerating {
                    ProgressView().controlSize(.small).tint(.white)
                } else {
                    Image(systemName: "sparkles")
                }
                Text(isGenerating ? "Đang tạo..." : "Tạo plan")
                    .fontWeight(.semibold)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 8)
        }
        .buttonStyle(.borderedProminent)
        .disabled(recognizer.transcript.isEmpty || recognizer.isRecording || isGenerating)
    }

    @MainActor
    private func generatePlan() async {
        isGenerating = true
        errorMessage = nil
        defer { isGenerating = false }

        let transcript = recognizer.transcript
        do {
            let generated = try await generator.generate(fromTranscript: transcript)
            let plan = Plan(title: generated.title, voiceTranscript: transcript)
            modelContext.insert(plan)

            for (index, task) in generated.tasks.enumerated() {
                let priority = TaskPriority(rawValue: task.priority.lowercased()) ?? .medium
                let due = task.dueDate.flatMap(Self.parseDate)
                let newTask = PlanTask(
                    title: task.title,
                    priority: priority,
                    estimatedMinutes: task.estimatedMinutes,
                    dueDate: due,
                    notes: task.notes ?? "",
                    order: index
                )
                newTask.plan = plan
                modelContext.insert(newTask)
            }
            do {
                try modelContext.save()
            } catch {
                errorMessage = "Lưu thất bại: \(error.localizedDescription)"
                return
            }
            onDismiss()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private static func parseDate(_ string: String) -> Date? {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        for fmt in ["yyyy-MM-dd HH:mm", "yyyy-MM-dd'T'HH:mm", "yyyy-MM-dd"] {
            formatter.dateFormat = fmt
            if let d = formatter.date(from: string) { return d }
        }
        return nil
    }
}
#endif
