import SwiftUI

struct BrandTag: View {
    let brandId: String
    var body: some View {
        if let b = Brand.byID(brandId) {
            HStack(spacing: 5) {
                Circle().fill(b.color).frame(width: 7, height: 7)
                Text(b.name).fontWeight(.semibold)
            }
            .tagStyle(color: b.color)
        }
    }
}

struct StatusTag: View {
    let status: ContentStatus
    var body: some View {
        Text("\(status.emoji) \(status.name)").tagStyle(color: status.color)
    }
}

struct PlainTag: View {
    let text: String
    var color: Color? = nil
    var body: some View {
        Text(text).tagStyle(color: color ?? Theme.muted)
    }
}

/// Thumbnail image loaded from the on-device ImageStore.
struct ThumbImage: View {
    let id: String?
    var cornerRadius: CGFloat = 9
    var aspect: CGFloat = 16.0 / 9.0

    var body: some View {
        RoundedRectangle(cornerRadius: cornerRadius)
            .fill(Theme.panel2)
            .aspectRatio(aspect, contentMode: .fit)
            .overlay {
                if let id, let img = ImageStore.shared.image(for: id) {
                    Image(nsImage: img).resizable().scaledToFill()
                        .clipShape(RoundedRectangle(cornerRadius: cornerRadius))
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: cornerRadius))
    }
}

struct MiniThumb: View {
    let id: String?
    var body: some View {
        RoundedRectangle(cornerRadius: 5)
            .fill(Theme.panel2)
            .frame(width: 56, height: 32)
            .overlay {
                if let id, let img = ImageStore.shared.image(for: id) {
                    Image(nsImage: img).resizable().scaledToFill()
                        .frame(width: 56, height: 32).clipShape(RoundedRectangle(cornerRadius: 5))
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 5))
    }
}

struct EmptyStateView: View {
    let icon: String
    let title: String
    var subtitle: String = ""
    var action: (() -> Void)? = nil
    var actionLabel: String = ""

    var body: some View {
        VStack(spacing: 6) {
            Text(icon).font(.system(size: 28))
            Text(title).fontWeight(.semibold).foregroundStyle(Theme.text)
            if !subtitle.isEmpty { Text(subtitle).foregroundStyle(Theme.muted) }
            if let action {
                Button(actionLabel, action: action).buttonStyle(PillButtonStyle(primary: true)).padding(.top, 6)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(36)
        .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(style: StrokeStyle(lineWidth: 1, dash: [4, 3])).foregroundStyle(Theme.border))
    }
}

struct SegmentedChips<T: Hashable>: View {
    let options: [(T, String)]
    @Binding var selection: T
    var body: some View {
        HStack(spacing: 2) {
            ForEach(options, id: \.0) { opt in
                Button(opt.1) { selection = opt.0 }
                    .buttonStyle(.plain)
                    .font(.system(size: 13, weight: selection == opt.0 ? .semibold : .regular))
                    .padding(.horizontal, 11).padding(.vertical, 5)
                    .background(selection == opt.0 ? Theme.panel : .clear)
                    .foregroundStyle(selection == opt.0 ? Theme.text : Theme.muted)
                    .clipShape(RoundedRectangle(cornerRadius: 7))
            }
        }
        .padding(3)
        .background(Theme.panel2)
        .clipShape(RoundedRectangle(cornerRadius: 9))
    }
}

struct MultiChipPicker: View {
    let options: [String]
    @Binding var selection: [String]
    var body: some View {
        FlowLayout(spacing: 6) {
            ForEach(options, id: \.self) { opt in
                Button(opt) {
                    if let idx = selection.firstIndex(of: opt) { selection.remove(at: idx) } else { selection.append(opt) }
                }
                .buttonStyle(ChipButtonStyle(on: selection.contains(opt)))
            }
        }
    }
}

/// Simple wrapping layout for chip rows.
struct FlowLayout: Layout {
    var spacing: CGFloat = 6
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? .infinity
        var x: CGFloat = 0, y: CGFloat = 0, rowHeight: CGFloat = 0
        for v in subviews {
            let size = v.sizeThatFits(.unspecified)
            if x + size.width > width, x > 0 { x = 0; y += rowHeight + spacing; rowHeight = 0 }
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
        return CGSize(width: width.isFinite ? width : x, height: y + rowHeight)
    }
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x: CGFloat = bounds.minX, y: CGFloat = bounds.minY, rowHeight: CGFloat = 0
        for v in subviews {
            let size = v.sizeThatFits(.unspecified)
            if x + size.width > bounds.maxX, x > bounds.minX { x = bounds.minX; y += rowHeight + spacing; rowHeight = 0 }
            v.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
    }
}

struct LightboxOverlay: View {
    let id: String
    var onClose: () -> Void
    var body: some View {
        ZStack {
            Color.black.opacity(0.85).ignoresSafeArea()
            if let img = ImageStore.shared.image(for: id) {
                Image(nsImage: img).resizable().scaledToFit().padding(24)
            }
        }
        .onTapGesture { onClose() }
    }
}
