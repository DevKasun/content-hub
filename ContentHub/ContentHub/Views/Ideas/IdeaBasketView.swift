import SwiftUI

struct IdeaBasketView: View {
    @EnvironmentObject var store: AppStore
    @State private var query = ""
    @State private var brandFilter = "all"
    @State private var usedFilter = "all"
    @State private var topicFilter = ""
    @State private var ideaSheet: IdeaSheetTarget? = nil
    @State private var contentSheet: ContentSheetTarget? = nil

    private var filtered: [Idea] {
        store.state.ideas.filter { i in
            if brandFilter != "all" && i.brand != brandFilter { return false }
            if usedFilter == "yes" && !i.used { return false }
            if usedFilter == "no" && i.used { return false }
            if !topicFilter.isEmpty && i.topic != topicFilter { return false }
            if !query.isEmpty {
                let hay = (i.name + " " + i.notes).lowercased()
                if !hay.contains(query.lowercased()) { return false }
            }
            return true
        }.sorted { $0.created > $1.created }
    }

    private let columns = [GridItem(.adaptive(minimum: 270), spacing: 14)]

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(alignment: .lastTextBaseline) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Idea Basket").font(.system(size: 24, weight: .bold)).foregroundStyle(Theme.text)
                    Text("Catch every idea, tag the brand, and turn the good ones into content.").foregroundStyle(Theme.muted)
                }
                Spacer()
            }

            IdeaFilterBar(query: $query, brand: $brandFilter, used: $usedFilter, topic: $topicFilter)

            if filtered.isEmpty {
                EmptyStateView(
                    icon: "🧺",
                    title: store.state.ideas.isEmpty ? "No ideas yet" : "No ideas match these filters",
                    subtitle: store.state.ideas.isEmpty ? "Add an idea and pick its brand." : "Try clearing a filter.",
                    action: { ideaSheet = IdeaSheetTarget() },
                    actionLabel: "New idea"
                )
            } else {
                LazyVGrid(columns: columns, spacing: 14) {
                    ForEach(filtered) { idea in
                        IdeaCardView(idea: idea, onOpen: { ideaSheet = IdeaSheetTarget(ideaId: idea.id) }, onMakeContent: { contentSheet = ContentSheetTarget(contentId: $0.id) })
                    }
                }
            }
        }
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button("New idea", systemImage: "plus") {
                    ideaSheet = IdeaSheetTarget(presetBrand: brandFilter == "all" ? "" : brandFilter)
                }
                .buttonStyle(.glassProminent).tint(Theme.accent)
            }
        }
        .sheet(item: $ideaSheet) { target in
            IdeaEditorView(target: target, onMakeContent: { contentSheet = ContentSheetTarget(contentId: $0.id) }).environmentObject(store)
        }
        .sheet(item: $contentSheet) { target in
            ContentEditorView(target: target).environmentObject(store)
        }
    }
}
