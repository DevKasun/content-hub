import SwiftUI
import UniformTypeIdentifiers

/// Mirrors the web app's thumbnail picker: add via click/drop/paste, star one image as the
/// card cover, remove images. Optionally shows a note when a fallback (the linked idea's
/// cover) would otherwise be used.
struct ImagePickerField: View {
    @Binding var images: [String]
    @Binding var cover: String
    var fallbackNote: String? = nil
    var onLightbox: (String) -> Void

    @State private var showPicker = false
    @State private var isTargeted = false
    @State private var adding = false

    private let columns = [GridItem(.adaptive(minimum: 130), spacing: 10)]

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if !images.isEmpty {
                LazyVGrid(columns: columns, spacing: 10) {
                    ForEach(images, id: \.self) { id in
                        imageTile(id)
                    }
                }
            }

            Button {
                showPicker = true
            } label: {
                HStack {
                    Spacer()
                    Text(adding ? "Adding…" : "🖼️ Add images: click, drop files here, or paste")
                        .font(.system(size: 13))
                        .foregroundStyle(isTargeted ? Theme.accent : Theme.muted)
                    Spacer()
                }
                .padding(14)
            }
            .buttonStyle(.plain)
            .background(isTargeted ? Theme.accentSoft : .clear)
            .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(style: StrokeStyle(lineWidth: 1.5, dash: [5, 4])).foregroundStyle(isTargeted ? Theme.accent : Theme.border))
            .clipShape(RoundedRectangle(cornerRadius: 10))
            .onDrop(of: [UTType.image], isTargeted: $isTargeted) { providers in
                addFrom(providers: providers)
                return true
            }

            if let note = displayNote {
                Text(note).font(.system(size: 12)).foregroundStyle(Theme.faint)
            }
        }
        .fileImporter(isPresented: $showPicker, allowedContentTypes: [.image], allowsMultipleSelection: true) { result in
            if case .success(let urls) = result { addFrom(urls: urls) }
        }
        .onPasteCommand(of: [UTType.image]) { providers in
            addFrom(providers: providers)
        }
    }

    private var displayNote: String? {
        if images.isEmpty, let fallbackNote { return fallbackNote }
        return nil
    }

    private func imageTile(_ id: String) -> some View {
        let isCover = (cover.isEmpty ? images.first : cover) == id
        return ZStack(alignment: .topLeading) {
            ThumbImage(id: id, cornerRadius: 9)
                .overlay(RoundedRectangle(cornerRadius: 9).stroke(isCover ? Theme.accent : .clear, lineWidth: 2))
                .onTapGesture { onLightbox(id) }

            if isCover && images.count > 1 {
                Text("Shown on card")
                    .font(.system(size: 11)).foregroundStyle(.white)
                    .padding(.horizontal, 7).padding(.vertical, 1)
                    .background(Theme.accent).clipShape(Capsule())
                    .padding(5)
            }

            VStack {
                Spacer()
                HStack(spacing: 4) {
                    Spacer()
                    if !isCover {
                        Button { cover = id } label: {
                            Text("★ Use").font(.system(size: 11.5)).foregroundStyle(.white)
                                .padding(.horizontal, 7).padding(.vertical, 3)
                                .background(Color.black.opacity(0.65)).clipShape(RoundedRectangle(cornerRadius: 6))
                        }.buttonStyle(.plain)
                    }
                    Button {
                        images.removeAll { $0 == id }
                        if cover == id { cover = images.first ?? "" }
                    } label: {
                        Text("✕").font(.system(size: 11.5)).foregroundStyle(.white)
                            .padding(.horizontal, 7).padding(.vertical, 3)
                            .background(Color.black.opacity(0.65)).clipShape(RoundedRectangle(cornerRadius: 6))
                    }.buttonStyle(.plain)
                }
            }
            .padding(4)
        }
    }

    private func addFrom(urls: [URL]) {
        adding = true
        for url in urls {
            let accessed = url.startAccessingSecurityScopedResource()
            defer { if accessed { url.stopAccessingSecurityScopedResource() } }
            guard let data = try? Data(contentsOf: url) else { continue }
            let type = UTType(filenameExtension: url.pathExtension)
            if let id = ImageStore.shared.importImage(from: data, utType: type) {
                images.append(id)
                if cover.isEmpty { cover = id }
            }
        }
        adding = false
    }

    private func addFrom(providers: [NSItemProvider]) {
        adding = true
        let group = DispatchGroup()
        for provider in providers {
            guard let typeId = provider.registeredTypeIdentifiers.first(where: { UTType($0)?.conforms(to: .image) == true }) else { continue }
            group.enter()
            provider.loadDataRepresentation(forTypeIdentifier: typeId) { data, _ in
                defer { group.leave() }
                guard let data else { return }
                let type = UTType(typeId)
                DispatchQueue.main.async {
                    if let id = ImageStore.shared.importImage(from: data, utType: type) {
                        images.append(id)
                        if cover.isEmpty { cover = id }
                    }
                }
            }
        }
        group.notify(queue: .main) { adding = false }
    }
}
