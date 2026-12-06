import SwiftUI
import SwiftData
import Speech

struct NewPlanSheet: View {
    enum InputMode: Hashable { case voice, text }

    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    @State private var recognizer = SpeechRecognizer()
    @State private var isGenerating = false
    @State private var errorMessage: String?
    @State private var inputMode: InputMode = .voice
    @State private var textInput: String = ""
    @State private var speechUnavailable = false

    private let generator: any PlanGenerator = PlanGeneratorFactory.make()

    private var currentInput: String {
        let raw = inputMode == .voice ? recognizer.transcript : textInput
        return raw.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 24) {
                Spacer(minLength: 20)

                // Speech unavailable banner (simulator / no permission)
                if speechUnavailable {
                    HStack(spacing: 8) {
                        Image(systemName: "mic.slash.fill")
                            .font(.system(size: 13, weight: .semibold))
                        Text("Mic không khả dụng trên thiết bị này — đang dùng chế độ gõ phím.")
                            .font(.system(size: 13))
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .foregroundStyle(.orange)
                    .padding(.horizontal, 14).padding(.vertical, 10)
                    .background(Color.orange.opacity(0.1),
                                in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .padding(.horizontal)
                }

                if inputMode == .voice && !speechUnavailable {
                    recordButton
                    statusText
                    transcriptScroll
                } else {
                    textEditor
                }

                if let errorMessage, !speechUnavailable {
                    Text(errorMessage)
                        .font(.footnote)
                        .foregroundStyle(.red)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal)
                }

                generateButton
                    .padding(.horizontal)
                    .padding(.bottom)
            }
            .navigationTitle("Plan mới")
            .toolbarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Đóng") {
                        recognizer.stopRecording()
                        dismiss()
                    }
                }
                ToolbarItem(placement: .principal) {
                    Picker("Mode", selection: $inputMode) {
                        Image(systemName: "mic.fill").tag(InputMode.voice)
                        Image(systemName: "keyboard").tag(InputMode.text)
                    }
                    .pickerStyle(.segmented)
                    .frame(width: 110)
                    .disabled(isGenerating || recognizer.isRecording)
                }
            }
            .onChange(of: inputMode) { _, newMode in
                errorMessage = nil
                if newMode == .text {
                    recognizer.stopRecording()
                    textInput = recognizer.transcript
                    recognizer.transcript = ""
                } else {
                    textInput = ""
                }
            }
        }
        .interactiveDismissDisabled(isGenerating)
        .onAppear { checkSpeechAvailability() }
        .onChange(of: recognizer.errorMessage) { _, new in
            guard let new else { return }
            let isUnavailable = new.contains("khả dụng") || new.contains("authorized") || new.contains("unavailable")
            if isUnavailable {
                speechUnavailable = true
                inputMode = .text
            } else {
                errorMessage = new
            }
        }
    }

    private func checkSpeechAvailability() {
        let locales = ["vi-VN", Locale.current.identifier, "en-US"]
        let available = locales.contains {
            SFSpeechRecognizer(locale: Locale(identifier: $0))?.isAvailable == true
        }
        if !available {
            speechUnavailable = true
            inputMode = .text
        }
    }

    private var transcriptBackground: Color {
        #if os(iOS)
        Color(UIColor.secondarySystemBackground)
        #else
        Color(NSColor.controlBackgroundColor)
        #endif
    }

    private var recordButton: some View {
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
                    .frame(width: 140, height: 140)
                    .shadow(color: (recognizer.isRecording ? Color.red : Color.blue).opacity(0.4), radius: 20)
                Image(systemName: recognizer.isRecording ? "stop.fill" : "mic.fill")
                    .font(.system(size: 52))
                    .foregroundStyle(.white)
            }
        }
        .buttonStyle(.plain)
        .scaleEffect(recognizer.isRecording ? 1.05 : 1.0)
        .animation(.easeInOut(duration: 0.6).repeatForever(autoreverses: true), value: recognizer.isRecording)
        .disabled(isGenerating)
    }

    private var statusText: some View {
        Text(statusMessage)
            .font(.subheadline)
            .foregroundStyle(.secondary)
    }

    private var statusMessage: String {
        if isGenerating { return "Đang tạo plan..." }
        if recognizer.isRecording { return "Đang ghi âm. Nhấn stop khi xong." }
        if !recognizer.transcript.isEmpty { return "Nhấn 'Tạo plan' hoặc mic để ghi lại." }
        return "Nhấn mic để bắt đầu."
    }

    private var transcriptScroll: some View {
        ScrollView {
            Text(recognizer.transcript.isEmpty ? "Nhấn mic và bắt đầu nói. VD: \"Ngày mai cần gọi supplier in ấn, chuẩn bị design cho campaign Tết, họp team lúc 2 giờ chiều\"..." : recognizer.transcript)
                .font(.body)
                .foregroundStyle(recognizer.transcript.isEmpty ? .secondary : .primary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding()
        }
        .background(transcriptBackground)
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .padding(.horizontal)
        .frame(maxHeight: 220)
    }

    private var textEditor: some View {
        ZStack(alignment: .topLeading) {
            TextEditor(text: $textInput)
                .font(.body)
                .scrollContentBackground(.hidden)
                .padding(8)
            if textInput.isEmpty {
                Text("Gõ việc cần làm. VD: \"Mai gọi supplier, họp team 2h chiều, chuẩn bị design Tết...\"")
                    .font(.body)
                    .foregroundStyle(.tertiary)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 16)
                    .allowsHitTesting(false)
            }
        }
        .background(transcriptBackground)
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .padding(.horizontal)
        .frame(maxHeight: 280)
        .disabled(isGenerating)
    }

    private var generateButton: some View {
        Button {
            Task { await generatePlan() }
        } label: {
            HStack {
                if isGenerating {
                    ProgressView().tint(.white)
                } else {
                    Image(systemName: "sparkles")
                }
                Text(isGenerating ? "Đang tạo..." : "Tạo plan")
                    .fontWeight(.semibold)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
        }
        .buttonStyle(.borderedProminent)
        .controlSize(.large)
        .disabled(currentInput.isEmpty || recognizer.isRecording || isGenerating)
    }

    @MainActor
    private func generatePlan() async {
        isGenerating = true
        errorMessage = nil
        defer { isGenerating = false }

        let input = currentInput
        do {
            let generated = try await generator.generate(fromTranscript: input)
            let plan = Plan(title: generated.title, voiceTranscript: input)
            modelContext.insert(plan)

            let today = Calendar.current.startOfDay(for: .now)
            for (index, task) in generated.tasks.enumerated() {
                let priority = TaskPriority(rawValue: task.priority.lowercased()) ?? .medium
                let due = task.dueDate.flatMap(Self.parseDate)
                // Default scheduledDate = today when AI didn't supply a date,
                // so the task surfaces on the Today tab.
                let scheduled: Date? = (due == nil) ? today : nil
                let newTask = PlanTask(
                    title: task.title,
                    priority: priority,
                    estimatedMinutes: task.estimatedMinutes,
                    dueDate: due,
                    scheduledDate: scheduled,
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
            dismiss()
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

#Preview {
    NewPlanSheet()
        .modelContainer(for: [Plan.self, PlanTask.self], inMemory: true)
}
