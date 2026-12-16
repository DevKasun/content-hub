import SwiftUI

struct ContentTrackerView: View {
    @EnvironmentObject var store: AppStore
    @State private var trackView = "board" // board | calendar | list | brands
    @State private var brandFilter = "all"
    @State private var query = ""
    @State private var contentSheet: ContentSheetTarget? = nil

    private var filtered: [ContentItem] {
        store.state.contents.filter { c in
            if brandFilter != "all" && c.brand != brandFilter { return false }
            if !query.isEmpty {
                let hay = (c.name + " " + c.notes).lowercased()
                if !hay.contains(query.lowercased()) { return false }
            }
            return true
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(alignment: .lastTextBaseline) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Content Tracker").font(.system(size: 24, weight: .bold)).foregroundStyle(Theme.text)
                    Text("Move each piece from Pending to Published.").foregroundStyle(Theme.muted)
                }
                Spacer()
            }

            FlowLayout(spacing: 8) {
                DarkTextField(placeholder: "Search content…", text: $query).frame(width: 200)
                if trackView != "brands" {
                    HStack(spacing: 6) {
                        Button("All brands") { brandFilter = "all" }.buttonStyle(ChipButtonStyle(on: brandFilter == "all"))
                        ForEach(Brand.all) { b in
                            Button {
                                brandFilter = b.id
                            } label: {
                                HStack(spacing: 5) { Circle().fill(b.color).frame(width: 7, height: 7); Text(b.name) }
                            }.buttonStyle(ChipButtonStyle(on: brandFilter == b.id))
                        }
                    }
                }
            }

            switch trackView {
            case "board":
                BoardView(list: filtered, onOpen: { contentSheet = ContentSheetTarget(contentId: $0) }, onAdd: { status in
                    contentSheet = ContentSheetTarget(presetBrand: brandFilter == "all" ? "" : brandFilter, presetStatus: status)
                })
            case "calendar":
                ContentCalendarView(list: filtered, onOpenExisting: { contentSheet = ContentSheetTarget(contentId: $0) }, onNewAt: { iso in
                    contentSheet = ContentSheetTarget(presetBrand: brandFilter == "all" ? "" : brandFilter, presetDate: iso)
                })
            case "list":
                ContentListView(list: filtered, onOpen: { contentSheet = ContentSheetTarget(contentId: $0) }, onNew: {
                    contentSheet = ContentSheetTarget(presetBrand: brandFilter == "all" ? "" : brandFilter)
                })
            default:
                BrandBoardView(query: query, onOpen: { contentSheet = ContentSheetTarget(contentId: $0) }, onAdd: { brand in
                    contentSheet = ContentSheetTarget(presetBrand: brand)
                })
            }
        }
        .toolbar {
            ToolbarItem(placement: .principal) {
                Picker("View", selection: $trackView) {
                    Text("Board").tag("board")
                    Text("Calendar").tag("calendar")
                    Text("List").tag("list")
                    Text("By brand").tag("brands")
                }
                .pickerStyle(.segmented)
            }
            ToolbarItem(placement: .primaryAction) {
                Button("New content", systemImage: "plus") {
                    contentSheet = ContentSheetTarget(presetBrand: brandFilter == "all" ? "" : brandFilter)
                }
                .buttonStyle(.glassProminent).tint(Theme.accent)
            }
        }
        .sheet(item: $contentSheet) { target in
            ContentEditorView(target: target).environmentObject(store)
        }
    }
}
