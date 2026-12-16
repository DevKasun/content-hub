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
                .preferredColorScheme(.dark) // the app keeps the web app's dark look
                .frame(minWidth: 980, minHeight: 640)
        }
        .windowResizability(.contentSize)
        .commands {
            CommandGroup(replacing: .newItem) { }
        }
    }
}
