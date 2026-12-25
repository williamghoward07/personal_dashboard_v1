import Foundation
import Network

/// Answers exactly one sign-in redirect on this device's own loopback addresses, sends the browser on to the app's scheme, and closes.
/// Needed because the project's redirect list has `http://localhost:3000/auth/callback` but no custom scheme.
public actor LoopbackServer {
    private let port: UInt16, path: String, scheme: String
    private var listeners: [NWListener] = []
    private var answered = false
    private var stopped = false

    public init(port: UInt16, scheme: String, path: String = "/auth/callback") {
        self.port = port; self.scheme = scheme; self.path = path
    }

    /// Listens on 127.0.0.1 and ::1 only. Throws `.portInUse` when neither can be opened.
    public func start() async throws {
        stopped = false
        try await open()
    }

    /// iOS closes sockets while an app is suspended (switching to an authenticator app, say). Call when the app is active again.
    public func reopen() async {
        guard !stopped, !answered else { return }
        close()
        try? await Task.sleep(for: .milliseconds(100))
        try? await open()
    }

    public func stop() { stopped = true; close() }

    private func close() { listeners.forEach { $0.cancel() }; listeners = [] }

    private func open() async throws {
        var opened = 0
        for host in [NWEndpoint.Host.ipv4(.loopback), .ipv6(.loopback)] {
            let parameters = NWParameters.tcp
            parameters.requiredLocalEndpoint = .hostPort(host: host, port: NWEndpoint.Port(rawValue: port)!)
            parameters.allowLocalEndpointReuse = true   // a cancelled attempt leaves the port in TIME_WAIT
            guard let listener = try? NWListener(using: parameters) else { continue }
            listener.newConnectionHandler = { [weak self] connection in Task { await self?.serve(connection) } }
            if await Self.isReady(listener) { listeners.append(listener); opened += 1 } else { listener.cancel() }
        }
        if stopped { close(); return }
        if opened == 0 { throw StudyError.portInUse(port) }
    }

    private static func isReady(_ listener: NWListener) async -> Bool {
        let states = AsyncStream<Bool> { stream in
            listener.stateUpdateHandler = { state in
                switch state {
                case .ready: stream.yield(true); stream.finish()
                case .failed, .cancelled, .waiting: stream.yield(false); stream.finish()
                default: break
                }
            }
        }
        listener.start(queue: .global(qos: .userInitiated))
        return await states.first { _ in true } ?? false
    }

    private func serve(_ connection: NWConnection) async {
        connection.start(queue: .global(qos: .userInitiated))
        let giveUp = Task { try await Task.sleep(for: .seconds(5)); connection.cancel() }
        defer { giveUp.cancel() }
        var head = Data()
        while !head.contains(Data("\r\n\r\n".utf8)), head.count < 16_384, let more = await Self.receive(connection) { head.append(more) }
        let requestLine = String(decoding: head.prefix { $0 != 13 }, as: UTF8.self).split(separator: " ")
        guard !answered, !stopped, requestLine.count >= 2, requestLine[0] == "GET",
              let request = URLComponents(string: String(requestLine[1])), request.path == path,
              let items = request.queryItems, items.contains(where: { $0.name == "code" || $0.name == "error" }) else {
            return await Self.reply(connection, "404 Not Found", body: "Not found")   // a favicon, or anything else
        }
        answered = true
        var target = URLComponents()
        target.scheme = scheme; target.host = "auth"
        target.queryItems = items.filter { ["code", "error", "error_description"].contains($0.name) }
        let location = target.string ?? "\(scheme)://auth"
        await Self.reply(connection, "302 Found", headers: ["Location": location], body: "Signed in. You can go back to the app.")
        stop()
    }

    private static func receive(_ connection: NWConnection) async -> Data? {
        await withCheckedContinuation { done in
            connection.receive(minimumIncompleteLength: 1, maximumLength: 8192) { data, _, _, _ in done.resume(returning: data?.isEmpty == false ? data : nil) }
        }
    }

    private static func reply(_ connection: NWConnection, _ status: String, headers: [String: String] = [:], body: String) async {
        let extra = headers.map { "\($0.key): \($0.value)\r\n" }.joined()
        let text = "HTTP/1.1 \(status)\r\nContent-Type: text/plain; charset=utf-8\r\nContent-Length: \(body.utf8.count)\r\nCache-Control: no-store\r\nConnection: close\r\n\(extra)\r\n\(body)"
        await withCheckedContinuation { done in
            connection.send(content: Data(text.utf8), contentContext: .finalMessage, isComplete: true, completion: .contentProcessed { _ in done.resume() })
        }
    }
}
