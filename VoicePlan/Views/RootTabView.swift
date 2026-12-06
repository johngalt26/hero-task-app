import SwiftUI

struct RootTabView: View {
    @State private var tab: GlassTab = .today
    @State private var showingNewPlan = false
    @State private var dataVersion = UUID()
    @Environment(\.vpTheme) private var theme
    @Environment(FocusSessionService.self) private var focusService

    var body: some View {
        ZStack(alignment: .bottom) {
            theme.bg.ignoresSafeArea()

            Group {
                switch tab {
                case .today:
                    TodayView(dataVersion: dataVersion,
                              onNewPlan: { showingNewPlan = true })
                case .plans:
                    NavigationStack { PlanListView() }
                case .settings:
                    NavigationStack { SettingsView() }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .safeAreaInset(edge: .top, spacing: 0) {
                // Focus banner sits at very top when a session is running/paused
                if focusService.currentSession != nil {
                    IOSFocusBanner()
                        .transition(.move(edge: .top).combined(with: .opacity))
                }
            }
            .safeAreaInset(edge: .bottom) {
                Color.clear.frame(height: 76)
            }

            GlassTabBar(active: $tab, onPlus: { showingNewPlan = true })
        }
        .sheet(isPresented: $showingNewPlan, onDismiss: { dataVersion = UUID() }) {
            NewPlanSheet()
        }
        .animation(.snappy(duration: 0.3), value: focusService.currentSession != nil)
    }
}

// MARK: - iOS Focus Banner
// Gradient strip below the status bar: breathing dot + task title + countdown + stop.
// Tap stop → shows FocusTimerView end-sheet so user can mark task done / add voice note.
private struct IOSFocusBanner: View {
    @Environment(\.vpTheme) private var theme
    @Environment(FocusSessionService.self) private var focusService
    @Environment(\.modelContext) private var modelContext
    @State private var breathe = false
    @State private var showEndAlert = false

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { _ in
            HStack(spacing: 10) {
                // Breathing dot
                ZStack {
                    Circle().fill(.white.opacity(0.2)).frame(width: 18, height: 18)
                    Circle().fill(.white).frame(width: 7, height: 7)
                        .scaleEffect(breathe ? 1.35 : 1.0)
                        .opacity(breathe ? 0.5 : 1.0)
                        .animation(.easeInOut(duration: 1.4).repeatForever(autoreverses: true),
                                   value: breathe)
                }

                VStack(alignment: .leading, spacing: 1) {
                    Text(focusService.currentSession?.task?.title ?? "Đang tập trung")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                    Text(stateLabel)
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(.white.opacity(0.75))
                }

                Spacer()

                Text(countdown)
                    .font(.system(size: 15, weight: .bold).monospacedDigit())
                    .foregroundStyle(.white)

                Button {
                    focusService.stop()
                    showEndAlert = true
                } label: {
                    Image(systemName: "stop.fill")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(width: 24, height: 24)
                        .background(Color.white.opacity(0.2), in: Circle())
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .background(
                LinearGradient(colors: [theme.accent2, theme.accent],
                               startPoint: .leading, endPoint: .trailing)
            )
        }
        .onAppear { breathe = true }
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
                Text("Bạn đã focus \(s.actualMinutes)/\(s.plannedMinutes) phút.")
            }
        }
    }

    private var countdown: String {
        let remaining = max(0, focusService.plannedSeconds - focusService.elapsedSeconds)
        return String(format: "%02d:%02d", remaining / 60, remaining % 60)
    }

    private var stateLabel: String {
        if case .paused = focusService.state { return "Tạm dừng" }
        return "Tập trung · còn \(max(0, (focusService.plannedSeconds - focusService.elapsedSeconds) / 60)) phút"
    }
}

#Preview {
    RootTabView()
        .modelContainer(for: [Plan.self, PlanTask.self], inMemory: true)
}
