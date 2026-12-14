import SwiftUI

struct ItemCardView: View {
    @EnvironmentObject var store: AppStore
    let content: ContentItem
    var showBrand: Bool = true
    var showStatus: Bool = false
    var onOpen: () -> Void

    var isLate: Bool { !content.date.isEmpty && content.statusEnum != .published && content.date < todayISODate() }

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            if let th = store.contentThumb(content) {
                ThumbImage(id: th.id, cornerRadius: 7)
            }
            if showStatus { StatusTag(status: content.statusEnum) }
            if showBrand { BrandTag(brandId: content.brand) }
            Text(content.name.isEmpty ? "Untitled" : content.name)
                .font(.system(size: 13.5, weight: .semibold))
                .foregroundStyle(Theme.text)
                .lineLimit(2)
            FlowLayout(spacing: 5) {
                if !content.format.isEmpty { PlainTag(text: content.format) }
                ForEach(content.platforms.prefix(3), id: \.self) { PlainTag(text: $0) }
                if !content.date.isEmpty {
                    PlainTag(text: "📅 " + formatDisplayDate(content.date), color: isLate ? Theme.danger : nil)
                }
                if let url = safeURL(content.link) {
                    Link(destination: url) { Text("🔗 Link").tagStyle(color: Theme.muted) }
                }
            }
        }
        .padding(11)
        .background(Theme.panel)
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(Theme.border, lineWidth: 1))
        .contentShape(Rectangle())
        .onTapGesture { onOpen() }
    }
}
