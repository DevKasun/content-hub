import SwiftUI

struct BrandPageView: View {
    @EnvironmentObject var store: AppStore
    let brand: Brand
    @Binding var route: Route
    @State private var tab = "content"
    @State private var ideaSheet: IdeaSheetTarget? = nil
    @State private var contentSheet: ContentSheetTarget? = nil
    @State private var ideaQuery = ""
    @State private var ideaUsed = "all"
    @State private var ideaTopic = ""
    @State private var confirmDelete = false

    private var ideas: [Idea] { store.state.ideas.filter { $0.brand == brand.id } }
    private var items: [ContentItem] { store.state.contents.filter { $0.brand == brand.id } }
    private var bs: BrandSettings { store.brandSettings(brand.id) }
    private var canDelete: Bool { Brand.all.count > 1 }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            header

            SegmentedChips(options: [
                ("content", "🎬 Content (\(items.count))"),
                ("calendar", "📅 Calendar"),
                ("ideas", "💡 Ideas (\(ideas.count))"),
                ("style", "✍️ Writing style"),
                ("prompts", "🤖 Prompts (\(bs.prompts.count))")
            ], selection: $tab)

            switch tab {
            case "content":
                BoardView(list: items, brandFixed: brand.id, onOpen: { contentSheet = ContentSheetTarget(contentId: $0) }, onAdd: { status in
                    contentSheet = ContentSheetTarget(presetBrand: brand.id, presetStatus: status)
                })
            case "calendar":
                ContentCalendarView(list: items, brandFixed: brand.id, onOpenExisting: { contentSheet = ContentSheetTarget(contentId: $0) }, onNewAt: { iso in
                    contentSheet = ContentSheetTarget(presetBrand: brand.id, presetDate: iso)
                })
            case "ideas":
                ideasTab
            case "style":
                StyleEditorView(brand: brand)
            default:
                PromptsListView(brand: brand)
            }
        }
        .sheet(item: $ideaSheet) { target in
            IdeaEditorView(target: target, onMakeContent: { contentSheet = ContentSheetTarget(contentId: $0.id) }).environmentObject(store)
        }
        .sheet(item: $contentSheet) { target in
            ContentEditorView(target: target).environmentObject(store)
        }
        .alert("Delete \(brand.name)?", isPresented: $confirmDelete) {
            Button("Delete", role: .destructive) {
                store.deleteBrand(brand.id)
                route = .dashboard
            }
            Button("Cancel", role: .cancel) { }
        } message: {
            Text("This removes \(items.count) content item(s) and \(ideas.count) idea(s) for \(brand.name), plus its writing style and prompts. This can't be undone unless you have a backup.")
        }
    }

    private var header: some View {
        HStack(spacing: 16) {
            Text(brand.emoji).font(.system(size: 28))
                .frame(width: 56, height: 56)
                .background(Color.white.opacity(0.2))
                .clipShape(RoundedRectangle(cornerRadius: 14))
            VStack(alignment: .leading, spacing: 2) {
                Text(brand.name).font(.system(size: 22, weight: .bold)).foregroundStyle(.white)
                Text(brand.desc).foregroundStyle(.white.opacity(0.85))
            }
            Spacer()
            HStack(spacing: 6) {
                Button("💡 Idea") { ideaSheet = IdeaSheetTarget(presetBrand: brand.id) }
                    .buttonStyle(.plain).font(.system(size: 13)).padding(.horizontal, 12).padding(.vertical, 7)
                    .background(Color.white.opacity(0.18)).foregroundStyle(.white).clipShape(RoundedRectangle(cornerRadius: 8))
                Button("＋ Content") { contentSheet = ContentSheetTarget(presetBrand: brand.id) }
                    .buttonStyle(.plain).font(.system(size: 13, weight: .semibold)).padding(.horizontal, 12).padding(.vertical, 7)
                    .background(Color.white).foregroundStyle(Color.black).clipShape(RoundedRectangle(cornerRadius: 8))
                if canDelete {
                    Button { confirmDelete = true } label: {
                        Image(systemName: "trash").font(.system(size: 13))
                    }
                    .buttonStyle(.plain).padding(.horizontal, 10).padding(.vertical, 7)
                    .background(Color.white.opacity(0.18)).foregroundStyle(.white).clipShape(RoundedRectangle(cornerRadius: 8))
                }
            }
        }
        .padding(20)
        .background(LinearGradient(colors: brand.gradientColors, startPoint: .topLeading, endPoint: .bottomTrailing))
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private var ideasTab: some View {
        let filtered = ideas.filter { i in
            if ideaUsed == "yes" && !i.used { return false }
            if ideaUsed == "no" && i.used { return false }
            if !ideaTopic.isEmpty && i.topic != ideaTopic { return false }
            if !ideaQuery.isEmpty && !(i.name + " " + i.notes).lowercased().contains(ideaQuery.lowercased()) { return false }
            return true
        }.sorted { $0.created > $1.created }

        return VStack(alignment: .leading, spacing: 14) {
            IdeaFilterBar(query: $ideaQuery, brand: .constant(brand.id), used: $ideaUsed, topic: $ideaTopic, showBrandChips: false)
            if filtered.isEmpty {
                EmptyStateView(icon: "💡", title: "No ideas for \(brand.name) yet", action: { ideaSheet = IdeaSheetTarget(presetBrand: brand.id) }, actionLabel: "Add an idea")
            } else {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 270), spacing: 14)], spacing: 14) {
                    ForEach(filtered) { idea in
                        IdeaCardView(idea: idea, onOpen: { ideaSheet = IdeaSheetTarget(ideaId: idea.id) }, onMakeContent: { contentSheet = ContentSheetTarget(contentId: $0.id) })
                    }
                }
            }
        }
    }
}
