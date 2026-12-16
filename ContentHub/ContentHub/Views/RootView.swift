import SwiftUI

enum Route: Hashable {
    case dashboard, ideas, tracker, backup
    case brand(String)
}

struct RootView: View {
    @EnvironmentObject var store: AppStore
    @State private var route: Route = DebugLaunch.initialRoute

    var body: some View {
        NavigationSplitView {
            SidebarView(route: $route)
        } detail: {
            ZStack {
                Theme.bg.ignoresSafeArea()
                if route == .dashboard {
                    LiveSkyBackground().transition(.opacity)
                }
                ScrollView {
                    detailView
                        .padding(28)
                        .frame(maxWidth: 1400, alignment: .leading)
                        .frame(maxWidth: .infinity)
                }
            }
            .animation(.easeInOut(duration: 0.45), value: route == .dashboard)
        }
    }

    @ViewBuilder private var detailView: some View {
        switch route {
        case .dashboard: DashboardView(route: $route)
        case .ideas: IdeaBasketView()
        case .tracker: ContentTrackerView()
        case .backup: BackupSettingsView()
        case .brand(let id):
            if let brand = Brand.byID(id) {
                BrandPageView(brand: brand, route: $route)
            }
        }
    }
}

struct SidebarView: View {
    @EnvironmentObject var store: AppStore
    @Binding var route: Route
    @State private var showAddBrand = false

    var body: some View {
        List(selection: Binding(get: { route }, set: { if let v = $0 { route = v } })) {
            Section {
                navRow(.dashboard, icon: "🏠", label: "Overview")
                navRow(.ideas, icon: "💡", label: "Idea Basket", count: store.state.ideas.count)
                navRow(.tracker, icon: "🎬", label: "Content Tracker", count: store.state.contents.count)
            }
            Section("Brands") {
                ForEach(Brand.all) { b in
                    let count = store.state.contents.filter { $0.brand == b.id }.count + store.state.ideas.filter { $0.brand == b.id }.count
                    HStack(spacing: 8) {
                        Circle().fill(b.color).frame(width: 9, height: 9)
                        Text(b.name)
                        Spacer()
                        Text("\(count)").font(.system(size: 12)).foregroundStyle(Theme.faint)
                    }
                    .tag(Route.brand(b.id))
                }
                Button {
                    showAddBrand = true
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "plus.circle").foregroundStyle(Theme.faint)
                        Text("Add brand").foregroundStyle(Theme.faint)
                    }
                }
                .buttonStyle(.plain)
            }
            Section("App") {
                navRow(.backup, icon: "💾", label: "Backup & settings")
            }
        }
        .listStyle(.sidebar)
        .navigationSplitViewColumnWidth(min: 220, ideal: 240, max: 300)
        .navigationTitle("Content Hub")
        .sheet(isPresented: $showAddBrand) {
            BrandEditorView().environmentObject(store)
        }
        .safeAreaInset(edge: .bottom) {
            VStack(alignment: .leading, spacing: 6) {
                Text("Works offline · saved on this device")
                    .font(.system(size: 11.5)).foregroundStyle(Theme.faint)
                Text(lastBackupText())
                    .font(.system(size: 11.5)).foregroundStyle(Theme.faint)
            }
            .padding(.horizontal, 12).padding(.vertical, 10)
        }
    }

    private func navRow(_ r: Route, icon: String, label: String, count: Int? = nil) -> some View {
        HStack(spacing: 10) {
            Text(icon)
            Text(label)
            Spacer()
            if let count { Text("\(count)").font(.system(size: 12)).foregroundStyle(Theme.faint) }
        }
        .tag(r)
    }

    private func lastBackupText() -> String {
        guard let last = store.state.lastBackup else { return "No backup yet." }
        return "Last backup \(RelativeDateText.short(last))."
    }
}

enum RelativeDateText {
    static func short(_ iso: String) -> String {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        guard let date = f.date(from: iso) ?? ISO8601DateFormatter().date(from: iso) else { return iso }
        let df = DateFormatter()
        df.dateStyle = .medium
        return df.string(from: date)
    }
}

/// Debug builds only: launch arguments that open a given page and appearance, for screenshots.
/// `-debug.route dashboard|ideas|tracker|backup|brand:<id>`, `-debug.appearance light|dark`.
enum DebugLaunch {
    static var initialRoute: Route {
        #if DEBUG
        switch UserDefaults.standard.string(forKey: "debug.route") ?? "" {
        case "ideas": return .ideas
        case "tracker": return .tracker
        case "backup": return .backup
        case let r where r.hasPrefix("brand:"): return .brand(String(r.dropFirst(6)))
        default: return .dashboard
        }
        #else
        return .dashboard
        #endif
    }

    static var appearance: AppearanceMode? {
        #if DEBUG
        return UserDefaults.standard.string(forKey: "debug.appearance").flatMap(AppearanceMode.init(rawValue:))
        #else
        return nil
        #endif
    }
}
