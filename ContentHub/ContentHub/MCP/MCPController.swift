import Foundation
import Network
import Security

/// Owns the MCP server's settings (on/off, port, token) and starts or stops it.
/// Settings live in UserDefaults, not in AppState, so the token never ends up in a backup file.
@MainActor
final class MCPController: ObservableObject {
    enum Status: Equatable {
        case off, starting, running
        case failed(String)
    }

    static let defaultPort: UInt16 = 7823

    @Published private(set) var enabled: Bool
    @Published private(set) var port: UInt16
    @Published private(set) var token: String
    @Published private(set) var status: Status = .off

    private let tools: MCPTools
    private var server: MCPHTTPServer?
    private var router: MCPRouter?
    private var generation = 0 // ignores late state updates from a server that was replaced
    private let defaults = UserDefaults.standard

    private enum Key {
        static let enabled = "mcp.enabled", port = "mcp.port", token = "mcp.token"
    }

    init(store: AppStore) {
        tools = MCPTools(store: store)
        enabled = defaults.bool(forKey: Key.enabled)
        let savedPort = defaults.integer(forKey: Key.port)
        port = (1024...65535).contains(savedPort) ? UInt16(savedPort) : Self.defaultPort
        if let saved = defaults.string(forKey: Key.token), !saved.isEmpty {
            token = saved
        } else {
            token = Self.makeToken()
            defaults.set(token, forKey: Key.token)
        }
        if enabled { start() }
    }

    var endpoint: String { "http://127.0.0.1:\(port)\(MCPHTTPServer.path)" }

    var claudeCodeCommand: String {
        "claude mcp add --transport http content-hub \(endpoint) --header \"Authorization: Bearer \(token)\""
    }

    var clientConfigJSON: String {
        """
        {
          "mcpServers": {
            "content-hub": {
              "type": "http",
              "url": "\(endpoint)",
              "headers": { "Authorization": "Bearer \(token)" }
            }
          }
        }
        """
    }

    func setEnabled(_ on: Bool) {
        guard on != enabled else { return }
        enabled = on
        defaults.set(on, forKey: Key.enabled)
        on ? start() : stop()
    }

    /// Returns false if the port is out of range.
    @discardableResult
    func setPort(_ value: Int) -> Bool {
        guard (1024...65535).contains(value) else { return false }
        guard UInt16(value) != port else { return true }
        port = UInt16(value)
        defaults.set(value, forKey: Key.port)
        if enabled { restart() }
        return true
    }

    /// Makes a new token; connected agents need the new one to keep working.
    func regenerateToken() {
        token = Self.makeToken()
        defaults.set(token, forKey: Key.token)
        if enabled { restart() }
    }

    // MARK: Server lifecycle

    private func restart() {
        stop()
        start()
    }

    private func start() {
        stop()
        status = .starting
        generation += 1
        let gen = generation
        let router = MCPRouter(port: Int(port), tools: tools)
        let server = MCPHTTPServer(port: port, token: token, router: router) { [weak self] state in
            guard let self, gen == self.generation else { return }
            self.update(state)
        }
        self.router = router
        Task { [weak self] in
            do {
                try await router.start()
            } catch {
                guard let self, gen == self.generation else { return }
                self.status = .failed("MCP server didn't start: \(error.localizedDescription)")
            }
        }
        do {
            try server.start()
            self.server = server
        } catch {
            status = .failed(error.localizedDescription)
        }
    }

    private func stop() {
        server?.stop()
        server = nil
        if let router { Task { await router.shutdown() } }
        router = nil
        generation += 1
        status = .off
    }

    private func update(_ state: NWListener.State) {
        guard server != nil else { return }
        switch state {
        case .ready:
            status = .running
        case .failed(let error):
            if case .posix(.EADDRINUSE) = error {
                status = .failed("Port \(port) is already in use. Pick another port.")
            } else {
                status = .failed(error.localizedDescription)
            }
            server?.stop()
            server = nil
        case .waiting(let error):
            status = .failed(error.localizedDescription)
        default:
            break
        }
    }

    private static func makeToken() -> String {
        var bytes = [UInt8](repeating: 0, count: 32)
        if SecRandomCopyBytes(kSecRandomDefault, bytes.count, &bytes) != errSecSuccess {
            return (UUID().uuidString + UUID().uuidString).replacingOccurrences(of: "-", with: "").lowercased()
        }
        return bytes.map { String(format: "%02x", $0) }.joined()
    }
}
