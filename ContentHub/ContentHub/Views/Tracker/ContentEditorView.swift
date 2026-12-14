import SwiftUI

struct ContentEditorView: View {
    @EnvironmentObject var store: AppStore
    @Environment(\.dismiss) var dismiss
    let target: ContentSheetTarget

    @State private var name = ""
    @State private var brand = ""
    @State private var status = ContentStatus.pending.rawValue
    @State private var format = ""
    @State private var platforms: [String] = []
    @State private var hasDate = false
    @State private var date = Date()
    @State private var link = ""
    @State private var ideaId = ""
    @State private var notes = ""
    @State private var images: [String] = []
    @State private var cover = ""
    @State private var lightboxId: String? = nil
    @State private var isNew = true
    @State private var contentId = ""
    @State private var nameError = false

    var body: some View {
        ZStack {
            SheetChrome(title: isNew ? "New content" : "Edit content", wide: true, onClose: { dismiss() }) {
                FieldBlock(label: "Name") {
                    DarkTextField(placeholder: "Title of the video or post", text: $name, isInvalid: nameError)
                        .onChange(of: name) { _, _ in nameError = false }
                    if nameError { FieldError(message: "Name is required.") }
                }
                HStack(spacing: 12) {
                    FieldBlock(label: "Brand") {
                        StringPicker(placeholder: "Choose a brand", selection: $brand, options: Brand.all.map { ($0.id, $0.name) })
                    }
                    FieldBlock(label: "Status") {
                        StringPicker(selection: $status, options: ContentStatus.allCases.map { ($0.rawValue, "\($0.emoji) \($0.name)") })
                    }
                }
                HStack(spacing: 12) {
                    FieldBlock(label: "Format") {
                        StringPicker(placeholder: "Format", selection: $format, options: Catalog.formats.map { ($0, $0) })
                    }
                    FieldBlock(label: "Planning to publish") {
                        HStack {
                            Toggle("", isOn: $hasDate).labelsHidden().toggleStyle(.checkbox)
                            if hasDate {
                                DatePicker("", selection: $date, displayedComponents: .date).labelsHidden()
                            } else {
                                Text("No date set").foregroundStyle(Theme.faint).font(.system(size: 13))
                            }
                        }
                    }
                }
                FieldBlock(label: "Platform") { MultiChipPicker(options: Catalog.platforms, selection: $platforms) }
                FieldBlock(label: "Idea") {
                    VStack(alignment: .leading, spacing: 8) {
                        StringPicker(placeholder: "No linked idea", selection: $ideaId, options: ideaOptions)
                        if let idea = store.findIdea(ideaId), let cv = store.coverOfIdea(idea) {
                            HStack(spacing: 8) {
                                MiniThumb(id: cv)
                                Text("Thumbnail from the idea").font(.system(size: 12)).foregroundStyle(Theme.faint)
                            }
                        }
                    }
                }
                FieldBlock(label: "Thumbnails") {
                    ImagePickerField(images: $images, cover: $cover, fallbackNote: fallbackNoteText, onLightbox: { lightboxId = $0 })
                }
                FieldBlock(label: "Published link") { DarkTextField(placeholder: "https://…", text: $link) }
                FieldBlock(label: "Notes") { DarkTextArea(placeholder: "Script notes, hook, thumbnail idea, checklist…", text: $notes, minHeight: 140) }
            } footer: {
                if !isNew {
                    Button(role: .destructive) {
                        store.deleteContent(contentId)
                        dismiss()
                    } label: { Text("Delete") }.buttonStyle(PillButtonStyle()).foregroundStyle(Theme.danger)
                }
                if !isNew, let url = safeURL(link) {
                    Link(destination: url) { Text("Open link ↗") }.buttonStyle(PillButtonStyle())
                }
                Spacer()
                Button("Cancel") { dismiss() }.buttonStyle(PillButtonStyle())
                Button("Save") {
                    guard !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { nameError = true; return }
                    doSave()
                    dismiss()
                }.buttonStyle(PillButtonStyle(primary: true))
            }
            .cardStyle(padding: 0)

            if let lightboxId {
                LightboxOverlay(id: lightboxId) { self.lightboxId = nil }
            }
        }
        .onAppear(perform: load)
    }

    private var ideaOptions: [(value: String, label: String)] {
        store.state.ideas.sorted { $0.name < $1.name }.map { i in
            let b = Brand.byID(i.brand)
            let label = (i.name.isEmpty ? "Untitled" : i.name) + (b != nil ? "  ·  \(b!.name)" : "")
            return (i.id, label)
        }
    }

    private var fallbackNoteText: String? {
        guard let idea = store.findIdea(ideaId), store.coverOfIdea(idea) != nil else { return nil }
        return "No images of its own yet, so the card shows the image from its idea."
    }

    private func load() {
        if let id = target.contentId, let c = store.findContent(id) {
            isNew = false
            contentId = c.id
            name = c.name; brand = c.brand; status = c.status; format = c.format
            platforms = c.platforms; link = c.link; ideaId = c.ideaId; notes = c.notes
            images = c.images; cover = c.cover
            if let d = parseISODate(c.date) { hasDate = true; date = d } else { hasDate = false }
        } else {
            isNew = true
            brand = target.presetBrand
            status = (target.presetStatus ?? .pending).rawValue
            if !target.presetDate.isEmpty, let d = parseISODate(target.presetDate) { hasDate = true; date = d }
        }
    }

    @discardableResult
    private func doSave() -> ContentItem {
        var c = ContentItem(id: contentId.isEmpty ? UID.make() : contentId)
        c.name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        c.brand = brand; c.status = status; c.format = format; c.platforms = platforms
        c.date = hasDate ? formatISODate(date) : ""
        c.link = link.trimmingCharacters(in: .whitespacesAndNewlines)
        c.ideaId = ideaId; c.notes = notes
        c.images = images; c.cover = cover.isEmpty ? (images.first ?? "") : cover
        if isNew { c.created = ISO.now() } else if let existing = store.findContent(contentId) { c.created = existing.created }
        let saved = store.upsertContent(c)
        contentId = saved.id
        isNew = false
        return saved
    }
}
