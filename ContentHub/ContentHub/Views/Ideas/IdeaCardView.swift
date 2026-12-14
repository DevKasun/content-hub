import SwiftUI

struct IdeaCardView: View {
    @EnvironmentObject var store: AppStore
    let idea: Idea
    var onOpen: () -> Void
    var onMakeContent: (ContentItem) -> Void

    var body: some View {
        let linkedCount = store.state.contents.filter { $0.ideaId == idea.id }.count
        VStack(alignment: .leading, spacing: 9) {
            if let cover = store.coverOfIdea(idea) {
                ZStack(alignment: .bottomTrailing) {
                    ThumbImage(id: cover)
                    if idea.images.count > 1 {
                        Text("🖼️ \(idea.images.count)")
                            .font(.system(size: 11)).foregroundStyle(.white)
                            .padding(.horizontal, 7).padding(.vertical, 1)
                            .background(Color.black.opacity(0.6)).clipShape(Capsule())
                            .padding(6)
                    }
                }
            }
            HStack(spacing: 6) {
                BrandTag(brandId: idea.brand)
                if !idea.topic.isEmpty { PlainTag(text: idea.topic) }
            }
            Text(idea.name.isEmpty ? "Untitled idea" : idea.name)
                .font(.system(size: 14.5, weight: .semibold))
                .foregroundStyle(Theme.text)
            if !idea.notes.isEmpty {
                Text(idea.notes).font(.system(size: 13)).foregroundStyle(Theme.muted).lineLimit(3)
            }
            if !idea.platforms.isEmpty {
                FlowLayout(spacing: 6) { ForEach(idea.platforms, id: \.self) { PlainTag(text: $0) } }
            }
            Spacer(minLength: 0)
            HStack {
                Button {
                    store.toggleIdeaUsed(idea.id)
                } label: {
                    Text(idea.used ? "✅ Used" : "❌ Not yet").font(.system(size: 12))
                }
                .buttonStyle(.plain)
                .padding(.horizontal, 9).padding(.vertical, 2)
                .background(idea.used ? Color(hex: "#0f2a22") : .clear)
                .foregroundStyle(idea.used ? Color(hex: "#34d399") : Theme.muted)
                .clipShape(Capsule())
                .overlay(Capsule().stroke(idea.used ? Color(hex: "#14532d") : Theme.border, lineWidth: 1))

                Spacer()
                if linkedCount > 0 {
                    Text("🎬 \(linkedCount) content").font(.system(size: 12)).foregroundStyle(Theme.faint)
                } else {
                    Button("Make content →") { onMakeContent(store.ideaToContent(idea)) }
                        .buttonStyle(PillButtonStyle())
                }
            }
        }
        .padding(14)
        .frame(minHeight: 180, alignment: .topLeading)
        .background(Theme.panel)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(Theme.border, lineWidth: 1))
        .contentShape(Rectangle())
        .onTapGesture { onOpen() }
    }
}
