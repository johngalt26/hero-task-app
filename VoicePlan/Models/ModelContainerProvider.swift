import SwiftData

// Single source-of-truth ModelContainer shared by VoicePlanApp (SwiftUI scenes)
// and AppDelegate (MenuBar NSPopover). Created once, lazily, at first access.
enum ModelContainerProvider {
    static let shared: ModelContainer = {
        let schema = Schema([Plan.self, PlanTask.self, TaskSession.self])
        let config = ModelConfiguration(
            schema: schema,
            isStoredInMemoryOnly: false,
            cloudKitDatabase: .automatic
        )
        do {
            return try ModelContainer(for: schema, configurations: [config])
        } catch {
            fatalError("ModelContainer failed: \(error)")
        }
    }()
}
