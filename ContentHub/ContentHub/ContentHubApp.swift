import SwiftUI

@main
struct ContentHubApp: App {
    @StateObject private var store: AppStore
    @StateObject private var mcp: MCPController

    init() {
        let store = AppStore()
        _store = StateObject(wrappedValue: store)
        _mcp = StateObject(wrappedValue: MCPController(store: store))
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(store)
                .environmentObject(mcp)
                .preferredColorScheme((DebugLaunch.appearance ?? AppearanceMode(setting: store.state.settings.theme)).colorScheme)
                .frame(minWidth: 980, minHeight: 640)
        }
        .defaultSize(width: 1440, height: 900)
        .windowResizability(.contentMinSize)
        .commands {
            CommandGroup(replacing: .newItem) { }
        }
    }
}
