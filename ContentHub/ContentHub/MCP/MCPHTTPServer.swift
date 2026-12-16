import Foundation
import Network
import MCP

/// The socket side of MCP's Streamable HTTP transport. The SDK's transports don't open sockets,
/// so this listens on 127.0.0.1 only, checks the bearer token, and hands each request to the router.
/// Each connection carries one request; responses (including SSE streams) end by closing it.
final class MCPHTTPServer: @unchecked Sendable {
    private let port: UInt16
    private let token: String
    private let router: MCPRouter
    private let onState: @MainActor (NWListener.State) -> Void
    private let queue = DispatchQueue(label: "com.devkasun.contenthub.mcp")
    private var listener: NWListener?

    private static let maxRequestBytes = 4 * 1024 * 1024
    static let path = "/mcp"

    init(port: UInt16, token: String, router: MCPRouter, onState: @escaping @MainActor (NWListener.State) -> Void) {
        self.port = port
        self.token = token
        self.router = router
        self.onState = onState
    }

    func start() throws {
        guard let nwPort = NWEndpoint.Port(rawValue: port) else { throw NWError.posix(.EINVAL) }
        let params = NWParameters.tcp
        params.allowLocalEndpointReuse = true
        params.requiredLocalEndpoint = .hostPort(host: .ipv4(.loopback), port: nwPort)
        let listener = try NWListener(using: params)
        let onState = self.onState
        listener.stateUpdateHandler = { state in
            Task { @MainActor in onState(state) }
        }
        listener.newConnectionHandler = { [weak self] conn in
            self?.accept(conn)
        }
        self.listener = listener
        listener.start(queue: queue)
    }

    func stop() {
        listener?.cancel()
        listener = nil
    }

    // MARK: Connections

    private func accept(_ conn: NWConnection) {
        conn.start(queue: queue)
        receive(conn, buffer: Data())
    }

    private func receive(_ conn: NWConnection, buffer: Data) {
        conn.receive(minimumIncompleteLength: 1, maximumLength: 64 * 1024) { [weak self] data, _, isComplete, error in
            guard let self else { conn.cancel(); return }
            var buffer = buffer
            if let data { buffer.append(data) }

            if buffer.count > Self.maxRequestBytes {
                self.send(conn, HTTPResponse(statusCode: 413))
                return
            }
            if let request = RawHTTPRequest.parse(buffer) {
                self.route(conn, request)
                return
            }
            if isComplete || error != nil {
                conn.cancel()
                return
            }
            self.receive(conn, buffer: buffer)
        }
    }

    private func route(_ conn: NWConnection, _ raw: RawHTTPRequest) {
        guard raw.path == Self.path else {
            send(conn, .error(statusCode: 404, .invalidRequest("Not found. The MCP endpoint is \(Self.path)")))
            return
        }
        guard Self.constantTimeEquals(raw.headers["authorization"] ?? "", "Bearer \(token)") else {
            send(conn, .error(statusCode: 401, .invalidRequest("Missing or wrong token"), headers: ["WWW-Authenticate": "Bearer"]))
            return
        }
        let request = HTTPRequest(method: raw.method, headers: raw.headers, body: raw.body.isEmpty ? nil : raw.body, path: raw.path)
        let router = self.router
        Task {
            let response = await router.handle(request)
            self.send(conn, response)
        }
    }

    private func send(_ conn: NWConnection, _ response: HTTPResponse) {
        var headers = response.headers
        headers["Connection"] = "close"
        var bodyData: Data?
        var events: AsyncThrowingStream<Data, any Error>?
        switch response.body {
        case .empty: headers["Content-Length"] = "0"
        case .data(let d): bodyData = d; headers["Content-Length"] = "\(d.count)"
        case .stream(let s): events = s
        }

        var head = "HTTP/1.1 \(response.statusCode) \(Self.reason(response.statusCode))\r\n"
        for (k, v) in headers { head += "\(k): \(v)\r\n" }
        head += "\r\n"
        var first = Data(head.utf8)
        if let bodyData { first.append(bodyData) }

        guard let events else {
            conn.send(content: first, completion: .contentProcessed { _ in conn.cancel() })
            return
        }
        // SSE: no Content-Length; the body ends when the connection closes.
        conn.send(content: first, completion: .idempotent)
        let pump = Task {
            do {
                for try await chunk in events {
                    try await Self.write(conn, chunk)
                }
            } catch {}
            conn.cancel()
        }
        // If the client goes away, stop reading the stream.
        conn.stateUpdateHandler = { state in
            switch state {
            case .failed, .cancelled: pump.cancel()
            default: break
            }
        }
    }

    private static func write(_ conn: NWConnection, _ data: Data) async throws {
        try await withCheckedThrowingContinuation { (c: CheckedContinuation<Void, Error>) in
            conn.send(content: data, completion: .contentProcessed { error in
                if let error { c.resume(throwing: error) } else { c.resume() }
            })
        }
    }

    // MARK: Helpers

    private static func constantTimeEquals(_ a: String, _ b: String) -> Bool {
        let x = Array(a.utf8), y = Array(b.utf8)
        guard x.count == y.count else { return false }
        var diff: UInt8 = 0
        for i in x.indices { diff |= x[i] ^ y[i] }
        return diff == 0
    }

    private static func reason(_ status: Int) -> String {
        switch status {
        case 200: return "OK"
        case 202: return "Accepted"
        case 400: return "Bad Request"
        case 401: return "Unauthorized"
        case 403: return "Forbidden"
        case 404: return "Not Found"
        case 405: return "Method Not Allowed"
        case 406: return "Not Acceptable"
        case 413: return "Payload Too Large"
        case 415: return "Unsupported Media Type"
        case 503: return "Service Unavailable"
        default: return "Error"
        }
    }
}

/// Minimal HTTP/1.1 request parser: request line, headers, and a Content-Length body.
struct RawHTTPRequest {
    var method: String
    var path: String
    var headers: [String: String]
    var body: Data

    /// Returns nil until the whole request (headers and body) is in `data`.
    static func parse(_ data: Data) -> RawHTTPRequest? {
        let separator = Data("\r\n\r\n".utf8)
        guard let range = data.range(of: separator),
              let head = String(data: data[data.startIndex..<range.lowerBound], encoding: .utf8) else { return nil }
        var lines = head.components(separatedBy: "\r\n")
        let requestLine = lines.removeFirst().split(separator: " ")
        guard requestLine.count >= 2 else { return nil }

        var headers: [String: String] = [:]
        for line in lines {
            guard let colon = line.firstIndex(of: ":") else { continue }
            let key = line[..<colon].trimmingCharacters(in: .whitespaces).lowercased()
            let value = line[line.index(after: colon)...].trimmingCharacters(in: .whitespaces)
            headers[key] = value
        }
        let length = Int(headers["content-length"] ?? "0") ?? 0
        let bodyStart = range.upperBound
        guard data.count - (bodyStart - data.startIndex) >= length else { return nil }
        let body = data[bodyStart..<(bodyStart + length)]

        var path = String(requestLine[1])
        if let q = path.firstIndex(of: "?") { path = String(path[..<q]) }
        return RawHTTPRequest(method: String(requestLine[0]).uppercased(), path: path, headers: headers, body: Data(body))
    }
}
