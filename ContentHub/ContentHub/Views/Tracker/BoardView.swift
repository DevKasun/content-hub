import SwiftUI

struct BoardView: View {
    @EnvironmentObject var store: AppStore
    let list: [ContentItem]
    var brandFixed: String? = nil
    var onOpen: (String) -> Void
    var onAdd: (ContentStatus) -> Void

    @State private var dragOverStatus: ContentStatus? = nil

    private let columns = [GridItem(.flexible(minimum: 240)), GridItem(.flexible(minimum: 240)), GridItem(.flexible(minimum: 240)), GridItem(.flexible(minimum: 240))]

    private static let minBoardWidth: CGFloat = 4 * 240 + 3 * 14

    private var grid: some View {
        LazyVGrid(columns: columns, alignment: .leading, spacing: 14) {
            ForEach(ContentStatus.allCases) { status in
                column(status)
            }
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            // Four columns need ~1,000pt; in a narrower window scroll sideways instead of squeezing the sidebar.
            ScrollView(.horizontal) {
                grid.containerRelativeFrame(.horizontal) { width, _ in max(width, Self.minBoardWidth) }
            }
            .scrollBounceBehavior(.basedOnSize)
            Text("Drag cards between columns to change their status.")
                .font(.system(size: 12)).foregroundStyle(Theme.faint)
        }
    }

    private func column(_ status: ContentStatus) -> some View {
        let items = list.filter { $0.statusEnum == status }.sorted { ($0.date.isEmpty ? "9999" : $0.date) < ($1.date.isEmpty ? "9999" : $1.date) }
        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Circle().fill(status.color).frame(width: 9, height: 9)
                Text(status.name).fontWeight(.semibold).foregroundStyle(Theme.text)
                Spacer()
                Text("\(items.count)").font(.system(size: 12)).foregroundStyle(Theme.faint)
            }
            .padding(.horizontal, 4).padding(.top, 4)

            ForEach(items) { c in
                ItemCardView(content: c, showBrand: brandFixed == nil, onOpen: { onOpen(c.id) })
                    .draggable(c.id) { DragCardPreview(content: c) }
            }

            Button("＋ Add") { onAdd(status) }
                .buttonStyle(.plain)
                .font(.system(size: 13)).foregroundStyle(Theme.faint)
                .frame(maxWidth: .infinity)
                .padding(7)
                .overlay(RoundedRectangle(cornerRadius: 9).strokeBorder(style: StrokeStyle(lineWidth: 1, dash: [4, 3])).foregroundStyle(Theme.border))
        }
        .padding(10)
        .frame(minHeight: 300, alignment: .top)
        .background(dragOverStatus == status ? Theme.accentSoft : Theme.panel2)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(dragOverStatus == status ? Theme.accent : .clear, lineWidth: 2))
        .dropDestination(for: String.self) { ids, _ in
            guard let id = ids.first else { return false }
            store.setContentStatus(id, status: status)
            return true
        } isTargeted: { targeted in
            dragOverStatus = targeted ? status : (dragOverStatus == status ? nil : dragOverStatus)
        }
    }
}
