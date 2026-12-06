import EventKit
import Foundation

// Shared EventKit service for exporting plans to Reminders and Calendar.
// Targets iOS 17+ / macOS 14+ — uses non-deprecated full-access APIs only.
@MainActor
final class EventKitService {
    private let store = EKEventStore()

    // MARK: - Export plan → Reminders list

    func exportToReminders(plan: Plan) async throws {
        try await ensureRemindersAccess()

        let calendar = EKCalendar(for: .reminder, eventStore: store)
        calendar.title = plan.title
        calendar.source = defaultReminderSource()
        try store.saveCalendar(calendar, commit: true)

        for task in plan.sortedTasks {
            let reminder = EKReminder(eventStore: store)
            reminder.title = task.title
            reminder.calendar = calendar
            if !task.notes.isEmpty { reminder.notes = task.notes }
            if let due = task.dueDate {
                reminder.dueDateComponents = Calendar.current.dateComponents(
                    [.year, .month, .day, .hour, .minute], from: due
                )
            }
            try store.save(reminder, commit: false)
        }
        try store.commit()
    }

    // MARK: - Export task → Calendar event

    func addToCalendar(task: PlanTask) async throws {
        guard let dueDate = task.dueDate else { throw EventKitError.noDueDate }
        try await ensureCalendarAccess()

        let event = EKEvent(eventStore: store)
        event.title = task.title
        event.calendar = store.defaultCalendarForNewEvents
        event.startDate = dueDate
        // Minimum 15-minute floor so EKEvent.endDate is always after startDate.
        event.endDate = dueDate.addingTimeInterval(TimeInterval(max(task.estimatedMinutes, 15) * 60))
        if !task.notes.isEmpty { event.notes = task.notes }
        try store.save(event, span: .thisEvent, commit: true)
    }

    // MARK: - Permission helpers

    private func ensureRemindersAccess() async throws {
        switch EKEventStore.authorizationStatus(for: .reminder) {
        case .fullAccess:
            return
        case .notDetermined:
            let granted = try await store.requestFullAccessToReminders()
            guard granted else { throw EventKitError.accessDenied }
        default:
            throw EventKitError.accessDenied
        }
    }

    private func ensureCalendarAccess() async throws {
        switch EKEventStore.authorizationStatus(for: .event) {
        case .fullAccess:
            return
        case .notDetermined:
            let granted = try await store.requestFullAccessToEvents()
            guard granted else { throw EventKitError.accessDenied }
        default:
            throw EventKitError.accessDenied
        }
    }

    private func defaultReminderSource() -> EKSource? {
        store.defaultCalendarForNewReminders()?.source
            ?? store.sources.first(where: { $0.sourceType == .calDAV })
            ?? store.sources.first(where: { $0.sourceType == .local })
            ?? store.sources.first
    }
}

enum EventKitError: LocalizedError {
    case accessDenied
    case noDueDate

    var errorDescription: String? {
        switch self {
        case .accessDenied:
            return "Chưa cấp quyền. Vào Settings → Privacy → Reminders/Calendar để bật."
        case .noDueDate:
            return "Task chưa có ngày giờ để thêm vào Calendar."
        }
    }
}
