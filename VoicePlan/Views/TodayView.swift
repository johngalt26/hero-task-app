import SwiftUI
import SwiftData

struct TodayView: View {
    var dataVersion: UUID = UUID()
    var onNewPlan: () -> Void

    @Environment(\.modelContext) private var modelContext
    @Environment(\.vpTheme) private var theme
    @State private var provider: TodayProvider?
    @State private var refreshTrigger = UUID()

    var body: some View {
        Group {
            if let provider {
                content(provider: provider)
            } else {
                ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .background(theme.bg.ignoresSafeArea())
        .onAppear {
            if provider == nil {
                provider = TodayProvider(context: modelContext)
            }
            refreshTrigger = UUID()
        }
        .onChange(of: dataVersion) { _, _ in
            refreshTrigger = UUID()
        }
    }

    @ViewBuilder
    private func content(provider: TodayProvider) -> some View {
        // V2 design: pending + completed only (no separate "overdue" section).
        // Overdue tasks are shown inline with red due-date label inside their row.
        let overdue = provider.overdue()
        let due = provider.dueToday()
        let pending = (overdue + due)
        let done = provider.completedToday()
        let total = pending.count + done.count
        let progress = total == 0 ? 0 : Double(done.count) / Double(total)
        let remainingMinutes = pending.reduce(0) { $0 + $1.estimatedMinutes }

        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                header
                    .padding(.horizontal, 20)
                    .padding(.top, 8)
                    .padding(.bottom, 18)

                if total == 0 {
                    EmptyToday(onTapMic: onNewPlan)
                        .frame(maxWidth: .infinity)
                        .padding(.top, 40)
                } else {
                    progressCard(done: done.count, total: total,
                                 pct: progress, remainingMinutes: remainingMinutes,
                                 pendingCount: pending.count)
                        .padding(.horizontal, 16)
                        .padding(.bottom, 18)

                    VStack(alignment: .leading, spacing: 8) {
                        Text("Việc hôm nay")
                            .font(.system(size: 22, weight: .bold))
                            .tracking(-0.4)
                            .foregroundStyle(theme.text)
                            .padding(.horizontal, 4)
                            .padding(.top, 6)
                            .padding(.bottom, 10)

                        VStack(spacing: 8) {
                            ForEach(pending) { task in
                                TaskRowView(task: task, onChange: { refreshTrigger = UUID() })
                            }
                        }

                        if !done.isEmpty {
                            Text("Đã xong")
                                .font(.caption.weight(.semibold))
                                .tracking(0.4)
                                .foregroundStyle(theme.text2)
                                .textCase(.uppercase)
                                .padding(.horizontal, 4)
                                .padding(.top, 22)
                                .padding(.bottom, 8)

                            VStack(spacing: 8) {
                                ForEach(done) { task in
                                    TaskRowView(task: task, onChange: { refreshTrigger = UUID() })
                                }
                            }
                        }
                    }
                    .padding(.horizontal, 16)
                }
            }
            .padding(.bottom, 100) // room for floating tab bar
            .id(refreshTrigger)
        }
    }

    private var header: some View {
        HStack(alignment: .top, spacing: 16) {
            VStack(alignment: .leading, spacing: 4) {
                Text(dateString().uppercased())
                    .font(.system(size: 13, weight: .semibold))
                    .tracking(0.5)
                    .foregroundStyle(theme.text2)
                Text(greeting())
                    .font(.system(size: 32, weight: .heavy))
                    .tracking(-0.8)
                    .lineLimit(1)
                    .foregroundStyle(theme.text)
            }
            Spacer(minLength: 0)
            StreakPill(count: 12)
                .padding(.top, 18)
        }
    }

    private func progressCard(done: Int, total: Int, pct: Double,
                              remainingMinutes: Int, pendingCount: Int) -> some View {
        HStack(spacing: 16) {
            ProgressRing(progress: pct, size: 64, stroke: 7,
                         color: theme.accent,
                         trackColor: theme.dark
                            ? Color.white.opacity(0.08)
                            : Color.black.opacity(0.08)) {
                Text("\(Int(pct * 100))%")
                    .font(.system(size: 16, weight: .bold))
                    .tracking(-0.4)
                    .foregroundStyle(theme.text)
            }

            VStack(alignment: .leading, spacing: 2) {
                Text("\(done) / \(total) việc xong")
                    .font(.system(size: 15, weight: .semibold))
                    .tracking(-0.24)
                    .foregroundStyle(theme.text)
                Text("Còn \(pendingCount) việc · dự kiến \(remainingMinutes) phút")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(theme.text2)
            }
            Spacer(minLength: 0)
        }
        .padding(18)
        .background(theme.card, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(theme.dark ? Color.white.opacity(0.06) : .clear, lineWidth: 0.5)
        )
        .shadow(color: theme.dark ? .clear : Color.black.opacity(0.04), radius: 2, y: 1)
    }

    private func dateString() -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "vi_VN")
        f.dateFormat = "EEEE, d 'tháng' M"
        return f.string(from: .now)
    }

    private func greeting() -> String {
        let h = Calendar.current.component(.hour, from: .now)
        switch h {
        case 5..<12: return "Chào buổi sáng"
        case 12..<17: return "Chào buổi chiều"
        default: return "Chào buổi tối"
        }
    }
}

// V2 task row: each row is its own rounded card (not wrapped in a shared GlassCard).
struct TaskRowView: View {
    @Bindable var task: PlanTask
    var onChange: () -> Void

    @Environment(\.vpTheme) private var theme
    @State private var presentingFocus = false

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            checkbox

            VStack(alignment: .leading, spacing: 6) {
                Text(task.title)
                    .font(.system(size: 16, weight: .medium))
                    .tracking(-0.24)
                    .strikethrough(task.isCompleted)
                    .foregroundStyle(task.isCompleted ? theme.text2 : theme.text)
                    .lineLimit(1)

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
                            Text(due.formatted(.dateTime.hour().minute()))
                                .font(.system(size: 12, weight: .medium))
                                .foregroundStyle(due < .now && !task.isCompleted ? theme.red : theme.text2)
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
            .onTapGesture { presentingFocus = true }

            if !task.isCompleted {
                Button { presentingFocus = true } label: {
                    Image(systemName: "play.circle.fill")
                        .font(.system(size: 30))
                        .foregroundStyle(theme.accent)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .background(theme.card, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(theme.dark ? Color.white.opacity(0.06) : .clear, lineWidth: 0.5)
        )
        .shadow(color: theme.dark ? .clear : Color.black.opacity(0.04), radius: 2, y: 1)
        .opacity(task.isCompleted ? 0.55 : 1)
        .sheet(isPresented: $presentingFocus) {
            FocusTimerView(task: task)
        }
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

#Preview {
    TodayView(onNewPlan: {})
        .modelContainer(for: [Plan.self, PlanTask.self], inMemory: true)
}
