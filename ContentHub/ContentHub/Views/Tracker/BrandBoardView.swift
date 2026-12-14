import SwiftUI

struct BrandBoardView: View {
    @EnvironmentObject var store: AppStore
    var query: String = ""
    var onOpen: (String) -> Void
    var onAdd: (String) -> Void

    private let columns = [GridItem(.flexible(minimum: 240)), GridItem(.flexible(minimum: 240)), GridItem(.flexible(minimum: 240)), GridItem(.flexible(minimum: 240))]

    var body: some View {
        LazyVGrid(columns: columns, alignment: .leading, spacing: 14) {
            ForEach(Brand.all) { b in
                let items = store.state.contents.filter { $0.brand == b.id && (query.isEmpty || $0.name.lowercased().contains(query.lowercased())) }
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 8) {
                        Circle().fill(b.color).frame(width: 9, height: 9)
                        Text(b.name).fontWeight(.semibold).foregroundStyle(Theme.text)
                        Spacer()
                        Text("\(items.count)").font(.system(size: 12)).foregroundStyle(Theme.faint)
                    }
                    .padding(.horizontal, 4).padding(.top, 4)

                    ForEach(items) { c in
                        ItemCardView(content: c, showBrand: false, showStatus: true, onOpen: { onOpen(c.id) })
                    }

                    Button("＋ Add") { onAdd(b.id) }
                        .buttonStyle(.plain)
                        .font(.system(size: 13)).foregroundStyle(Theme.faint)
                        .frame(maxWidth: .infinity)
                        .padding(7)
                        .overlay(RoundedRectangle(cornerRadius: 9).strokeBorder(style: StrokeStyle(lineWidth: 1, dash: [4, 3])).foregroundStyle(Theme.border))
                }
                .padding(10)
                .frame(minHeight: 300, alignment: .top)
                .background(Theme.panel2)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
        }
    }
}
