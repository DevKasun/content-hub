import SwiftUI

struct DashboardView: View {
    @EnvironmentObject var store: AppStore
    @Binding var route: Route
    @State private var ideaSheet: IdeaSheetTarget? = nil
    @State private var contentSheet: ContentSheetTarget? = nil

    private var greeting: String {
        // Keep the greeting in step with a forced `-OverviewPhase` scene (dev aid in LiveSkyBackground.swift).
        if let forced = UserDefaults.standard.string(forKey: "OverviewPhase"), let p = DayPhase(rawValue: forced) {
            return p == .morning ? "Good morning" : p == .afternoon ? "Good afternoon" : "Good evening"
        }
        let hr = Calendar.current.component(.hour, from: Date())
        return hr < 12 ? "Good morning" : hr < 17 ? "Good afternoon" : "Good evening"
    }

    private var counts: [ContentStatus: Int] {
        Dictionary(grouping: store.state.contents, by: { $0.statusEnum }).mapValues { $0.count }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 26) {
            HStack(alignment: .lastTextBaseline) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("\(greeting), Kasun").font(.system(size: 24, weight: .bold)).foregroundStyle(Theme.text)
                    Text("Here's where your content stands across all four brands.").foregroundStyle(Theme.text.opacity(0.85))
                }
                .shadow(color: .black.opacity(0.45), radius: 6, y: 1)
                Spacer()
            }

            LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 4), spacing: 24) {
                statCard(store.state.ideas.filter { !$0.used }.count, "Ideas waiting") { route = .ideas }
                statCard(counts[.working] ?? 0, "Working on it") { route = .tracker }
                statCard(counts[.scheduled] ?? 0, "Scheduled") { route = .tracker }
                statCard(counts[.published] ?? 0, "Published") { route = .tracker }
            }

            LazyVGrid(columns: [GridItem(.flexible(minimum: 300)), GridItem(.flexible(minimum: 300))], alignment: .leading, spacing: 14) {
                comingUpCard.frame(maxHeight: .infinity, alignment: .top)
                byBrandCard.frame(maxHeight: .infinity, alignment: .top)
            }

            HStack {
                Text("Fresh ideas").font(.system(size: 16, weight: .semibold)).foregroundStyle(Theme.text)
                Spacer()
                Button("See all") { route = .ideas }.buttonStyle(.plain).foregroundStyle(Theme.text.opacity(0.8))
            }
            .shadow(color: .black.opacity(0.45), radius: 6, y: 1)

            let fresh = Array(store.state.ideas.filter { !$0.used }.sorted { $0.created > $1.created }.prefix(6))
            if fresh.isEmpty {
                EmptyStateView(icon: "💡", title: "Your idea basket is empty", subtitle: "Drop ideas here the moment you get them.", action: { ideaSheet = IdeaSheetTarget() }, actionLabel: "Add your first idea")
            } else {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 270), spacing: 14)], spacing: 30) {
                    ForEach(fresh) { idea in
                        IdeaCardView(idea: idea, onOpen: { ideaSheet = IdeaSheetTarget(ideaId: idea.id) }, onMakeContent: { contentSheet = ContentSheetTarget(contentId: $0.id) })
                            .walkSurface()
                    }
                }
                .padding(.top, 8)
            }

            if store.state.lastBackup == nil && (store.state.ideas.count + store.state.contents.count) >= 5 {
                HStack {
                    Text("💾 Your data lives only on this device. Export a backup now and then so nothing is lost.")
                        .foregroundStyle(Theme.text)
                    Spacer()
                    Button("Export backup") { route = .backup }.buttonStyle(PillButtonStyle())
                }
                .cardStyle()
                .walkSurface()
            }
        }
        .environment(\.glassSurfaces, true)
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                Button("New idea", systemImage: "lightbulb") { ideaSheet = IdeaSheetTarget() }
                Button("New content", systemImage: "plus") { contentSheet = ContentSheetTarget() }
                    .buttonStyle(.glassProminent).tint(Theme.accent)
            }
        }
        .overviewWalkers()
        .sheet(item: $ideaSheet) { target in
            IdeaEditorView(target: target, onMakeContent: { contentSheet = ContentSheetTarget(contentId: $0.id) }).environmentObject(store)
        }
        .sheet(item: $contentSheet) { target in
            ContentEditorView(target: target).environmentObject(store)
        }
    }

    private func statCard(_ n: Int, _ label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 2) {
                Text("\(n)").font(.system(size: 26, weight: .bold)).foregroundStyle(Theme.text)
                Text(label).font(.system(size: 13)).foregroundStyle(Theme.muted)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .buttonStyle(.plain)
        .cardStyle()
        .walkSurface()
    }

    private var comingUpCard: some View {
        let today = todayISODate()
        let overdue = store.state.contents.filter { !$0.date.isEmpty && $0.statusEnum != .published && $0.date < today }.sorted { $0.date < $1.date }
        let upcoming = store.state.contents.filter { !$0.date.isEmpty && $0.statusEnum != .published && $0.date >= today }.sorted { $0.date < $1.date }.prefix(6)

        return VStack(alignment: .leading, spacing: 8) {
            Text("Coming up").font(.system(size: 16, weight: .semibold)).foregroundStyle(Theme.text)
            if overdue.isEmpty && upcoming.isEmpty {
                Text("Nothing planned yet. Give a content item a publish date and it shows up here.")
                    .foregroundStyle(Theme.muted).padding(.top, 4)
            } else {
                VStack(spacing: 0) {
                    ForEach(overdue) { c in contentLine(c, late: true) }
                    ForEach(Array(upcoming)) { c in contentLine(c, late: false) }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardStyle()
        .walkSurface()
    }

    private func contentLine(_ c: ContentItem, late: Bool) -> some View {
        HStack(spacing: 10) {
            Circle().fill(Brand.byID(c.brand)?.color ?? Theme.faint).frame(width: 8, height: 8)
            MiniThumb(id: store.contentThumb(c)?.id)
            Text(c.name.isEmpty ? "Untitled" : c.name).foregroundStyle(Theme.text).lineLimit(1)
            Spacer()
            StatusTag(status: c.statusEnum)
            PlainTag(text: (late ? "Late · " : "") + formatDisplayDate(c.date), color: late ? Theme.danger : nil)
        }
        .padding(.vertical, 8)
        .contentShape(Rectangle())
        .onTapGesture { contentSheet = ContentSheetTarget(contentId: c.id) }
    }

    private var byBrandCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("By brand").font(.system(size: 16, weight: .semibold)).foregroundStyle(Theme.text)
            ForEach(Brand.all) { b in
                let items = store.state.contents.filter { $0.brand == b.id }
                let ideasCount = store.state.ideas.filter { $0.brand == b.id && !$0.used }.count
                Button {
                    route = .brand(b.id)
                } label: {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            HStack(spacing: 8) { Circle().fill(b.color).frame(width: 8, height: 8); Text(b.name).fontWeight(.semibold).foregroundStyle(Theme.text) }
                            Spacer()
                            Text("\(items.count) content · \(ideasCount) ideas").font(.system(size: 12)).foregroundStyle(Theme.faint)
                        }
                        progressBar(items)
                    }
                }
                .buttonStyle(.plain)
            }
            HStack(spacing: 12) {
                ForEach(ContentStatus.allCases) { s in
                    HStack(spacing: 5) { Circle().fill(s.color).frame(width: 7, height: 7); Text(s.name) }
                        .font(.system(size: 12)).foregroundStyle(Theme.muted)
                }
            }
            .padding(.top, 4)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardStyle()
        .walkSurface()
    }

    private func progressBar(_ items: [ContentItem]) -> some View {
        GeometryReader { geo in
            HStack(spacing: 0) {
                if items.isEmpty {
                    Color.clear
                } else {
                    ForEach(ContentStatus.allCases) { s in
                        let n = items.filter { $0.statusEnum == s }.count
                        if n > 0 {
                            s.color.frame(width: geo.size.width * CGFloat(n) / CGFloat(items.count))
                        }
                    }
                }
            }
        }
        .frame(height: 8)
        .background(Theme.panel2)
        .clipShape(Capsule())
    }
}
