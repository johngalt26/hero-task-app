import Foundation
import SwiftData

@Model
final class TaskSession {
    var id: UUID = UUID()
    var startedAt: Date = Date()
    var endedAt: Date?
    var plannedMinutes: Int = 0
    var actualMinutes: Int = 0
    var notes: String = ""
    var task: PlanTask?

    init(task: PlanTask?, plannedMinutes: Int, startedAt: Date = .now) {
        self.task = task
        self.plannedMinutes = plannedMinutes
        self.startedAt = startedAt
    }
}
