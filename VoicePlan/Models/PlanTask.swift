import Foundation
import SwiftData

enum TaskPriority: String, Codable, CaseIterable {
    case high
    case medium
    case low

    var label: String {
        switch self {
        case .high: return "Cao"
        case .medium: return "Vừa"
        case .low: return "Thấp"
        }
    }

    var color: String {
        switch self {
        case .high: return "red"
        case .medium: return "orange"
        case .low: return "blue"
        }
    }
}

@Model
final class PlanTask {
    var title: String = ""
    var priorityRaw: String = "medium"
    var estimatedMinutes: Int = 30
    var dueDate: Date?
    var scheduledDate: Date?
    var isCompleted: Bool = false
    var completedAt: Date?
    var notes: String = ""
    var order: Int = 0
    var actualMinutes: Int = 0
    var plan: Plan?
    @Relationship(deleteRule: .cascade, inverse: \TaskSession.task)
    var sessions: [TaskSession] = []

    var priority: TaskPriority {
        get { TaskPriority(rawValue: priorityRaw) ?? .medium }
        set { priorityRaw = newValue.rawValue }
    }

    init(
        title: String,
        priority: TaskPriority = .medium,
        estimatedMinutes: Int = 30,
        dueDate: Date? = nil,
        scheduledDate: Date? = nil,
        notes: String = "",
        order: Int = 0,
        isCompleted: Bool = false,
        completedAt: Date? = nil
    ) {
        self.title = title
        self.priorityRaw = priority.rawValue
        self.estimatedMinutes = estimatedMinutes
        self.dueDate = dueDate
        self.scheduledDate = scheduledDate
        self.notes = notes
        self.order = order
        self.isCompleted = isCompleted
        self.completedAt = completedAt
    }
}
