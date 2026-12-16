import SwiftUI

struct PromptEditorView: View {
    @EnvironmentObject var store: AppStore
    @Environment(\.dismiss) var dismiss
    let target: PromptSheetTarget

    @State private var title = ""
    @State private var category = ""
    @State private var body_ = ""
    @State private var isNew = true
    @State private var promptId = ""
    @State private var titleError = false

    private var brandName: String { Brand.byID(target.brandId)?.name ?? "" }

    var body: some View {
        SheetChrome(title: (isNew ? "New prompt · " : "Edit prompt · ") + brandName, wide: true, onClose: { dismiss() }) {
            HStack(spacing: 12) {
                FieldBlock(label: "Name") {
                    DarkTextField(placeholder: "Prompt name", text: $title, isInvalid: titleError)
                        .onChange(of: title) { _, _ in titleError = false }
                    if titleError { FieldError(message: "Name is required.") }
                }
                FieldBlock(label: "Category") { DarkTextField(placeholder: "Category (Research, Script…)", text: $category) }
            }
            FieldBlock(label: "Prompt") {
                DarkTextArea(placeholder: "Write the prompt. Use [brackets] for the parts you fill in.", text: $body_, minHeight: 360)
                    .font(.system(size: 13, design: .monospaced))
            }
        } footer: {
            if !isNew {
                Button(role: .destructive) {
                    store.deletePrompt(brand: target.brandId, id: promptId)
                    dismiss()
                } label: { Text("Delete") }.buttonStyle(PillButtonStyle()).foregroundStyle(Theme.danger)
            }
            Button("Copy") { copyToClipboard(body_) }.buttonStyle(PillButtonStyle())
            Spacer()
            Button("Cancel") { dismiss() }.buttonStyle(PillButtonStyle())
            Button("Save") {
                guard !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { titleError = true; return }
                var p = PromptItem(id: promptId.isEmpty ? UID.make() : promptId)
                p.title = title.trimmingCharacters(in: .whitespacesAndNewlines)
                p.category = category.trimmingCharacters(in: .whitespacesAndNewlines)
                p.body = body_
                store.upsertPrompt(brand: target.brandId, prompt: p)
                dismiss()
            }.buttonStyle(PillButtonStyle(primary: true)).keyboardShortcut(.defaultAction)
        }
        .onAppear(perform: load)
    }

    private func load() {
        if let id = target.promptId, let p = store.brandSettings(target.brandId).prompts.first(where: { $0.id == id }) {
            isNew = false
            promptId = p.id
            title = p.title; category = p.category; body_ = p.body
        } else {
            isNew = true
        }
    }
}
