import Foundation

// Decenza's Remote Web Access as the widget uses it, with the same rules as PocketClient in
// the app: GET /web/<token> admits (303 + __Host-decenza_remote), a request without a valid
// admission gets no answer, and a rotated token answers that GET with 404.
enum PocketAPI {
    enum Outcome { case ok([String: Any]), signIn, relink, unreachable, unpaired }

    private static let admissionCookie = "__Host-decenza_remote"
    private static let sessionCookie = "decenza_session"

    private final class NoRedirect: NSObject, URLSessionTaskDelegate {
        func urlSession(_ session: URLSession, task: URLSessionTask,
                        willPerformHTTPRedirection response: HTTPURLResponse,
                        newRequest request: URLRequest) async -> URLRequest? { nil }
    }

    private static let session: URLSession = {
        let config = URLSessionConfiguration.ephemeral
        config.httpShouldSetCookies = false
        config.httpCookieAcceptPolicy = .never
        config.timeoutIntervalForRequest = 10
        return URLSession(configuration: config, delegate: NoRedirect(), delegateQueue: nil)
    }()

    static func status() async -> Outcome { await request("GET", "/api/pocket/status") }
    static func power(wake: Bool) async -> Outcome {
        await request("POST", wake ? "/api/power/wake" : "/api/power/sleep")
    }

    static func widgetState(_ outcome: Outcome, awake: Bool) -> String {
        switch outcome {
        case .ok: return awake ? "awake" : "asleep"
        case .signIn: return "signin"
        case .relink: return "relink"
        case .unreachable: return "unreachable"
        case .unpaired: return ""
        }
    }

    private static func request(_ method: String, _ path: String) async -> Outcome {
        guard var credentials = PocketStore.credentials, let origin = credentials.origin else { return .unpaired }

        var answer: (Int, Data)? = nil
        if !credentials.admission.isEmpty {
            answer = await send(method, origin + path, credentials)
        }
        if answer == nil || answer!.0 >= 500 {
            switch await admit(credentials.safeUrl) {
            case .success(let admission):
                credentials.admission = admission
                PocketStore.credentials = credentials
            case .failure(let refused):
                return refused.outcome
            }
            answer = await send(method, origin + path, credentials)
        }
        guard let (status, data) = answer else { return .unreachable }
        if status == 401 {
            credentials.session = ""
            PocketStore.credentials = credentials
            return .signIn
        }
        guard (200..<300).contains(status) else { return .unreachable }
        return .ok((try? JSONSerialization.jsonObject(with: data)) as? [String: Any] ?? [:])
    }

    private struct Refused: Error { let outcome: Outcome }

    private static func admit(_ safeUrl: String) async -> Result<String, Refused> {
        guard let url = URL(string: safeUrl),
              let (_, response) = try? await session.data(from: url),
              let http = response as? HTTPURLResponse else { return .failure(Refused(outcome: .unreachable)) }
        if http.statusCode == 404 { return .failure(Refused(outcome: .relink)) }
        let headers = http.allHeaderFields as? [String: String] ?? [:]
        let admission = HTTPCookie.cookies(withResponseHeaderFields: headers, for: url)
            .first { $0.name == admissionCookie }?.value
        guard http.statusCode == 303, let value = admission, !value.isEmpty else {
            return .failure(Refused(outcome: .unreachable))
        }
        return .success(value)
    }

    private static func send(_ method: String, _ urlString: String,
                             _ credentials: PocketCredentials) async -> (Int, Data)? {
        guard let url = URL(string: urlString) else { return nil }
        var request = URLRequest(url: url)
        request.httpMethod = method
        var cookies = "\(admissionCookie)=\(credentials.admission)"
        if !credentials.session.isEmpty { cookies += "; \(sessionCookie)=\(credentials.session)" }
        request.setValue(cookies, forHTTPHeaderField: "Cookie")
        guard let (data, response) = try? await session.data(for: request),
              let http = response as? HTTPURLResponse else { return nil }
        return (http.statusCode, data)
    }
}
