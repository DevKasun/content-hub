import SwiftUI
import AppKit
import UniformTypeIdentifiers

struct BackupSettingsView: View {
    @EnvironmentObject var store: AppStore
    @State private var toastMessage: String? = nil
    @State private var confirmErase = false

    var body: some View {
        ZStack {
            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Backup & settings").font(.system(size: 24, weight: .bold)).foregroundStyle(Theme.text)
                    Text("Your data is stored only on this device, in this app's own folder. Nothing is sent to the internet.").foregroundStyle(Theme.muted)
                }

                LazyVGrid(columns: [GridItem(.flexible(minimum: 300)), GridItem(.flexible(minimum: 300))], alignment: .leading, spacing: 14) {
                    backupCard
                    AgentAccessCard(show: show)
                    offlineCard
                    appearanceCard
                    eraseCard
                }
            }

            if let toastMessage {
                VStack {
                    Spacer()
                    Text(toastMessage)
                        .font(.system(size: 13.5)).foregroundStyle(.white)
                        .padding(.horizontal, 16).padding(.vertical, 10)
                        .background(Color(hex: "#111827")).clipShape(RoundedRectangle(cornerRadius: 10))
                        .padding(.bottom, 20)
                }
                .transition(.opacity)
            }
        }
    }

    private var backupCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("💾 Backup").font(.system(size: 16, weight: .semibold)).foregroundStyle(Theme.text)
            Text("Export a file with all your ideas, content, images, writing styles and prompts. Keep it in iCloud, Google Drive or a USB stick. You can import it here, or into the content-hub.html web app, on another computer.")
                .foregroundStyle(Theme.muted)
            Text("\(lastBackupText()) Stored data: \(Int(Double(store.storedBytes()) / 1024).formatted()) KB, plus \(store.referencedImageIDs().count) images.")
                .font(.system(size: 12)).foregroundStyle(Theme.faint)
            HStack {
                Button("Export backup", action: exportBackup).buttonStyle(PillButtonStyle(primary: true))
                Button("Import backup", action: importBackup).buttonStyle(PillButtonStyle())
            }
        }
        .cardStyle()
    }

    private var appearanceCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("🎨 Appearance").font(.system(size: 16, weight: .semibold)).foregroundStyle(Theme.text)
            Text("Choose how Content Hub looks. System follows your Mac's setting.").foregroundStyle(Theme.muted)
            Picker("Appearance", selection: Binding(
                get: { AppearanceMode(setting: store.state.settings.theme) },
                set: { store.setAppearance($0) })) {
                ForEach(AppearanceMode.allCases) { Text($0.label).tag($0) }
            }
            .pickerStyle(.segmented).labelsHidden().frame(maxWidth: 280)
        }
        .cardStyle()
    }

    private var offlineCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("📴 Working offline").font(.system(size: 16, weight: .semibold)).foregroundStyle(Theme.text)
            Text("Content Hub never connects to the internet. Everything is saved to this Mac the moment you make a change. If you turn on AI agent access, it only accepts connections from this Mac.")
                .foregroundStyle(Theme.muted)
            Text("Export a backup now and then in case you ever reinstall or move to another Mac.")
                .font(.system(size: 12)).foregroundStyle(Theme.faint)
        }
        .cardStyle()
    }

    private var eraseCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Start over").font(.system(size: 16, weight: .semibold)).foregroundStyle(Theme.danger)
            Text("Delete every idea and content item and reset the brand pages. Export a backup first if you might want it back.")
                .foregroundStyle(Theme.muted)
            Button("Erase all data") { confirmErase = true }
                .buttonStyle(PillButtonStyle()).foregroundStyle(Theme.danger)
        }
        .cardStyle()
        .alert("Delete everything in this Content Hub?", isPresented: $confirmErase) {
            Button("Erase", role: .destructive) {
                store.eraseAll()
                show("Everything was reset")
            }
            Button("Cancel", role: .cancel) { }
        } message: {
            Text("This can't be undone unless you have a backup.")
        }
    }

    private func lastBackupText() -> String {
        guard let last = store.state.lastBackup else { return "No backup yet." }
        return "Last backup \(RelativeDateText.short(last))."
    }

    private func exportBackup() {
        let data = store.exportBackup()
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.json]
        panel.nameFieldStringValue = "content-hub-backup-\(todayISODate()).json"
        panel.begin { response in
            guard response == .OK, let url = panel.url else { return }
            do {
                try data.write(to: url, options: .atomic)
                show("Backup saved")
            } catch {
                show("Couldn't save the backup file.")
            }
        }
    }

    private func importBackup() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.json]
        panel.allowsMultipleSelection = false
        panel.begin { response in
            guard response == .OK, let url = panel.url else { return }
            let accessed = url.startAccessingSecurityScopedResource()
            defer { if accessed { url.stopAccessingSecurityScopedResource() } }
            guard let data = try? Data(contentsOf: url) else { show("Couldn't read that file."); return }

            let probe = try? JSONDecoder().decode(BackupFile.self, from: data)
            guard let probe else { show("That file isn't a Content Hub backup."); return }

            let alert = NSAlert()
            alert.messageText = "Replace what's in the app now with this backup?"
            alert.informativeText = "\(probe.ideas.count) ideas, \(probe.contents.count) content items."
            alert.addButton(withTitle: "Replace")
            alert.addButton(withTitle: "Cancel")
            guard alert.runModal() == .alertFirstButtonReturn else { return }

            do {
                try store.importBackup(data)
                show("Backup imported")
            } catch {
                show(error.localizedDescription)
            }
        }
    }

    private func show(_ msg: String) {
        withAnimation { toastMessage = msg }
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.4) {
            withAnimation { toastMessage = nil }
        }
    }
}
