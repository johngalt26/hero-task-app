import SwiftUI
import SwiftData

struct PlanDetailView: View {
    @Bindable var plan: Plan
    @Environment(\.modelContext) private var modelContext
    @Environment(\.vpTheme) private var theme
    @Environment(\.dismiss) private var dismiss

    @State private var showingTranscript = false
    @State private var eventKit = EventKitService()
    @State private var isExporting = false
    @State private var alertTitle = ""
    @State private var alertBody = ""
    @State private var showAlert = false
    @State private var refreshTrigger = UUID()
    @State private var taskToDelete: PlanTask?
    @State private var showTaskDeleteConfirm = false

    private var sortedTasks: [PlanTask] { plan.sortedTasks }
    private var completedCount: Int { plan.safeTasks.filter(\.isCompleted).count }
    private var totalCount: Int { plan.safeTasks.count }
    private var totalMinutes: Int { plan.safeTasks.reduce(0) { $0 + $1.estimatedMinutes } }
    private var progress: Double {
        totalCount == 0 ? 0 : Double(completedCount) / Double(totalCount)
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            theme.bg.ignoresSafeArea()

            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    hero
                        .padding(.horizontal, 20)
                        .padding(.top, 4)
                        .padding(.bottom, 18)

                    if !plan.voiceTranscript.isEmpty {
                        transcriptSection
                            .padding(.horizontal, 16)
                            .padding(.bottom, 18)
                    }

                    tasksSection
                        .padding(.horizontal, 16)
                }
                .padding(.bottom, 200) // room for floating export bar + tab bar
                .id(refreshTrigger)
            }
            .safeAreaInset(edge: .top, spacing: 0) {
                navBar
                    .background(
                        LinearGradient(colors: [theme.bg, theme.bg.opacity(0)],
                                       startPoint: .top, endPoint: .bottom)
                    )
            }

            exportBar
                .padding(.horizontal, 12)
                .padding(.bottom, 110) // above floating tab bar
        }
        .vpHideNavBar()
        .alert(alertTitle, isPresented: $showAlert) {
            Button("OK") { }
        } message: { Text(alertBody) }
        .confirmationDialog("Xoá task?", isPresented: $showTaskDeleteConfirm, titleVisibility: .visible) {
            Button("Xoá", role: .destructive) {
                if let task = taskToDelete {
                    modelContext.delete(task)
                    refreshTrigger = UUID()
                }
            }
            Button("Huỷ", role: .cancel) { }
        } message: {
            if let task = taskToDelete {
                Text("'\(task.title)' sẽ bị xoá vĩnh viễn.")
            }
        }
    }

    // MARK: - Custom nav

    private var navBar: some View {
        HStack {
            Button { dismiss() } label: {
                HStack(spacing: 2) {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 18, weight: .semibold))
                    Text("Kế hoạch")
                        .font(.system(size: 17))
                        .tracking(-0.4)
                }
                .foregroundStyle(theme.accent)
                .padding(.horizontal, 4)
                .padding(.vertical, 6)
            }
            .buttonStyle(.plain)
            Spacer()
            Button { addBlankTask() } label: {
                Image(systemName: "plus")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(theme.accent)
                    .frame(width: 34, height: 34)
                    .background(
                        (theme.dark ? Color.white.opacity(0.1) : Color.black.opacity(0.06)),
                        in: Circle()
                    )
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 12)
        .padding(.top, 4)
        .padding(.bottom, 10)
    }

    // MARK: - Hero

    private var hero: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 5) {
                Image(systemName: "waveform")
                    .font(.system(size: 12, weight: .semibold))
                Text("TẠO BẰNG GIỌNG NÓI · \(plan.createdAt.formatted(.dateTime.day().month().hour().minute()))")
                    .font(.system(size: 12, weight: .semibold))
                    .tracking(0.5)
            }
            .foregroundStyle(theme.accent)

            // Inline editable title
            TextField("Tên plan", text: $plan.title, axis: .vertical)
                .font(.system(size: 32, weight: .heavy))
                .tracking(-0.8)
                .foregroundStyle(theme.text)
                .lineLimit(1...3)

            // Progress pill
            HStack(spacing: 10) {
                ProgressRing(progress: progress, size: 28, stroke: 3.5,
                             color: theme.accent,
                             trackColor: theme.dark
                                ? Color.white.opacity(0.08)
                                : Color.black.opacity(0.1))
                Text("\(completedCount)/\(totalCount) xong")
                    .font(.system(size: 14, weight: .semibold))
                    .tracking(-0.24)
                    .foregroundStyle(theme.text)
                Text("·").foregroundStyle(theme.text3)
                Text("\(totalMinutes) phút")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(theme.text2)
            }
            .padding(.leading, 10).padding(.trailing, 14)
            .padding(.vertical, 8)
            .background(theme.card, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(theme.dark ? Color.white.opacity(0.06) : .clear, lineWidth: 0.5)
            )
            .shadow(color: theme.dark ? .clear : Color.black.opacity(0.04), radius: 2, y: 1)
        }
    }

    // MARK: - Transcript

    private var transcriptSection: some View {
        VStack(spacing: 8) {
            Button { withAnimation(.snappy(duration: 0.22)) { showingTranscript.toggle() } } label: {
                HStack(spacing: 10) {
                    Image(systemName: "waveform")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(theme.accent)
                        .frame(width: 28, height: 28)
                        .background(theme.accent.opacity(0.12),
                                    in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Bản ghi")
                            .font(.system(size: 15, weight: .semibold))
                            .tracking(-0.24)
                            .foregroundStyle(theme.text)
                        Text("voice note")
                            .font(.system(size: 12))
                            .foregroundStyle(theme.text2)
                    }
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(theme.text3)
                        .rotationEffect(.degrees(showingTranscript ? 90 : 0))
                }
                .padding(.horizontal, 14).padding(.vertical, 12)
                .background(theme.card, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .stroke(theme.dark ? Color.white.opacity(0.06) : .clear, lineWidth: 0.5)
                )
                .shadow(color: theme.dark ? .clear : Color.black.opacity(0.04), radius: 2, y: 1)
            }
            .buttonStyle(.plain)

            if showingTranscript {
                Text("\u{201C}\(plan.voiceTranscript)\u{201D}")
                    .font(.system(size: 14))
                    .italic()
                    .tracking(-0.24)
                    .foregroundStyle(theme.text2)
                    .lineSpacing(4)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(14)
                    .background(
                        (theme.dark ? Color.white.opacity(0.06) : Color.black.opacity(0.04)),
                        in: RoundedRectangle(cornerRadius: 20, style: .continuous)
                    )
            }
        }
    }

    // MARK: - Tasks

    private var tasksSection: some View {
        VStack(spacing: 8) {
            ForEach(sortedTasks) { task in
                PlanTaskCard(task: task, onChange: { refreshTrigger = UUID() })
                    .contextMenu {
                        if task.dueDate != nil {
                            Button {
                                Task { await addTaskToCalendar(task) }
                            } label: {
                                Label("Thêm vào Calendar", systemImage: "calendar.badge.plus")
                            }
                        }
                        Button(role: .destructive) {
                            taskToDelete = task
                            showTaskDeleteConfirm = true
                        } label: {
                            Label("Xoá", systemImage: "trash")
                        }
                    }
            }
        }
    }

    // MARK: - Export bar

    private var exportBar: some View {
        HStack(spacing: 8) {
            ExportButton(label: "Xuất sang Reminders", icon: "checkmark") {
                Task { await exportToReminders() }
            }
            ExportButton(label: "Xuất sang Lịch", icon: "calendar") {
                Task { await exportAllToCalendar() }
            }
        }
        .padding(8)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(theme.glassBorder, lineWidth: 0.5)
        )
        .shadow(color: .black.opacity(theme.dark ? 0.4 : 0.1), radius: 18, y: 8)
    }

    // MARK: - Actions

    private func exportToReminders() async {
        isExporting = true; defer { isExporting = false }
        do {
            try await eventKit.exportToReminders(plan: plan)
            showSuccess(title: "Đã export!", body: "Tạo danh sách '\(plan.title)' với \(plan.safeTasks.count) nhắc nhở.")
        } catch { showError(error) }
    }

    private func exportAllToCalendar() async {
        let withDue = plan.safeTasks.filter { $0.dueDate != nil }
        guard !withDue.isEmpty else {
            showSuccess(title: "Không có deadline",
                        body: "Cần có ít nhất 1 task có dueDate để xuất sang Calendar.")
            return
        }
        var failedTitles: [String] = []
        var successCount = 0
        for task in withDue {
            do {
                try await eventKit.addToCalendar(task: task)
                successCount += 1
            } catch {
                failedTitles.append(task.title)
            }
        }
        if failedTitles.isEmpty {
            showSuccess(title: "Đã thêm vào Calendar",
                        body: "\(successCount) task đã được thêm vào lịch.")
        } else if successCount == 0 {
            showError(EventKitError.accessDenied)
        } else {
            showSuccess(title: "Thêm một phần",
                        body: "\(successCount) task thành công. Thất bại: \(failedTitles.joined(separator: ", ")).")
        }
    }

    private func addTaskToCalendar(_ task: PlanTask) async {
        do {
            try await eventKit.addToCalendar(task: task)
            showSuccess(title: "Đã thêm vào Calendar", body: "'\(task.title)' đã được thêm vào lịch.")
        } catch { showError(error) }
    }

    private func showSuccess(title: String, body: String) {
        alertTitle = title; alertBody = body; showAlert = true
    }
    private func showError(_ error: Error) {
        alertTitle = "Lỗi"; alertBody = error.localizedDescription; showAlert = true
    }

    private func addBlankTask() {
        let nextOrder = (plan.safeTasks.map(\.order).max() ?? -1) + 1
        let newTask = PlanTask(title: "Task mới", order: nextOrder)
        newTask.plan = plan
        modelContext.insert(newTask)
        refreshTrigger = UUID()
    }
}

// MARK: - Plan task card (detail-screen variant; same look as Today TaskRow)

private struct PlanTaskCard: View {
    @Bindable var task: PlanTask
    var onChange: () -> Void
    @Environment(\.vpTheme) private var theme
    @State private var presentingFocus = false

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            // drag affordance
            Image(systemName: "line.3.horizontal")
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(theme.text3)

            checkbox

            VStack(alignment: .leading, spacing: 6) {
                TextField("Task", text: $task.title, axis: .vertical)
                    .font(.system(size: 16, weight: .medium))
                    .tracking(-0.24)
                    .strikethrough(task.isCompleted)
                    .foregroundStyle(task.isCompleted ? theme.text2 : theme.text)
                    .lineLimit(1...3)

                HStack(spacing: 8) {
                    PriorityChip(priority: task.priority)
                    if task.estimatedMinutes > 0 {
                        HStack(spacing: 3) {
                            Image(systemName: "clock")
                                .font(.system(size: 10, weight: .semibold))
                            Text("\(task.estimatedMinutes) phút")
                                .font(.system(size: 12, weight: .medium))
                        }
                        .foregroundStyle(theme.text2)
                    }
                    if let due = task.dueDate {
                        HStack(spacing: 3) {
                            Text("·").foregroundStyle(theme.text3)
                            Text(due.formatted(.dateTime.day().month().hour().minute()))
                                .font(.system(size: 12, weight: .medium))
                                .foregroundStyle(due < .now && !task.isCompleted ? theme.red : theme.text2)
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            if !task.isCompleted {
                Button { presentingFocus = true } label: {
                    Image(systemName: "play.circle.fill")
                        .font(.system(size: 30))
                        .foregroundStyle(theme.accent)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 14)
        .background(theme.card, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(theme.dark ? Color.white.opacity(0.06) : .clear, lineWidth: 0.5)
        )
        .shadow(color: theme.dark ? .clear : Color.black.opacity(0.04), radius: 2, y: 1)
        .opacity(task.isCompleted ? 0.55 : 1)
        .sheet(isPresented: $presentingFocus) { FocusTimerView(task: task) }
    }

    private var checkbox: some View {
        Button {
            task.isCompleted.toggle()
            task.completedAt = task.isCompleted ? .now : nil
            onChange()
        } label: {
            ZStack {
                Circle()
                    .stroke(task.isCompleted ? Color.clear : theme.text3, lineWidth: 1.8)
                    .frame(width: 26, height: 26)
                if task.isCompleted {
                    Circle().fill(theme.green).frame(width: 26, height: 26)
                    Image(systemName: "checkmark")
                        .font(.system(size: 13, weight: .heavy))
                        .foregroundStyle(.white)
                }
            }
        }
        .buttonStyle(.plain)
    }
}

private struct ExportButton: View {
    let label: String
    let icon: String
    let action: () -> Void
    @Environment(\.vpTheme) private var theme

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: icon)
                    .font(.system(size: 13, weight: .semibold))
                Text(label)
                    .font(.system(size: 13, weight: .semibold))
                    .tracking(-0.24)
            }
            .foregroundStyle(theme.accent)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 10)
            .padding(.horizontal, 8)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

#Preview {
    let container = try! ModelContainer(for: Plan.self, PlanTask.self,
        configurations: ModelConfiguration(isStoredInMemoryOnly: true))
    let plan = Plan(title: "Sprint Q2 launch",
                    voiceTranscript: "Ok, hôm nay buổi sáng có call với Minh...")
    container.mainContext.insert(plan)
    let t1 = PlanTask(title: "Gọi đầu tư Seed A — Minh @ Base",
                      priority: .high, estimatedMinutes: 30, order: 0)
    t1.plan = plan
    container.mainContext.insert(t1)
    return NavigationStack { PlanDetailView(plan: plan) }
        .modelContainer(container)
}
