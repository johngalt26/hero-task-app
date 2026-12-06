import Foundation
import SwiftData
import UserNotifications
#if canImport(UIKit)
import UIKit
#endif

@Observable
final class FocusSessionService {
    enum State {
        case idle
        case running
        case paused(at: Date)
    }

    var state: State = .idle
    var currentSession: TaskSession?

    private let modelContext: ModelContext
    private var pauseDuration: TimeInterval = 0

    init(modelContext: ModelContext) {
        self.modelContext = modelContext
    }

    // MARK: - Computed

    var elapsedSeconds: Int {
        guard let session = currentSession else { return 0 }
        if case .paused(let at) = state {
            return Int(at.timeIntervalSince(session.startedAt) - pauseDuration)
        }
        return Int(Date.now.timeIntervalSince(session.startedAt) - pauseDuration)
    }

    var plannedSeconds: Int {
        (currentSession?.plannedMinutes ?? 0) * 60
    }

    var isOvertime: Bool { elapsedSeconds > plannedSeconds }

    var progress: Double {
        guard plannedSeconds > 0 else { return 0 }
        return min(1.0, Double(elapsedSeconds) / Double(plannedSeconds))
    }

    // MARK: - Controls

    func start(task: PlanTask, plannedMinutes: Int) {
        guard case .idle = state else { return }
        let session = TaskSession(task: task, plannedMinutes: plannedMinutes, startedAt: .now)
        modelContext.insert(session)
        try? modelContext.save()
        currentSession = session
        pauseDuration = 0
        state = .running
        requestNotificationPermission()
        scheduleEndNotification()
        setIdleTimerDisabled(true)
    }

    func pause() {
        guard case .running = state else { return }
        state = .paused(at: .now)
        cancelEndNotification()
    }

    func resume() {
        guard case .paused(let at) = state else { return }
        let idle = Date.now.timeIntervalSince(at)
        if idle > 30 * 60 {
            stop(auto: true)
            return
        }
        pauseDuration += idle
        state = .running
        scheduleEndNotification()
    }

    func stop(auto: Bool = false) {
        guard let session = currentSession else { return }
        let elapsed = elapsedSeconds
        session.endedAt = .now
        session.actualMinutes = max(1, elapsed / 60)
        session.task?.actualMinutes += session.actualMinutes
        cancelEndNotification()
        try? modelContext.save()
        state = .idle
        pauseDuration = 0
        setIdleTimerDisabled(false)
        // currentSession kept alive for SessionEndView; cleared on sheet dismiss
    }

    func clearSession() {
        currentSession = nil
    }

    // MARK: - Crash recovery

    func recoverIfNeeded() {
        guard currentSession == nil, case .idle = state else { return }
        let descriptor = FetchDescriptor<TaskSession>(
            predicate: #Predicate { $0.endedAt == nil }
        )
        guard let orphan = (try? modelContext.fetch(descriptor))?.first else { return }
        let elapsed = Date.now.timeIntervalSince(orphan.startedAt)
        let plannedSec = TimeInterval(orphan.plannedMinutes * 60)
        currentSession = orphan
        if elapsed >= plannedSec {
            stop(auto: true)
        } else {
            state = .running
            scheduleEndNotification()
            setIdleTimerDisabled(true)
        }
    }

    // MARK: - Notifications

    private func requestNotificationPermission() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { _, _ in }
    }

    private func scheduleEndNotification() {
        guard let session = currentSession else { return }
        cancelEndNotification()
        let remaining = TimeInterval(session.plannedMinutes * 60) - TimeInterval(elapsedSeconds)
        guard remaining > 0 else { return }

        let content = UNMutableNotificationContent()
        content.title = "Hết giờ focus!"
        if let taskTitle = session.task?.title {
            content.body = "\(taskTitle) — \(session.plannedMinutes) phút đã xong."
        } else {
            content.body = "\(session.plannedMinutes) phút focus đã hoàn thành."
        }
        content.sound = .default

        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: remaining, repeats: false)
        let request = UNNotificationRequest(
            identifier: session.id.uuidString,
            content: content,
            trigger: trigger
        )
        UNUserNotificationCenter.current().add(request) { _ in }
    }

    private func cancelEndNotification() {
        guard let session = currentSession else { return }
        UNUserNotificationCenter.current()
            .removePendingNotificationRequests(withIdentifiers: [session.id.uuidString])
    }

    // MARK: - Screen idle

    private func setIdleTimerDisabled(_ disabled: Bool) {
        #if os(iOS)
        DispatchQueue.main.async {
            UIApplication.shared.isIdleTimerDisabled = disabled
        }
        #endif
    }
}
