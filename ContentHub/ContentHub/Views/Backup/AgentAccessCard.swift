import SwiftUI
import AppKit

/// Settings card for the built-in MCP server that lets AI agents work with Content Hub.
struct AgentAccessCard: View {
    @EnvironmentObject var mcp: MCPController
    var show: (String) -> Void

    @State private var portText = ""
    @State private var confirmNewToken = false

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("🤖 AI agent access (MCP)").font(.system(size: 16, weight: .semibold)).foregroundStyle(Theme.text)
                Spacer()
                Toggle("", isOn: Binding(get: { mcp.enabled }, set: { mcp.setEnabled($0) }))
                    .toggleStyle(.switch).labelsHidden()
            }
            Text("Let AI agents like Claude read and change your ideas, content and brand styles. Only apps on this Mac that have the token can connect.")
                .foregroundStyle(Theme.muted)

            HStack(spacing: 6) {
                Circle().fill(statusColor).frame(width: 8, height: 8)
                Text(statusText).font(.system(size: 12)).foregroundStyle(Theme.faint)
            }

            if mcp.enabled {
                HStack(spacing: 8) {
                    Text("Port").font(.system(size: 12)).foregroundStyle(Theme.muted)
                    DarkTextField(placeholder: "\(MCPController.defaultPort)", text: $portText)
                        .frame(width: 80)
                        .onSubmit(applyPort)
                    Button("Apply", action: applyPort).buttonStyle(PillButtonStyle())
                        .disabled(portText == "\(mcp.port)")
                }
                Text(mcp.endpoint).font(.system(size: 12, design: .monospaced)).foregroundStyle(Theme.faint)
                    .textSelection(.enabled)

                HStack {
                    Button("Copy Claude Code command") { copy(mcp.claudeCodeCommand, "Command copied") }
                        .buttonStyle(PillButtonStyle(primary: true))
                    Button("Copy JSON config") { copy(mcp.clientConfigJSON, "Config copied") }
                        .buttonStyle(PillButtonStyle())
                }
                HStack {
                    Button("Copy token") { copy(mcp.token, "Token copied") }.buttonStyle(PillButtonStyle())
                    Button("New token") { confirmNewToken = true }.buttonStyle(PillButtonStyle())
                }
                Text("Agents can delete ideas, content and prompts. Most apps ask you before they run a delete.")
                    .font(.system(size: 12)).foregroundStyle(Theme.faint)
            }
        }
        .cardStyle()
        .onAppear { portText = "\(mcp.port)" }
        .alert("Make a new token?", isPresented: $confirmNewToken) {
            Button("New token", role: .destructive) {
                mcp.regenerateToken()
                show("New token made. Update your agent's settings.")
            }
            Button("Cancel", role: .cancel) { }
        } message: {
            Text("Agents set up with the old token will stop working until you give them the new one.")
        }
    }

    private var statusText: String {
        switch mcp.status {
        case .off: return "Off"
        case .starting: return "Starting…"
        case .running: return "Running on port \(mcp.port)"
        case .failed(let message): return message
        }
    }

    private var statusColor: Color {
        switch mcp.status {
        case .running: return ContentStatus.published.color
        case .starting: return ContentStatus.pending.color
        case .failed: return Theme.danger
        case .off: return Theme.faint
        }
    }

    private func applyPort() {
        guard let value = Int(portText.trimmingCharacters(in: .whitespaces)), mcp.setPort(value) else {
            show("Use a port from 1024 to 65535.")
            portText = "\(mcp.port)"
            return
        }
    }

    private func copy(_ text: String, _ message: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
        show(message)
    }
}
