#if os(macOS)
import SwiftUI
import SwiftData

// macOS three-pane window: Sidebar (Plans/Quick filters) | Tasks list | Task detail
// Mirrors v2 design (mac-app.jsx) but using native NavigationSplitView + SwiftData.
struct MacRootView: View {
    @Environment(\.vpTheme) private var theme
    @Environment(\.modelContext) private var modelContext
    @Environment(FocusSessionService.self) private var focusService

    @Query(sort: \Plan.createdAt, order: .reverse) private var plans: [Plan]

    enum SidebarSection: Hashable {
        case quickToday, quickWeek, quickHighPriority, quickCompleted
        case plan(Plan.ID)
    }

    @State private var selectedSection: SidebarSection = .quickToday
    @State private var selectedTaskID: PersistentIdentifier?
    @State private var showingCapture = false
    @State private var planToDelete: Plan?
    @State private var showDeletePlanConfirm = false

    var body: some View {
        NavigationSplitView {
            sidebar
        } content: {
            tasksPane
        } detail: {
            detailPane
        }
        .navigationSplitViewStyle(.balanced)
        .navigationSplitViewColumnWidth(min: 220, ideal: 230, max: 280)
        .sheet(isPresented: $showingCapture) {
            MacCaptureSheet(onCreated: { newPlanID in
                showingCapture = false
                // Jump sidebar to the brand-new plan so the user immediately sees the tasks.
                if let newPlanID {
                    selectedSection = .plan(newPlanID)
                    selectedTaskID = nil
                }
            })
            .frame(minWidth: 620, minHeight: 360)
        }
        .onAppear { focusService.recoverIfNeeded() }
        .confirmationDialog("Xoá kế hoạch?", isPresented: $showDeletePlanConfirm, titleVisibility: .visible) {
            Button("Xoá", role: .destructive) {
                if let plan = planToDelete {
                    modelContext.delete(plan)
                    selectedSection = .quickToday
                }
            }
            Button("Huỷ", role: .cancel) { }
        } message: {
            if let plan = planToDelete {
                Text("'\(plan.title)' và \(plan.safeTasks.count) task sẽ bị xoá vĩnh viễn.")
            }
        }
    }

    // MARK: - Sidebar

    private var sidebar: some View {
        List(selection: $selectedSection) {
            Section {
                sideRow(.quickToday, icon: "sun.max.fill", tint: theme.accent,
                        label: "Hôm nay", count: nil)
                sideRow(.quickWeek, icon: "calendar", tint: theme.orange,
                        label: "Tuần này", count: nil)
                sideRow(.quickHighPriority, icon: "sparkles", tint: theme.yellow,
                        label: "Ưu tiên cao", count: nil)
                sideRow(.quickCompleted, icon: "checkmark.circle.fill", tint: theme.green,
                        label: "Đã xong", count: nil)
            } header: {
                Text("Nhanh").font(.caption.weight(.bold))
                    .tracking(0.5).textCase(.uppercase)
                    .foregroundStyle(theme.text2)
            }

            Section {
                ForEach(plans) { plan in
                    sideRow(.plan(plan.id),
                            icon: plan.voiceTranscript.isEmpty ? "rectangle.stack.fill" : "waveform",
                            tint: theme.accent,
                            label: plan.title.isEmpty ? "Plan mới" : plan.title,
                            count: plan.safeTasks.filter { !$0.isCompleted }.count)
                        .contextMenu {
                            Button(role: .destructive) {
                                planToDelete = plan
                                showDeletePlanConfirm = true
                            } label: { Label("Xoá", systemImage: "trash") }
                        }
                }
            } header: {
                Text("Kế hoạch").font(.caption.weight(.bold))
                    .tracking(0.5).textCase(.uppercase)
                    .foregroundStyle(theme.text2)
            }
        }
        .listStyle(.sidebar)
        .toolbar(removing: .sidebarToggle)
        .safeAreaInset(edge: .bottom) {
            sidebarFooter
        }
    }

    @ViewBuilder
    private func sideRow(_ section: SidebarSection, icon: String, tint: Color,
                         label: String, count: Int?) -> some View {
        HStack(spacing: 8) {
            Image(systemName: icon)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(tint)
                .frame(width: 16)
            Text(label)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(theme.text)
                .lineLimit(1)
            Spacer()
            if let count, count > 0 {
                Text("\(count)")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(theme.text2)
            }
        }
        .tag(section)
    }

    private var sidebarFooter: some View {
        HStack(spacing: 8) {
            Circle()
                .fill(LinearGradient(colors: [theme.accent2, theme.accent],
                                     startPoint: .topLeading, endPoint: .bottomTrailing))
                .frame(width: 28, height: 28)
                .overlay(
                    Text("KH")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(.white)
                )
            VStack(alignment: .leading, spacing: 1) {
                Text("Hero Task")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(theme.text)
                HStack(spacing: 4) {
                    Circle().fill(theme.green).frame(width: 5, height: 5)
                    Text("Đã đồng bộ")
                        .font(.system(size: 11))
                        .foregroundStyle(theme.text2)
                }
            }
            Spacer()
        }
        .padding(.horizontal, 12).padding(.vertical, 8)
        .background(.bar)
    }

    // MARK: - Center pane (Tasks list)

    @ViewBuilder
    private var tasksPane: some View {
        let tasks = filteredTasks()
        let title = sectionTitle()
        let pendingCount = tasks.filter { !$0.isCompleted }.count
        let doneCount = tasks.count - pendingCount
        let totalEst = tasks.filter { !$0.isCompleted }.reduce(0) { $0 + $1.estimatedMinutes }
        let pct = tasks.isEmpty ? 0 : Double(doneCount) / Double(tasks.count)

        VStack(spacing: 0) {
            // Focus banner (only when running/paused)
            if focusService.currentSession != nil {
                MacFocusBanner()
            }

            // Header
            HStack(alignment: .center, spacing: 12) {
                ProgressRing(progress: pct, size: 40, stroke: 4,
                             color: theme.accent,
                             trackColor: theme.dark
                                ? Color.white.opacity(0.08)
                                : Color.black.opacity(0.1)) {
                    Text("\(Int(pct * 100))")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(theme.text)
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.system(size: 22, weight: .heavy))
                        .tracking(-0.5)
                        .foregroundStyle(theme.text)
                    Text("\(doneCount)/\(tasks.count) xong · \(totalEst) phút còn lại")
                        .font(.system(size: 12))
                        .foregroundStyle(theme.text2)
                }

                Spacer()

                Button { showingCapture = true } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "mic.fill")
                            .font(.system(size: 11, weight: .semibold))
                        Text("Nói")
                            .font(.system(size: 12, weight: .semibold))
                        Text("⌘⇧V")
                            .font(.system(size: 10))
                            .opacity(0.85)
                            .padding(.leading, 2)
                    }
                    .foregroundStyle(.white)
                    .padding(.horizontal, 10).padding(.vertical, 6)
                    .background(
                        LinearGradient(colors: [theme.accent2, theme.accent],
                                       startPoint: .topLeading, endPoint: .bottomTrailing),
                        in: RoundedRectangle(cornerRadius: 8, style: .continuous)
                    )
                    .shadow(color: theme.accent.opacity(0.45), radius: 4, y: 1)
                }
                .buttonStyle(.plain)
                .keyboardShortcut("v", modifiers: [.command, .shift])
            }
            .padding(.horizontal, 20).padding(.vertical, 14)
            .background(theme.bg)

            Divider()

            // List
            if tasks.isEmpty {
                VStack(spacing: 10) {
                    Image(systemName: "waveform")
                        .font(.system(size: 36))
                        .foregroundStyle(LinearGradient(
                            colors: [theme.accent, theme.accent2],
                            startPoint: .top, endPoint: .bottom))
                    Text("Chưa có task")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(theme.text)
                    Text("Nhấn ⌘⇧V để bắt đầu nói plan đầu tiên.")
                        .font(.system(size: 12))
                        .foregroundStyle(theme.text2)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(theme.bg)
            } else {
                ScrollView {
                    LazyVStack(spacing: 1) {
                        let pending = tasks.filter { !$0.isCompleted }
                        let done = tasks.filter { $0.isCompleted }
                        ForEach(pending) { t in
                            MacTaskRow(task: t, selected: selectedTaskID == t.id) {
                                selectedTaskID = t.id
                            }
                        }
                        if !done.isEmpty {
                            HStack {
                                Text("Đã xong · \(done.count)")
                                    .font(.caption.weight(.bold))
                                    .tracking(0.5).textCase(.uppercase)
                                    .foregroundStyle(theme.text2)
                                Spacer()
                            }
                            .padding(.horizontal, 14)
                            .padding(.top, 14).padding(.bottom, 4)
                            ForEach(done) { t in
                                MacTaskRow(task: t, selected: selectedTaskID == t.id) {
                                    selectedTaskID = t.id
                                }
                            }
                        }
                    }
                    .padding(.vertical, 6)
                }
                .background(theme.bg)
            }
        }
        .navigationSplitViewColumnWidth(min: 360, ideal: 430, max: 520)
        .onChange(of: selectedSection) { _, _ in
            // auto-select first task of new section
            selectedTaskID = filteredTasks().first?.id
        }
        .onAppear {
            if selectedTaskID == nil { selectedTaskID = filteredTasks().first?.id }
        }
    }

    // MARK: - Detail pane

    @ViewBuilder
    private var detailPane: some View {
        if let id = selectedTaskID,
           let task = filteredTasks().first(where: { $0.id == id }) {
            MacTaskDetail(task: task)
                .id(id) // force refresh on selection change
        } else {
            VStack(spacing: 8) {
                Image(systemName: "sidebar.right")
                    .font(.system(size: 40))
                    .foregroundStyle(theme.text3)
                Text("Chọn một task")
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(theme.text2)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(theme.bg)
        }
    }

    // MARK: - Filtering

    private func filteredTasks() -> [PlanTask] {
        switch selectedSection {
        case .quickToday:
            let cal = Calendar.current
            let start = cal.startOfDay(for: .now)
            let end = cal.date(byAdding: .day, value: 1, to: start)!
            return allTasks().filter { task in
                if let s = task.scheduledDate, s >= start, s < end { return true }
                if let d = task.dueDate, d >= start, d < end { return true }
                if let c = task.completedAt, c >= start, c < end { return true }
                return false
            }.sorted { $0.order < $1.order }
        case .quickWeek:
            let cal = Calendar.current
            let start = cal.startOfDay(for: .now)
            let end = cal.date(byAdding: .day, value: 7, to: start)!
            return allTasks().filter { task in
                if let s = task.scheduledDate, s >= start, s < end { return true }
                if let d = task.dueDate, d >= start, d < end { return true }
                return false
            }.sorted { $0.order < $1.order }
        case .quickHighPriority:
            return allTasks().filter { $0.priority == .high && !$0.isCompleted }
                .sorted { $0.order < $1.order }
        case .quickCompleted:
            return allTasks().filter { $0.isCompleted }
                .sorted { ($0.completedAt ?? .distantPast) > ($1.completedAt ?? .distantPast) }
        case .plan(let pid):
            guard let plan = plans.first(where: { $0.id == pid }) else { return [] }
            return plan.sortedTasks
        }
    }

    private func allTasks() -> [PlanTask] {
        plans.flatMap { $0.safeTasks }
    }

    private func sectionTitle() -> String {
        switch selectedSection {
        case .quickToday: return "Hôm nay"
        case .quickWeek: return "Tuần này"
        case .quickHighPriority: return "Ưu tiên cao"
        case .quickCompleted: return "Đã xong"
        case .plan(let pid):
            return plans.first(where: { $0.id == pid })?.title ?? "Plan"
        }
    }
}

// MARK: - Task row (Mac)

private struct MacTaskRow: View {
    @Bindable var task: PlanTask
    let selected: Bool
    let onTap: () -> Void
    @Environment(\.vpTheme) private var theme

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Button {
                task.isCompleted.toggle()
                task.completedAt = task.isCompleted ? .now : nil
            } label: {
                ZStack {
                    Circle()
                        .stroke(task.isCompleted ? Color.clear : theme.text3, lineWidth: 1.5)
                        .frame(width: 18, height: 18)
                    if task.isCompleted {
                        Circle().fill(theme.green).frame(width: 18, height: 18)
                        Image(systemName: "checkmark")
                            .font(.system(size: 9, weight: .heavy))
                            .foregroundStyle(.white)
                    }
                }
            }
            .buttonStyle(.plain)
            .padding(.top, 2)

            VStack(alignment: .leading, spacing: 4) {
                Text(task.title)
                    .font(.system(size: 13, weight: .medium))
                    .strikethrough(task.isCompleted)
                    .foregroundStyle(task.isCompleted ? theme.text2 : theme.text)
                    .lineLimit(1)
                HStack(spacing: 8) {
                    PriorityChip(priority: task.priority)
                    if task.estimatedMinutes > 0 {
                        HStack(spacing: 3) {
                            Image(systemName: "clock")
                                .font(.system(size: 9, weight: .semibold))
                            Text("\(task.estimatedMinutes)p")
                                .font(.system(size: 11, weight: .medium))
                        }
                        .foregroundStyle(theme.text2)
                    }
                    if let due = task.dueDate {
                        Text("· \(due.formatted(.dateTime.hour().minute()))")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(theme.text2)
                    }
                }
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, 9)
        .padding(.leading, selected ? 8 : 10)
        .padding(.trailing, 10)
        .background(
            HStack(spacing: 0) {
                Rectangle()
                    .fill(selected ? theme.accent : .clear)
                    .frame(width: 2)
                Rectangle()
                    .fill(selected
                          ? (theme.dark ? Color.white.opacity(0.05) : Color.black.opacity(0.04))
                          : .clear)
            }
        )
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        .padding(.horizontal, 8)
        .opacity(task.isCompleted ? 0.55 : 1)
        .contentShape(Rectangle())
        .onTapGesture { onTap() }
    }
}

// MARK: - Detail (Mac)

private struct MacTaskDetail: View {
    @Bindable var task: PlanTask
    @Environment(\.vpTheme) private var theme
    @Environment(FocusSessionService.self) private var focusService
    @Environment(\.modelContext) private var modelContext

    @State private var eventKit = EventKitService()
    @State private var alertTitle = ""
    @State private var alertBody = ""
    @State private var showAlert = false
    @State private var showDeleteTaskConfirm = false

    var body: some View {
        VStack(spacing: 0) {
            // Toolbar
            HStack {
                Spacer()
                ToolbarSquare(icon: task.isCompleted ? "checkmark.circle.fill" : "checkmark") {
                    task.isCompleted.toggle()
                    task.completedAt = task.isCompleted ? .now : nil
                }
                ToolbarSquare(icon: "calendar.badge.plus") {
                    Task { await addToCalendar() }
                }
                .help(task.dueDate == nil ? "Task cần có dueDate để thêm vào Calendar" : "Thêm vào Calendar")
                ToolbarSquare(icon: "trash") {
                    showDeleteTaskConfirm = true
                }
                Spacer().frame(width: 6)
                Button {
                    focusService.start(task: task,
                                       plannedMinutes: max(15, min(task.estimatedMinutes, 60)))
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "play.fill")
                            .font(.system(size: 10, weight: .bold))
                        Text("Focus")
                            .font(.system(size: 12, weight: .semibold))
                    }
                    .foregroundStyle(.white)
                    .padding(.horizontal, 10).padding(.vertical, 5)
                    .background(theme.accent, in: RoundedRectangle(cornerRadius: 7, style: .continuous))
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 14).padding(.vertical, 8)
            .background(theme.bg)
            Divider()

            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    HStack(spacing: 5) {
                        Image(systemName: "waveform")
                            .font(.system(size: 11, weight: .semibold))
                        Text("CHI TIẾT TASK")
                            .font(.system(size: 11, weight: .bold))
                            .tracking(0.5)
                    }
                    .foregroundStyle(theme.accent)
                    .padding(.bottom, 8)

                    TextField("Tên task", text: $task.title, axis: .vertical)
                        .font(.system(size: 28, weight: .heavy))
                        .tracking(-0.7)
                        .foregroundStyle(theme.text)
                        .lineLimit(1...3)
                        .padding(.bottom, 14)

                    LazyVGrid(columns: [
                        GridItem(.flexible(), spacing: 8),
                        GridItem(.flexible(), spacing: 8)
                    ], alignment: .leading, spacing: 8) {
                        MetaChip(label: "Ưu tiên", value: task.priority.label,
                                 valueColor: theme.priorityColors(task.priority).fg)
                        MetaChip(label: "Dự kiến",
                                 value: task.estimatedMinutes > 0 ? "\(task.estimatedMinutes) phút" : "—")
                        if let due = task.dueDate {
                            MetaChip(label: "Hẹn",
                                     value: due.formatted(.dateTime.day().month().hour().minute()))
                        }
                        if let plan = task.plan {
                            MetaChip(label: "Kế hoạch", value: plan.title)
                        }
                    }
                    .padding(.bottom, 22)

                    SectionTitleMac(text: "Ghi chú")
                    TextField("Ghi chú thêm…", text: $task.notes, axis: .vertical)
                        .textFieldStyle(.plain)
                        .font(.system(size: 14))
                        .foregroundStyle(theme.text)
                        .lineLimit(3...10)
                        .padding(16)
                        .background(theme.card, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .stroke(theme.sep, lineWidth: 0.5)
                        )
                        .padding(.bottom, 22)

                    if let plan = task.plan, !plan.voiceTranscript.isEmpty {
                        SectionTitleMac(text: "Bản ghi gốc")
                        Text("\u{201C}\(plan.voiceTranscript)\u{201D}")
                            .font(.system(size: 13))
                            .italic()
                            .foregroundStyle(theme.text2)
                            .lineSpacing(4)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(14)
                            .background(
                                (theme.dark ? Color.white.opacity(0.06) : Color.black.opacity(0.04)),
                                in: RoundedRectangle(cornerRadius: 12, style: .continuous)
                            )
                    }
                }
                .padding(.horizontal, 36).padding(.top, 28).padding(.bottom, 40)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .background(theme.bg)
        }
        .alert(alertTitle, isPresented: $showAlert) {
            Button("OK") { }
        } message: { Text(alertBody) }
        .confirmationDialog("Xoá task?", isPresented: $showDeleteTaskConfirm, titleVisibility: .visible) {
            Button("Xoá", role: .destructive) { modelContext.delete(task) }
            Button("Huỷ", role: .cancel) { }
        } message: {
            Text("'\(task.title)' sẽ bị xoá vĩnh viễn.")
        }
    }

    // MARK: - Calendar export
    @MainActor
    private func addToCalendar() async {
        do {
            try await eventKit.addToCalendar(task: task)
            alertTitle = "Đã thêm vào Calendar"
            alertBody = "'\(task.title)' đã được thêm vào lịch."
        } catch {
            alertTitle = "Lỗi"
            alertBody = error.localizedDescription
        }
        showAlert = true
    }
}

private struct ToolbarSquare: View {
    let icon: String
    let action: () -> Void
    @Environment(\.vpTheme) private var theme
    var body: some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(theme.text2)
                .frame(width: 26, height: 22)
        }
        .buttonStyle(.plain)
    }
}

private struct MetaChip: View {
    let label: String
    let value: String
    var valueColor: Color? = nil
    @Environment(\.vpTheme) private var theme
    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label.uppercased())
                .font(.system(size: 9, weight: .semibold))
                .tracking(0.4)
                .foregroundStyle(theme.text2)
                .lineLimit(1)
            Text(value)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(valueColor ?? theme.text)
                .lineLimit(1)
                .truncationMode(.tail)
        }
        .padding(.horizontal, 10).padding(.vertical, 7)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(theme.card, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .stroke(theme.sep, lineWidth: 0.5)
        )
    }
}

private struct SectionTitleMac: View {
    let text: String
    @Environment(\.vpTheme) private var theme
    var body: some View {
        Text(text.uppercased())
            .font(.system(size: 11, weight: .bold))
            .tracking(0.5)
            .foregroundStyle(theme.text2)
            .padding(.bottom, 8)
    }
}

/// MARK: - Focus banner (Mac)
//
// Gradient banner at top of tasks pane with breathing dot, task title, countdown, stop button.
// On stop: shows alert to optionally mark task done, then clears session so banner hides.
private struct MacFocusBanner: View {
    @Environment(\.vpTheme) private var theme
    @Environment(FocusSessionService.self) private var focusService
    @Environment(\.modelContext) private var modelContext
    @State private var breathe = false
    @State private var showEndAlert = false

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { _ in
            HStack(spacing: 12) {
                // Breathing dot
                ZStack {
                    Circle().fill(.white.opacity(0.25)).frame(width: 22, height: 22)
                    Circle().fill(.white).frame(width: 8, height: 8)
                        .scaleEffect(breathe ? 1.3 : 1.0)
                        .opacity(breathe ? 0.5 : 1.0)
                        .animation(.easeInOut(duration: 1.4).repeatForever(autoreverses: true),
                                   value: breathe)
                }

                VStack(alignment: .leading, spacing: 1) {
                    Text(focusService.currentSession?.task?.title ?? "Đang tập trung")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                    Text(bannerSubtitle)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(.white.opacity(0.8))
                }

                Spacer()

                Text(timeString())
                    .font(.system(size: 17, weight: .bold).monospacedDigit())
                    .foregroundStyle(.white)

                Button {
                    focusService.stop()
                    showEndAlert = true
                } label: {
                    Image(systemName: "stop.fill")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(width: 26, height: 26)
                        .background(Color.white.opacity(0.2), in: Circle())
                }
                .buttonStyle(.plain)
                .help("Dừng phiên focus")
            }
            .padding(.horizontal, 16).padding(.vertical, 10)
            .background(
                LinearGradient(colors: [theme.accent2, theme.accent],
                               startPoint: .leading, endPoint: .trailing)
            )
        }
        .onAppear { breathe = true }
        // End-session alert — shown OUTSIDE TimelineView so state updates propagate correctly
        .alert("Phiên focus kết thúc", isPresented: $showEndAlert) {
            Button("Đánh dấu task xong") {
                if let session = focusService.currentSession {
                    session.task?.isCompleted = true
                    session.task?.completedAt = .now
                    try? modelContext.save()
                }
                focusService.clearSession()
            }
            Button("Chỉ dừng", role: .cancel) {
                focusService.clearSession()
            }
        } message: {
            if let s = focusService.currentSession {
                Text("Bạn đã focus \(s.actualMinutes)/\(s.plannedMinutes) phút. Đánh dấu task '\(s.task?.title ?? "")' là hoàn thành không?")
            } else {
                Text("Phiên focus đã kết thúc.")
            }
        }
    }

    private var bannerSubtitle: String {
        if case .paused = focusService.state { return "Đã tạm dừng" }
        return "Tập trung · còn \(remainingString())"
    }

    private func timeString() -> String {
        let s = max(0, focusService.plannedSeconds - focusService.elapsedSeconds)
        return String(format: "%02d:%02d", s / 60, s % 60)
    }

    private func remainingString() -> String {
        let m = max(0, (focusService.plannedSeconds - focusService.elapsedSeconds) / 60)
        return "\(m) phút"
    }
}

// MARK: - Capture sheet (v2 MacCaptureOverlay)
//
// 620-wide glass dialog mirroring `mac-app.jsx → MacCaptureOverlay`.
// States: idle → recording → done → creating.
struct MacCaptureSheet: View {
    var onCreated: (Plan.ID?) -> Void = { _ in }

    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Environment(\.vpTheme) private var theme

    enum CaptureState { case idle, recording, done, creating }

    @State private var recognizer = SpeechRecognizer()
    @State private var state: CaptureState = .idle
    @State private var editedTranscript: String = ""
    @State private var inputMode: NewPlanSheet.InputMode = .voice
    @State private var textInput: String = ""
    @State private var errorMessage: String?
    @State private var pulse: Bool = false

    private let generator: any PlanGenerator = PlanGeneratorFactory.make()

    private var currentTranscript: String {
        if inputMode == .text { return textInput }
        return editedTranscript.isEmpty ? recognizer.transcript : editedTranscript
    }

    var body: some View {
        ZStack {
            (theme.dark ? Color.black.opacity(0.4) : Color.black.opacity(0.25))
                .ignoresSafeArea()
                .onTapGesture {
                    if state != .recording && state != .creating { close() }
                }

            VStack(spacing: 0) {
                header
                Divider().opacity(0.4)
                bodyArea
                Divider().opacity(0.4)
                footer
            }
            .frame(width: 620)
            .background(.ultraThinMaterial,
                        in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .stroke(theme.dark ? Color.white.opacity(0.08) : Color.black.opacity(0.06),
                            lineWidth: 0.5)
            )
            .shadow(color: Color.black.opacity(0.25), radius: 30, y: 12)
            .padding(40)
        }
        .onChange(of: recognizer.errorMessage) { _, new in
            if let new { errorMessage = new }
        }
        .onAppear { editedTranscript = "" }
    }

    // MARK: Header
    private var header: some View {
        HStack(spacing: 10) {
            Image(systemName: "waveform")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(theme.accent)
            Text("Plan nhanh")
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(theme.text)
            Text("⌘⇧V")
                .font(.system(size: 10, weight: .semibold))
                .padding(.horizontal, 6).padding(.vertical, 2)
                .background(theme.dark ? Color.white.opacity(0.1) : Color.black.opacity(0.06),
                            in: RoundedRectangle(cornerRadius: 4, style: .continuous))
                .foregroundStyle(theme.text2)

            Spacer()

            // Mode toggle
            Picker("", selection: $inputMode) {
                Image(systemName: "mic.fill").tag(NewPlanSheet.InputMode.voice)
                Image(systemName: "keyboard").tag(NewPlanSheet.InputMode.text)
            }
            .pickerStyle(.segmented)
            .frame(width: 84)
            .disabled(state == .recording || state == .creating)
            .onChange(of: inputMode) { _, new in
                if new == .text {
                    recognizer.stopRecording()
                    state = .idle
                    textInput = recognizer.transcript
                } else {
                    textInput = ""
                }
            }

            Button {
                close()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(theme.text2)
                    .frame(width: 22, height: 22)
                    .background(theme.dark ? Color.white.opacity(0.05) : Color.black.opacity(0.04),
                                in: Circle())
            }
            .buttonStyle(.plain)
            .keyboardShortcut(.escape, modifiers: [])
            .disabled(state == .creating)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }

    // MARK: Body
    @ViewBuilder
    private var bodyArea: some View {
        if inputMode == .text {
            textBody
        } else {
            voiceBody
        }
    }

    private var voiceBody: some View {
        VStack(spacing: 18) {
            ZStack {
                // Concentric pulse rings (animated when recording)
                ForEach(0..<3, id: \.self) { i in
                    Circle()
                        .stroke(theme.accent.opacity(state == .recording ? 0.35 - Double(i) * 0.1 : 0.0),
                                lineWidth: 2)
                        .frame(width: 110 + CGFloat(i * 36),
                               height: 110 + CGFloat(i * 36))
                        .scaleEffect(pulse ? 1.08 : 1.0)
                        .animation(
                            .easeInOut(duration: 1.6)
                                .repeatForever(autoreverses: true)
                                .delay(Double(i) * 0.25),
                            value: pulse
                        )
                }

                Button {
                    Task { await toggleRecording() }
                } label: {
                    ZStack {
                        Circle()
                            .fill(LinearGradient(
                                colors: state == .recording
                                    ? [theme.red, theme.orange]
                                    : [theme.accent2, theme.accent],
                                startPoint: .topLeading, endPoint: .bottomTrailing))
                            .frame(width: 96, height: 96)
                            .shadow(color: (state == .recording ? theme.red : theme.accent).opacity(0.5),
                                    radius: 18)
                        Image(systemName: state == .recording ? "stop.fill" : "mic.fill")
                            .font(.system(size: 34, weight: .bold))
                            .foregroundStyle(.white)
                    }
                }
                .buttonStyle(.plain)
                .disabled(state == .creating)
            }
            .frame(height: 200)

            Text(statusLine)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(theme.text2)
                .multilineTextAlignment(.center)

            // Transcript area (editable when state == .done)
            transcriptCard
        }
        .padding(.horizontal, 26)
        .padding(.vertical, 22)
        .frame(minHeight: 360)
    }

    @ViewBuilder
    private var transcriptCard: some View {
        if !recognizer.transcript.isEmpty || state == .done {
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("BẢN GHI")
                        .font(.system(size: 10, weight: .bold))
                        .tracking(0.5)
                        .foregroundStyle(theme.text2)
                    Spacer()
                    if state == .done {
                        Text("\u{2022} Có thể chỉnh sửa")
                            .font(.system(size: 10))
                            .foregroundStyle(theme.text3)
                    }
                }
                if state == .done {
                    TextEditor(text: $editedTranscript)
                        .font(.system(size: 13))
                        .scrollContentBackground(.hidden)
                        .frame(minHeight: 60, maxHeight: 110)
                        .padding(8)
                        .background(theme.dark ? Color.white.opacity(0.04) : Color.black.opacity(0.03),
                                    in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                } else {
                    Text(recognizer.transcript)
                        .font(.system(size: 13))
                        .foregroundStyle(theme.text)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(10)
                        .background(theme.dark ? Color.white.opacity(0.04) : Color.black.opacity(0.03),
                                    in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                }
            }
        } else {
            Text("VD: \"Mai gọi supplier in ấn, chuẩn bị design Tết, họp team 2h chiều\"")
                .font(.system(size: 12))
                .italic()
                .foregroundStyle(theme.text3)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 30)
        }
    }

    private var textBody: some View {
        VStack(spacing: 12) {
            ZStack(alignment: .topLeading) {
                TextEditor(text: $textInput)
                    .font(.system(size: 14))
                    .scrollContentBackground(.hidden)
                    .frame(minHeight: 200)
                    .padding(12)
                    .background(theme.dark ? Color.white.opacity(0.04) : Color.black.opacity(0.03),
                                in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                if textInput.isEmpty {
                    Text("Gõ việc cần làm. VD: \"Mai gọi supplier, họp team 2h chiều...\"")
                        .font(.system(size: 14))
                        .foregroundStyle(theme.text3)
                        .padding(.horizontal, 18).padding(.vertical, 20)
                        .allowsHitTesting(false)
                }
            }
        }
        .padding(.horizontal, 26).padding(.vertical, 22)
        .frame(minHeight: 360)
    }

    // MARK: Footer
    private var footer: some View {
        HStack(spacing: 10) {
            if let errorMessage {
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(theme.red)
                Text(errorMessage)
                    .font(.system(size: 12))
                    .foregroundStyle(theme.red)
                    .lineLimit(2)
            }

            Spacer()

            if inputMode == .voice && state == .done {
                Button {
                    Task {
                        editedTranscript = ""
                        recognizer.transcript = ""
                        state = .idle
                        await toggleRecording()
                    }
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "arrow.counterclockwise")
                            .font(.system(size: 11, weight: .semibold))
                        Text("Ghi lại")
                            .font(.system(size: 12, weight: .semibold))
                    }
                    .foregroundStyle(theme.text)
                    .padding(.horizontal, 12).padding(.vertical, 7)
                    .background(theme.dark ? Color.white.opacity(0.06) : Color.black.opacity(0.05),
                                in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                }
                .buttonStyle(.plain)
            }

            Button {
                Task { await generate() }
            } label: {
                HStack(spacing: 6) {
                    if state == .creating {
                        ProgressView().controlSize(.small).tint(.white)
                    } else {
                        Image(systemName: "sparkles")
                            .font(.system(size: 12, weight: .bold))
                    }
                    Text(state == .creating ? "Đang tạo…" : "Tạo plan")
                        .font(.system(size: 13, weight: .semibold))
                }
                .foregroundStyle(.white)
                .padding(.horizontal, 14).padding(.vertical, 8)
                .background(
                    LinearGradient(colors: [theme.accent2, theme.accent],
                                   startPoint: .topLeading, endPoint: .bottomTrailing),
                    in: RoundedRectangle(cornerRadius: 9, style: .continuous)
                )
                .shadow(color: theme.accent.opacity(0.4), radius: 6, y: 2)
                .opacity(canGenerate ? 1 : 0.45)
            }
            .buttonStyle(.plain)
            .disabled(!canGenerate)
            .keyboardShortcut(.return, modifiers: [.command])
        }
        .padding(.horizontal, 16).padding(.vertical, 12)
    }

    private var canGenerate: Bool {
        guard state != .creating, state != .recording else { return false }
        return !currentTranscript.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private var statusLine: String {
        switch state {
        case .idle: return "Nhấn mic để bắt đầu nói"
        case .recording: return "Đang nghe… nhấn stop khi xong"
        case .done: return "Đã xong. Chỉnh sửa nếu cần rồi tạo plan."
        case .creating: return "Đang phân tích bằng AI…"
        }
    }

    // MARK: Actions
    @MainActor
    private func toggleRecording() async {
        if recognizer.isRecording {
            recognizer.stopRecording()
            state = .done
            editedTranscript = recognizer.transcript
            pulse = false
        } else {
            errorMessage = nil
            recognizer.transcript = ""
            editedTranscript = ""
            await recognizer.startRecording()
            state = .recording
            pulse = true
        }
    }

    @MainActor
    private func generate() async {
        let input = currentTranscript.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !input.isEmpty else { return }
        state = .creating
        errorMessage = nil
        do {
            let generated = try await generator.generate(fromTranscript: input)
            let plan = Plan(title: generated.title, voiceTranscript: input)
            modelContext.insert(plan)

            let today = Calendar.current.startOfDay(for: .now)
            for (idx, t) in generated.tasks.enumerated() {
                let priority = TaskPriority(rawValue: t.priority.lowercased()) ?? .medium
                let due = t.dueDate.flatMap(parseDate)
                let scheduled: Date? = (due == nil) ? today : nil
                let pt = PlanTask(
                    title: t.title,
                    priority: priority,
                    estimatedMinutes: t.estimatedMinutes,
                    dueDate: due,
                    scheduledDate: scheduled,
                    notes: t.notes ?? "",
                    order: idx
                )
                pt.plan = plan
                modelContext.insert(pt)
            }
            try modelContext.save()
            let newID = plan.id
            onCreated(newID)
            close()
        } catch {
            errorMessage = error.localizedDescription
            state = .done
        }
    }

    private func close() {
        recognizer.stopRecording()
        pulse = false
        dismiss()
    }

    private func parseDate(_ s: String) -> Date? {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        for fmt in ["yyyy-MM-dd HH:mm", "yyyy-MM-dd'T'HH:mm", "yyyy-MM-dd"] {
            f.dateFormat = fmt
            if let d = f.date(from: s) { return d }
        }
        return nil
    }
}
#endif
