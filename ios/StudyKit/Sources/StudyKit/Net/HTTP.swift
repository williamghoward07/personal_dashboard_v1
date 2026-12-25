import Foundation

public protocol HTTPTransport: Sendable {
    func send(_ request: URLRequest) async throws -> (Data, HTTPURLResponse)
}

/// No cookie jar, no cache, and redirects are handed back rather than followed: the site answers a rejected session with a redirect to its login page.
public final class URLSessionTransport: NSObject, HTTPTransport, URLSessionTaskDelegate {
    private let session: URLSession
    public override init() {
        let c = URLSessionConfiguration.ephemeral
        c.httpCookieStorage = nil; c.httpShouldSetCookies = false; c.urlCache = nil
        c.requestCachePolicy = .reloadIgnoringLocalCacheData
        session = URLSession(configuration: c)
    }
    public func send(_ request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        do {
            let (data, response) = try await session.data(for: request, delegate: self)
            guard let http = response as? HTTPURLResponse else { throw StudyError.offline }
            return (data, http)
        } catch let error as URLError {
            if error.code == .cancelled { throw CancellationError() }
            throw StudyError.offline
        }
    }
    public func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse,
                           newRequest request: URLRequest) async -> URLRequest? { nil }
}

extension URLRequest {
    init(_ method: String, _ url: URL, json body: JSONValue? = nil, timeout: TimeInterval = 20) {
        self.init(url: url, timeoutInterval: timeout)
        httpMethod = method
        setValue("application/json", forHTTPHeaderField: "Accept")
        if let body {
            httpBody = try? JSONEncoder().encode(body)
            setValue("application/json", forHTTPHeaderField: "Content-Type")
        }
    }
}

enum Reply {
    static func json(_ data: Data) -> JSONValue { (try? JSONDecoder().decode(JSONValue.self, from: data)) ?? .null }
    /// The readable part of a Supabase or site error body.
    static func failure(_ data: Data, _ status: Int) -> StudyError {
        let j = json(data)
        let message = [j["message"], j["error_description"], j["msg"], j["error"]].lazy.compactMap(\.string).first
        return .server(status: status, message: message ?? "The server answered with an error (\(status)).")
    }
}
