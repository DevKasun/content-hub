import SwiftUI

struct BrandEditorView: View {
    @EnvironmentObject var store: AppStore
    @Environment(\.dismiss) var dismiss

    @State private var name = ""
    @State private var desc = ""
    @State private var emoji = "🏷️"
    @State private var color = Color(hex: "#6366f1")
    @State private var nameError = false

    var body: some View {
        SheetChrome(title: "New brand", onClose: { dismiss() }) {
            FieldBlock(label: "Name") {
                DarkTextField(placeholder: "e.g. Side Project", text: $name, isInvalid: nameError)
                    .onChange(of: name) { _, _ in nameError = false }
                if nameError { FieldError(message: "Name is required.") }
            }
            FieldBlock(label: "Description") {
                DarkTextField(placeholder: "What this brand is about", text: $desc)
            }
            HStack(spacing: 16) {
                FieldBlock(label: "Emoji") {
                    DarkTextField(placeholder: "🏷️", text: $emoji).frame(width: 70)
                }
                FieldBlock(label: "Color") {
                    ColorPicker("", selection: $color, supportsOpacity: false).labelsHidden()
                }
            }
        } footer: {
            Spacer()
            Button("Cancel") { dismiss() }.buttonStyle(PillButtonStyle())
            Button("Add brand") {
                let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !trimmedName.isEmpty else { nameError = true; return }
                let trimmedEmoji = emoji.trimmingCharacters(in: .whitespacesAndNewlines)
                store.addBrand(
                    name: trimmedName,
                    desc: desc.trimmingCharacters(in: .whitespacesAndNewlines),
                    emoji: trimmedEmoji.isEmpty ? "🏷️" : trimmedEmoji,
                    hex: color.hexString
                )
                dismiss()
            }.buttonStyle(PillButtonStyle(primary: true)).keyboardShortcut(.defaultAction)
        }
    }
}
