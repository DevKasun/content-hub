import SwiftUI

struct PromptsListView: View {
    @EnvironmentObject var store: AppStore
    let brand: Brand
    @State private var query = ""
    @State private var promptSheet: PromptSheetTarget? = nil
    @State private var expanded: Set<String> = []

    var body: some View {
        let bs = store.brandSettings(brand.id)
        let list = bs.prompts.filter {
            query.isEmpty || ($0.title + " " + $0.category + " " + $0.body).lowercased().contains(query.lowercased())
        }

        VStack(alignment: .leading, spacing: 14) {
            HStack {
                DarkTextField(placeholder: "Search prompts…", text: $query).frame(width: 220)
                Spacer()
                Button("＋ New prompt") { promptSheet = PromptSheetTarget(brandId: brand.id) }.buttonStyle(PillButtonStyle(primary: true))
            }

            if list.isEmpty {
                EmptyStateView(
                    icon: "🤖",
                    title: bs.prompts.isEmpty ? "No prompts yet" : "No prompts match",
                    subtitle: "Save the prompts you reuse for \(brand.name) so they're one click away.",
                    action: { promptSheet = PromptSheetTarget(brandId: brand.id) },
                    actionLabel: "Add a prompt"
                )
            } else {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 320), spacing: 14)], spacing: 14) {
                    ForEach(list) { p in promptCard(p) }
                }
            }
        }
        .sheet(item: $promptSheet) { target in
            PromptEditorView(target: target).environmentObject(store)
        }
    }

    private func promptCard(_ p: PromptItem) -> some View {
        let isOpen = expanded.contains(p.id)
        return VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(p.title.isEmpty ? "Untitled prompt" : p.title).font(.system(size: 14, weight: .semibold)).foregroundStyle(Theme.text)
                Spacer()
                if !p.category.isEmpty { PlainTag(text: p.category) }
            }
            if p.body.isEmpty {
                Text("Empty prompt").foregroundStyle(Theme.faint)
            } else {
                Text(p.body)
                    .font(.system(size: 12.5, design: .monospaced))
                    .foregroundStyle(Theme.muted)
                    .lineLimit(isOpen ? nil : 8)
            }
            HStack(spacing: 6) {
                Button("Copy") { copyToClipboard(p.body) }.buttonStyle(PillButtonStyle(primary: true))
                Button("Edit") { promptSheet = PromptSheetTarget(brandId: brand.id, promptId: p.id) }.buttonStyle(PillButtonStyle())
                if p.body.count > 300 {
                    Button(isOpen ? "Show less" : "Show all") {
                        if isOpen { expanded.remove(p.id) } else { expanded.insert(p.id) }
                    }.buttonStyle(.plain).font(.system(size: 12.5)).foregroundStyle(Theme.muted)
                }
            }
        }
        .cardStyle()
    }
}
