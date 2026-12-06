import Foundation
import SwiftData
import Observation

@Observable
final class TodayProvider {
    private let context: ModelContext
    private let calendar = Calendar.current

    init(context: ModelContext) {
        self.context = context
    }

    private var startOfToday: Date { calendar.startOfDay(for: .now) }
    private var startOfTomorrow: Date {
        calendar.date(byAdding: .day, value: 1, to: startOfToday)!
    }

    func overdue() -> [PlanTask] {
        let start = startOfToday
        let predicate = #Predicate<PlanTask> { task in
            task.isCompleted == false &&
            task.dueDate != nil &&
            task.dueDate! < start
        }
        return fetch(predicate)
    }

    func dueToday() -> [PlanTask] {
        let start = startOfToday
        let end = startOfTomorrow
        let predicate = #Predicate<PlanTask> { task in
            task.isCompleted == false &&
            (
                (task.scheduledDate != nil && task.scheduledDate! >= start && task.scheduledDate! < end) ||
                (task.dueDate != nil && task.dueDate! >= start && task.dueDate! < end)
            )
        }
        let raw = fetch(predicate)
        return raw.filter { task in
            guard let due = task.dueDate else { return true }
            return due >= start
        }
    }

    func completedToday() -> [PlanTask] {
        let start = startOfToday
        let end = startOfTomorrow
        let predicate = #Predicate<PlanTask> { task in
            task.completedAt != nil &&
            task.completedAt! >= start &&
            task.completedAt! < end
        }
        return fetch(predicate)
    }

    private func fetch(_ predicate: Predicate<PlanTask>) -> [PlanTask] {
        let descriptor = FetchDescriptor<PlanTask>(
            predicate: predicate,
            sortBy: [SortDescriptor(\.order)]
        )
        return (try? context.fetch(descriptor)) ?? []
    }
}
