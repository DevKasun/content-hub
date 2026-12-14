import SwiftUI

struct StyleEditorView: View {
    @EnvironmentObject var store: AppStore
    let brand: Brand
    @State private var text = ""
    @State private var status = ""
    @State private var loaded = false

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Writing and storytelling style").font(.system(size: 16, weight: .semibold)).foregroundStyle(Theme.text)
                Spacer()
                Text(status).font(.system(size: 12)).foregroundStyle(Theme.faint)
                Button("Copy") { copyToClipboard(text) }.buttonStyle(PillButtonStyle())
            }
            DarkTextArea(placeholder: "How do you write and tell stories for \(brand.name)? Tone, structure, hooks, words you use and avoid, visual style…", text: $text, minHeight: 440)
                .font(.system(size: 14))
                .onChange(of: text) { _, newValue in
                    guard loaded else { return }
                    store.setBrandStyle(brand.id, style: newValue)
                    status = "Saved"
                }
        }
        .cardStyle()
        .onAppear {
            text = store.brandSettings(brand.id).style
            status = "Saves as you type"
            loaded = true
        }
    }
}
