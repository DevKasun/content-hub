import SwiftUI

struct IdeaEditorView: View {
    @EnvironmentObject var store: AppStore
    @Environment(\.dismiss) var dismiss
    let target: IdeaSheetTarget
    var onMakeContent: ((ContentItem) -> Void)? = nil

    @State private var name = ""
    @State private var brand = ""
    @State private var topic = ""
    @State private var platforms: [String] = []
    @State private var notes = ""
    @State private var used = false
    @State private var images: [String] = []
    @State private var cover = ""
    @State private var lightboxId: String? = nil
    @State private var isNew = true
    @State private var ideaId = ""
    @State private var nameError = false

    var body: some View {
        ZStack {
            SheetChrome(title: isNew ? "New idea" : "Edit idea", wide: false, onClose: { dismiss() }) {
                FieldBlock(label: "Name") {
                    DarkTextField(placeholder: "What's the idea?", text: $name, isInvalid: nameError)
                        .onChange(of: name) { _, _ in nameError = false }
                    if nameError { FieldError(message: "Name is required.") }
                }
                HStack(spacing: 12) {
                    FieldBlock(label: "Brand") {
                        StringPicker(placeholder: "Choose a brand", selection: $brand, options: Brand.all.map { ($0.id, $0.name) })
                    }
                    FieldBlock(label: "Topic type") {
                        StringPicker(placeholder: "Topic type", selection: $topic, options: Catalog.topics.map { ($0, $0) })
                    }
                }
                FieldBlock(label: "Platform") { MultiChipPicker(options: Catalog.platforms, selection: $platforms) }
                FieldBlock(label: "Thumbnails") {
                    ImagePickerField(images: $images, cover: $cover, onLightbox: { lightboxId = $0 })
                }
                FieldBlock(label: "Notes") { DarkTextArea(placeholder: "Notes, hooks, links, anything…", text: $notes) }
                FieldBlock(label: "Is used for make content?") {
                    Toggle(isOn: $used) { Text(used ? "✅ Yes" : "❌ Not yet") }
                        .toggleStyle(.switch)
                }
                if !ideaId.isEmpty {
                    let linked = store.state.contents.filter { $0.ideaId == ideaId }
                    if !linked.isEmpty {
                        FieldBlock(label: "Content made from this idea") {
                            VStack(spacing: 0) {
                                ForEach(linked) { c in
                                    HStack {
                                        Text(c.name.isEmpty ? "Untitled" : c.name)
                                        Spacer()
                                        StatusTag(status: c.statusEnum)
                                    }
                                    .padding(.vertical, 6)
                                }
                            }
                            .cardStyle(padding: 10)
                        }
                    }
                }
            } footer: {
                if !isNew {
                    Button(role: .destructive) {
                        store.deleteIdea(ideaId)
                        dismiss()
                    } label: { Text("Delete") }
                    .buttonStyle(PillButtonStyle())
                    .foregroundStyle(Theme.danger)
                }
                Spacer()
                Button("Make content →") {
                    guard let saved = doSave() else { nameError = true; return }
                    let c = store.ideaToContent(saved)
                    dismiss()
                    onMakeContent?(c)
                }.buttonStyle(PillButtonStyle())
                Button("Save") {
                    if doSave() != nil { dismiss() } else { nameError = true }
                }.buttonStyle(PillButtonStyle(primary: true))
            }
            .cardStyle(padding: 0)

            if let lightboxId {
                LightboxOverlay(id: lightboxId) { self.lightboxId = nil }
            }
        }
        .onAppear(perform: load)
    }

    private func load() {
        if let id = target.ideaId, let idea = store.findIdea(id) {
            isNew = false
            ideaId = idea.id
            name = idea.name; brand = idea.brand; topic = idea.topic
            platforms = idea.platforms; notes = idea.notes; used = idea.used
            images = idea.images; cover = idea.cover
        } else {
            isNew = true
            brand = target.presetBrand
        }
    }

    @discardableResult
    private func doSave() -> Idea? {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        var idea = Idea(id: ideaId.isEmpty ? UID.make() : ideaId)
        idea.name = trimmed; idea.brand = brand; idea.topic = topic
        idea.platforms = platforms; idea.notes = notes; idea.used = used
        idea.images = images; idea.cover = cover.isEmpty ? (images.first ?? "") : cover
        if isNew { idea.created = ISO.now() } else if let existing = store.findIdea(ideaId) { idea.created = existing.created }
        let saved = store.upsertIdea(idea)
        ideaId = saved.id
        isNew = false
        return saved
    }
}
