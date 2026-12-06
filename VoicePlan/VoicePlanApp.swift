import SwiftUI
import SwiftData

@main
struct VoicePlanApp: App {
    #if os(macOS)
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
    #endif

    private let focusService = FocusSessionService(
        modelContext: ModelContainerProvider.shared.mainContext
    )
    @StateObject private var themeStore = ThemeStore()

    var body: some Scene {
        WindowGroup {
            ThemedRoot()
                .environment(focusService)
                .environmentObject(themeStore)
        }
        .modelContainer(ModelContainerProvider.shared)
    }
}

private struct ThemedRoot: View {
    @Environment(\.colorScheme) private var scheme
    @EnvironmentObject private var themeStore: ThemeStore

    var body: some View {
        ContentView()
            .environment(\.vpTheme, themeStore.theme(for: scheme))
    }
}
