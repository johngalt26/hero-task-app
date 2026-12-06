import SwiftUI
import SwiftData

struct FocusTimerView: View {
    let task: PlanTask
    @Environment(FocusSessionService.self) private var service
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Environment(\.vpTheme) private var theme

    private let presets = [5, 10, 15, 20, 25, 30, 45, 60, 90, 120]
    @State private var selectedPreset: Int = 25
    @State private var showingVoiceNote = false
    @State private var breathing = false
    @State private var showCustomInput = false
    @State private var customText = ""

    private var activeTaskTitle: String {
        service.currentSession?.task?.title ?? task.title
    }

    var body: some View {
        ZStack {
            theme.bg.ignoresSafeArea()
            VStack(spacing: 0) {
                topBar
                Group {
                    switch (service.state, service.currentSession != nil) {
                    case (.idle, false): preStartView
                    case (.idle, true):  endView
                    default:             runningView
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .onAppear {
            snapPreset()
            withAnimation(.easeInOut(duration: 2.4).repeatForever(autoreverses: true)) {
                breathing = true
            }
        }
        .interactiveDismissDisabled({
            if case .running = service.state { return true }
            if case .paused = service.state { return true }
            return false
        }())
        .sheet(isPresented: $showingVoiceNote, onDismiss: {
            service.clearSession(); dismiss()
        }) {
            VoiceNoteSheet(session: service.currentSession)
        }
    }

    private var topBar: some View {
        HStack {
            if case .idle = service.state, service.currentSession == nil {
                Button { dismiss() } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(theme.text)
                        .frame(width: 32, height: 32)
                        .background(theme.cardAlt, in: Circle())
                }
                .buttonStyle(.plain)
            } else { Spacer().frame(width: 32, height: 32) }
            Spacer()
            Text("Focus".uppercased())
                .font(.caption.weight(.bold)).tracking(1.2)
                .foregroundStyle(theme.text2)
            Spacer()
            Spacer().frame(width: 32, height: 32)
        }
        .padding(.horizontal, 18).padding(.top, 14)
    }

    private var preStartView: some View {
        VStack(spacing: 28) {
            Spacer()
            VStack(spacing: 8) {
                Text(activeTaskTitle)
                    .font(.system(size: 24, weight: .bold))
                    .foregroundStyle(theme.text)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 28)
                Text("Chọn thời lượng để bắt đầu")
                    .font(.subheadline).foregroundStyle(theme.text2)
            }

            VStack(spacing: 12) {
                // Scrollable preset chips
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(presets, id: \.self) { p in
                            let on = selectedPreset == p && !showCustomInput
                            Button {
                                showCustomInput = false
                                customText = ""
                                selectedPreset = p
                            } label: {
                                VStack(spacing: 1) {
                                    Text("\(p)")
                                        .font(.system(size: 20, weight: .bold))
                                    Text("phút")
                                        .font(.system(size: 9, weight: .semibold))
                                }
                                .frame(width: 56, height: 56)
                                .foregroundStyle(on ? .white : theme.text)
                                .background(
                                    on ? AnyShapeStyle(LinearGradient(
                                        colors: [theme.accent, theme.accent2],
                                        startPoint: .topLeading, endPoint: .bottomTrailing))
                                       : AnyShapeStyle(theme.card),
                                    in: RoundedRectangle(cornerRadius: 16, style: .continuous)
                                )
                                .overlay(
                                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                                        .stroke(on ? .clear : theme.sep, lineWidth: 0.5)
                                )
                                .shadow(color: on ? theme.accent.opacity(0.35) : .clear,
                                        radius: 6, y: 3)
                            }
                            .buttonStyle(.plain)
                        }

                        // Custom duration chip
                        Button {
                            showCustomInput.toggle()
                            if !showCustomInput { customText = "" }
                        } label: {
                            VStack(spacing: 1) {
                                Image(systemName: showCustomInput ? "checkmark" : "pencil")
                                    .font(.system(size: 16, weight: .bold))
                                Text("tuỳ chỉnh")
                                    .font(.system(size: 9, weight: .semibold))
                            }
                            .frame(width: 56, height: 56)
                            .foregroundStyle(showCustomInput ? .white : theme.text2)
                            .background(
                                showCustomInput ? AnyShapeStyle(theme.accent) : AnyShapeStyle(theme.card),
                                in: RoundedRectangle(cornerRadius: 16, style: .continuous)
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 16, style: .continuous)
                                    .stroke(showCustomInput ? .clear : theme.sep, lineWidth: 0.5)
                            )
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.horizontal, 24)
                    .padding(.vertical, 4)
                }

                // Custom duration input
                if showCustomInput {
                    HStack(spacing: 12) {
                        TextField("Nhập số phút", text: $customText)
                            .keyboardType(.numberPad)
                            .textFieldStyle(.plain)
                            .font(.system(size: 22, weight: .bold))
                            .foregroundStyle(theme.text)
                            .multilineTextAlignment(.center)
                            .frame(width: 80)
                            .padding(.horizontal, 14).padding(.vertical, 10)
                            .background(theme.card, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .stroke(theme.accent.opacity(0.5), lineWidth: 1.5))
                            .onChange(of: customText) { _, v in
                                let digits = v.filter(\.isNumber)
                                customText = String(digits.prefix(3))
                                if let n = Int(customText), n > 0 {
                                    selectedPreset = min(n, 480)
                                }
                            }

                        Text("phút")
                            .font(.system(size: 17, weight: .semibold))
                            .foregroundStyle(theme.text2)
                    }
                    .transition(.scale(scale: 0.9).combined(with: .opacity))
                }
            }

            Spacer()

            VStack(spacing: 10) {
                BigButton(title: "Bắt đầu focus", icon: "play.fill") {
                    service.start(task: task, plannedMinutes: selectedPreset)
                }
                .padding(.horizontal, 24)
                Text("Màn hình sẽ giữ sáng. Tự pause sau 30 phút idle.")
                    .font(.caption).foregroundStyle(theme.text2)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 24)
            }
            .padding(.bottom, 24)
        }
    }

    private var runningView: some View {
        TimelineView(.periodic(from: .now, by: 1)) { _ in
            VStack(spacing: 28) {
                Spacer()
                Text(activeTaskTitle)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(theme.text2)
                    .padding(.horizontal, 32)
                    .multilineTextAlignment(.center)

                ZStack {
                    Circle()
                        .stroke(theme.cardAlt, lineWidth: 14)
                        .frame(width: 260, height: 260)
                        .scaleEffect(breathing ? 1.04 : 1.0)
                    Circle()
                        .trim(from: 0, to: max(0.001, min(1, service.progress)))
                        .stroke(
                            LinearGradient(
                                colors: service.isOvertime
                                    ? [theme.red, theme.orange]
                                    : [theme.accent, theme.accent2],
                                startPoint: .top, endPoint: .bottom),
                            style: StrokeStyle(lineWidth: 14, lineCap: .round)
                        )
                        .frame(width: 260, height: 260)
                        .rotationEffect(.degrees(-90))
                        .animation(.linear(duration: 1), value: service.progress)

                    VStack(spacing: 4) {
                        Text(formatCountdown())
                            .font(.system(size: 64, weight: .thin, design: .rounded))
                            .monospacedDigit()
                            .foregroundStyle(service.isOvertime ? theme.red : theme.text)
                        Text(service.isOvertime
                             ? "Overtime"
                             : "\(service.currentSession?.plannedMinutes ?? 0) phút")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(theme.text2)
                    }
                }
                .opacity(isPaused ? 0.55 : 1)

                if isPaused {
                    VStack(spacing: 4) {
                        Text("Đã tạm dừng · \(pausedIdleString())")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(theme.text2)
                        if pausedIdleSeconds() > 20 * 60 {
                            HStack(spacing: 5) {
                                Image(systemName: "exclamationmark.triangle.fill")
                                    .font(.system(size: 11, weight: .semibold))
                                Text("Sẽ tự dừng sau \(max(0, 30 - pausedIdleSeconds() / 60)) phút nữa")
                                    .font(.caption.weight(.semibold))
                            }
                            .foregroundStyle(theme.orange)
                            .padding(.horizontal, 14).padding(.vertical, 6)
                            .background(theme.orange.opacity(0.12),
                                        in: Capsule())
                        }
                    }
                }

                Spacer()

                HStack(spacing: 18) {
                    Button {
                        if isPaused { service.resume() } else { service.pause() }
                    } label: {
                        Image(systemName: isPaused ? "play.fill" : "pause.fill")
                            .font(.system(size: 22, weight: .bold))
                            .foregroundStyle(theme.text)
                            .frame(width: 64, height: 64)
                            .background(theme.card, in: Circle())
                            .overlay(Circle().stroke(theme.sep, lineWidth: 0.5))
                    }
                    .buttonStyle(.plain)

                    Button { service.stop() } label: {
                        Image(systemName: "stop.fill")
                            .font(.system(size: 22, weight: .bold))
                            .foregroundStyle(.white)
                            .frame(width: 76, height: 76)
                            .background(theme.red, in: Circle())
                            .shadow(color: theme.red.opacity(0.4), radius: 14, y: 6)
                    }
                    .buttonStyle(.plain)
                }
                .padding(.bottom, 28)
            }
        }
    }

    private var endView: some View {
        VStack(spacing: 24) {
            Spacer()
            ZStack {
                Circle()
                    .fill(theme.green.opacity(0.18))
                    .frame(width: 120, height: 120)
                Image(systemName: "checkmark")
                    .font(.system(size: 48, weight: .bold))
                    .foregroundStyle(theme.green)
            }
            VStack(spacing: 6) {
                Text("Hoàn thành!")
                    .font(.system(size: 26, weight: .bold))
                    .foregroundStyle(theme.text)
                if let s = service.currentSession {
                    Text("Bạn đã focus \(s.actualMinutes)/\(s.plannedMinutes) phút")
                        .font(.subheadline).foregroundStyle(theme.text2)
                }
            }
            Spacer()

            VStack(spacing: 10) {
                BigButton(title: "Đánh dấu xong", icon: "checkmark") {
                    if let s = service.currentSession {
                        s.task?.isCompleted = true
                        s.task?.completedAt = .now
                        try? modelContext.save()
                    }
                    service.clearSession(); dismiss()
                }
                BigButton(title: "Thêm voice note", icon: "mic.fill", variant: .secondary) {
                    showingVoiceNote = true
                }
                Button("Đóng") {
                    service.clearSession(); dismiss()
                }
                .foregroundStyle(theme.text2)
                .padding(.top, 4)
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 24)
        }
    }

    private var isPaused: Bool {
        if case .paused = service.state { return true }
        return false
    }

    private func pausedIdleSeconds() -> Int {
        if case .paused(let at) = service.state {
            return Int(Date.now.timeIntervalSince(at))
        }
        return 0
    }

    private func pausedIdleString() -> String {
        let s = pausedIdleSeconds()
        if s < 60 { return "\(s)s" }
        return "\(s / 60)p \(s % 60)s"
    }

    private func snapPreset() {
        let target = task.estimatedMinutes
        selectedPreset = presets.min(by: { abs($0 - target) < abs($1 - target) }) ?? 25
    }

    private func formatCountdown() -> String {
        let remaining = max(0, service.plannedSeconds - service.elapsedSeconds)
        let display = service.isOvertime
            ? service.elapsedSeconds - service.plannedSeconds
            : remaining
        let m = display / 60
        let s = display % 60
        return String(format: "%02d:%02d", m, s)
    }
}

private struct VoiceNoteSheet: View {
    let session: TaskSession?
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Environment(\.vpTheme) private var theme
    @State private var recognizer = SpeechRecognizer()

    var body: some View {
        NavigationStack {
            VStack(spacing: 24) {
                Spacer(minLength: 20)

                Button {
                    Task {
                        if recognizer.isRecording { recognizer.stopRecording() }
                        else { await recognizer.startRecording() }
                    }
                } label: {
                    ZStack {
                        Circle()
                            .fill(LinearGradient(
                                colors: recognizer.isRecording
                                    ? [theme.red, theme.orange]
                                    : [theme.accent, theme.accent2],
                                startPoint: .topLeading, endPoint: .bottomTrailing))
                            .frame(width: 110, height: 110)
                            .shadow(color: (recognizer.isRecording ? theme.red : theme.accent).opacity(0.4),
                                    radius: 16, y: 6)
                        Image(systemName: recognizer.isRecording ? "stop.fill" : "mic.fill")
                            .font(.system(size: 38, weight: .bold))
                            .foregroundStyle(.white)
                    }
                }
                .buttonStyle(.plain)

                Text(recognizer.transcript.isEmpty ? "Nhấn mic để ghi note…" : recognizer.transcript)
                    .font(.body)
                    .foregroundStyle(recognizer.transcript.isEmpty ? theme.text2 : theme.text)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 24)

                Spacer()

                BigButton(title: "Lưu note", disabled: recognizer.transcript.isEmpty) {
                    if let session {
                        session.notes = recognizer.transcript
                        try? modelContext.save()
                    }
                    recognizer.stopRecording(); dismiss()
                }
                .padding(.horizontal, 24).padding(.bottom, 24)
            }
            .navigationTitle("Voice Note")
            #if os(iOS)
            .toolbarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Bỏ qua") {
                        recognizer.stopRecording(); dismiss()
                    }
                }
            }
        }
    }
}
