import SwiftUI

struct ContentListView: View {
    @EnvironmentObject var store: AppStore
    let list: [ContentItem]
    var onOpen: (String) -> Void
    var onNew: () -> Void

    var body: some View {
        if list.isEmpty {
            EmptyStateView(icon: "🎬", title: "No content here yet", subtitle: "Add a content item, or turn an idea into one.", action: onNew, actionLabel: "New content")
        } else {
            let sorted = list.sorted { ($0.date.isEmpty ? "9999" : $0.date) < ($1.date.isEmpty ? "9999" : $1.date) }
            VStack(spacing: 0) {
                header
                Divider().overlay(Theme.border)
                ForEach(Array(sorted.enumerated()), id: \.element.id) { idx, c in
                    row(c)
                    if idx < sorted.count - 1 { Divider().overlay(Theme.border) }
                }
            }
            .cardStyle(padding: 0)
        }
    }

    private var header: some View {
        HStack(spacing: 12) {
            Text("").frame(width: 56)
            Text("Name").frame(maxWidth: .infinity, alignment: .leading)
            Text("Brand").frame(width: 150, alignment: .leading)
            Text("Status").frame(width: 140, alignment: .leading)
            Text("Format").frame(width: 110, alignment: .leading)
            Text("Platform").frame(width: 150, alignment: .leading)
            Text("Publish date").frame(width: 100, alignment: .leading)
        }
        .font(.system(size: 11, weight: .semibold))
        .foregroundStyle(Theme.faint)
        .textCase(.uppercase)
        .padding(.horizontal, 14).padding(.vertical, 10)
    }

    private func row(_ c: ContentItem) -> some View {
        HStack(spacing: 12) {
            MiniThumb(id: store.contentThumb(c)?.id).frame(width: 56)
            Text(c.name.isEmpty ? "Untitled" : c.name).fontWeight(.semibold).foregroundStyle(Theme.text)
                .frame(maxWidth: .infinity, alignment: .leading).lineLimit(1)
            Group { if !c.brand.isEmpty { BrandTag(brandId: c.brand) } else { Text("—").foregroundStyle(Theme.muted) } }
                .frame(width: 150, alignment: .leading)
            StatusTag(status: c.statusEnum).frame(width: 140, alignment: .leading)
            Text(c.format.isEmpty ? "—" : c.format).foregroundStyle(Theme.muted).frame(width: 110, alignment: .leading).lineLimit(1)
            Text(c.platforms.isEmpty ? "—" : c.platforms.joined(separator: ", ")).foregroundStyle(Theme.muted).frame(width: 150, alignment: .leading).lineLimit(1)
            Text(c.date.isEmpty ? "—" : formatDisplayDate(c.date)).foregroundStyle(Theme.muted).frame(width: 100, alignment: .leading)
        }
        .padding(.horizontal, 14).padding(.vertical, 8)
        .contentShape(Rectangle())
        .onTapGesture { onOpen(c.id) }
    }
}
