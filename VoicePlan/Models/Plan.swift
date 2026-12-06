import Foundation
import SwiftData

@Model
final class Plan {
    var title: String = ""
    var voiceTranscript: String = ""
    var createdAt: Date = Date()
    @Relationship(deleteRule: .cascade, inverse: \PlanTask.plan)
    var tasks: [PlanTask]?

    init(title: String, voiceTranscript: String, createdAt: Date = .now, tasks: [PlanTask] = []) {
        self.title = title
        self.voiceTranscript = voiceTranscript
        self.createdAt = createdAt
        self.tasks = tasks
    }
}

extension Plan {
    var safeTasks: [PlanTask] { tasks ?? [] }
    var sortedTasks: [PlanTask] { safeTasks.sorted { $0.order < $1.order } }
}
