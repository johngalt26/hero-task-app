import SwiftUI
import SwiftData

struct ContentView: View {
    @Environment(FocusSessionService.self) private var focusService

    var body: some View {
        #if os(macOS)
        MacRootView()
            .onAppear { focusService.recoverIfNeeded() }
        #else
        RootTabView()
            .onAppear { focusService.recoverIfNeeded() }
        #endif
    }
}

#Preview {
    ContentView()
        .modelContainer(for: [Plan.self, PlanTask.self], inMemory: true)
}
