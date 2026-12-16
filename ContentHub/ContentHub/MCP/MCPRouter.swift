import Foundation
import MCP

/// Routes HTTP requests to the official SDK's transports, following the SDK's own router example:
/// - 2026-07-28 clients are stateless and share one Server.
/// - Older clients start with `initialize` and get a session with its own Server and transport.
actor MCPRouter {
    private struct Session {
        let server: Server
        let transport: StatefulHTTPServerTransport
        var lastUsed = Date()
        var inFlight = 0
    }

    static let maxSessions = 20
    static let idleTimeout: TimeInterval = 600

    private let port: Int
    private let tools: MCPTools
    private let stateless: StatelessHTTPServerTransport
    private var statelessServer: Server?
    private var sessions: [String: Session] = [:]
    private var pendingSessions = 0
    private var reaper: Task<Void, Never>?

    init(port: Int, tools: MCPTools) {
        self.port = port
        self.tools = tools
        stateless = StatelessHTTPServerTransport(validators: [
            OriginValidator.localhost(port: port),
            AcceptHeaderValidator(mode: .requiresJSON),
            ContentTypeValidator(),
            ProtocolVersionValidator(),
        ])
    }

    func start() async throws {
        let server = await makeServer()
        try await server.start(transport: stateless)
        statelessServer = server
        reaper = Task { await reapIdleSessions() }
    }

    func shutdown() async {
        reaper?.cancel()
        for id in Array(sessions.keys) { await close(id) }
        await statelessServer?.stop()
        statelessServer = nil
    }

    func handle(_ request: HTTPRequest) async -> HTTPResponse {
        if request.statelessProtocolVersion != nil {
            return await stateless.handleRequest(request)
        }
        if let id = request.value(forHeader: HTTPHeaderName.sessionID) {
            guard let session = sessions[id] else {
                return .error(statusCode: 404, .invalidRequest("Session not found"))
            }
            sessions[id]?.lastUsed = Date()
            sessions[id]?.inFlight += 1
            let response = await session.transport.handleRequest(request)
            if request.method == "DELETE", response.statusCode == 200 {
                await close(id)
                return response
            }
            return tracked(response) { await self.finished(id) }
        }
        guard request.method == "POST", Self.isInitialize(request.body) else {
            return .error(statusCode: 400, .invalidRequest("Missing Mcp-Session-Id; send initialize first"))
        }
        guard sessions.count + pendingSessions < Self.maxSessions else {
            return .error(statusCode: 503, .internalError("Too many sessions"))
        }
        pendingSessions += 1
        defer { pendingSessions -= 1 }

        let transport = StatefulHTTPServerTransport(validators: [
            OriginValidator.localhost(port: port),
            AcceptHeaderValidator(mode: .requiresEventStream),
            ContentTypeValidator(),
            ProtocolVersionValidator(),
            SessionValidator(),
        ])
        let server = await makeServer()
        do {
            try await server.start(transport: transport)
        } catch {
            return .error(statusCode: 500, .internalError("\(error)"))
        }
        let response = await transport.handleRequest(request)
        if let id = response.headers[HTTPHeaderName.sessionID], case .stream = response.body {
            sessions[id] = Session(server: server, transport: transport, inFlight: 1)
            return tracked(response) { await self.finished(id) }
        }
        await server.stop()
        return response
    }

    // MARK: Server setup

    private func makeServer() async -> Server {
        let appVersion = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0"
        let server = Server(
            info: Implementation(name: "content-hub", version: appVersion, title: "Content Hub"),
            instructions: MCPTools.instructions)
        await tools.register(on: server)
        return server
    }

    // MARK: Sessions

    private static func isInitialize(_ body: Data?) -> Bool {
        guard let body, let message = try? JSONSerialization.jsonObject(with: body) as? [String: Any] else { return false }
        return message["method"] as? String == "initialize"
    }

    /// Calls `onEnd` once the response, including any SSE stream, has been sent.
    private nonisolated func tracked(_ response: HTTPResponse, onEnd: @escaping @Sendable () async -> Void) -> HTTPResponse {
        guard case .stream(let events) = response.body else {
            Task { await onEnd() }
            return response
        }
        let (forwarded, continuation) = AsyncThrowingStream<Data, Swift.Error>.makeStream()
        let forwarding = Task {
            do {
                for try await chunk in events { continuation.yield(chunk) }
                continuation.finish()
            } catch {
                continuation.finish(throwing: error)
            }
            await onEnd()
        }
        continuation.onTermination = { _ in forwarding.cancel() }
        var copy = response
        copy.body = .stream(forwarded)
        return copy
    }

    private func finished(_ id: String) {
        sessions[id]?.inFlight -= 1
        sessions[id]?.lastUsed = Date()
    }

    private func close(_ id: String) async {
        await sessions.removeValue(forKey: id)?.server.stop()
    }

    private func reapIdleSessions() async {
        while !Task.isCancelled {
            do { try await Task.sleep(for: .seconds(60)) } catch { break }
            for id in Array(sessions.keys) {
                guard let s = sessions[id], s.inFlight == 0,
                      Date().timeIntervalSince(s.lastUsed) > Self.idleTimeout else { continue }
                await close(id)
            }
        }
    }
}
