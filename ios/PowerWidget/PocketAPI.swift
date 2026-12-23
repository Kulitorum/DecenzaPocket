import Foundation

// Decenza's Remote Web Access as the widget uses it, with the same rules as PocketClient in
// the app: GET /web/<token> admits (303 + __Host-decenza_remote), a request without a valid
// admission gets no answer, and a rotated token answers that GET with 404. A Decenza that
// does not admit /api/power/* remotely drops the request even right after a fresh admission:
// that Decenza needs an update.
enum PocketAPI {
    enum Outcome { case ok([String: Any]), signIn, relink, update, unreachable, unpaired }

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

    static func status() async -> Outcome { await request("GET", "/api/power/status") }
    static func power(wake: Bool) async -> Outcome {
        await request("POST", wake ? "/api/power/wake" : "/api/power/sleep")
    }

    // Decenza's MachineState phase (machinephase.h), so Ready here is Ready on the tablet.
    static func isHeating(_ status: [String: Any]) -> Bool { status["phase"] as? String == "Heating" }

    // Asleep, Heating 85°C, Ready, or what the machine is doing.
    static func statusText(_ status: [String: Any]) -> String {
        guard status["connected"] as? Bool ?? false else { return String(localized: "Disconnected") }
        guard status["awake"] as? Bool ?? false else { return String(localized: "Asleep") }
        switch status["phase"] as? String ?? "" {
        case "Ready": return String(localized: "Ready")
        case "Heating":
            let temperature = status["temperature"] as? Double ?? 0
            return temperature > 0 ? String(localized: "Heating \(Int(temperature.rounded()))°C")
                                   : String(localized: "Heating")
        case "EspressoPreheating", "Preinfusion", "Pouring", "Ending": return String(localized: "Brewing")
        case "Steaming", "SteamPurge": return String(localized: "Steaming")
        case "HotWater": return String(localized: "Hot water")
        case "Flushing": return String(localized: "Flushing")
        case "Refill": return String(localized: "Refilling")
        case "Descaling": return String(localized: "Descaling")
        case "Cleaning": return String(localized: "Cleaning")
        default: return String(localized: "Idle")
        }
    }

    static func widgetState(_ outcome: Outcome, awake: Bool) -> String {
        switch outcome {
        case .ok: return awake ? "awake" : "asleep"
        case .signIn: return "signin"
        case .relink: return "relink"
        case .update: return "update"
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
        if dropped(answer) {
            if !credentials.admission.isEmpty && credentials.admission == PocketStore.updateAdmission {
                return .update
            }
            switch await admit(credentials.safeUrl) {
            case .success(let admission):
                PocketStore.replace(\.admission, of: credentials, with: admission)
                credentials.admission = admission
            case .failure(let refused):
                return refused.outcome
            }
            answer = await send(method, origin + path, credentials)
            if dropped(answer) {
                PocketStore.updateAdmission = credentials.admission
                return .update
            }
        }
        PocketStore.updateAdmission = nil
        guard let (status, data) = answer else { return .unreachable }
        if status == 401 {
            PocketStore.replace(\.session, of: credentials, with: "")
            return .signIn
        }
        guard (200..<300).contains(status),
              let body = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] else { return .unreachable }
        return .ok(body)
    }

    // No answer, or the Funnel's gateway error for none. Decenza's own 5xx is an answer.
    private static func dropped(_ answer: (Int, Data)?) -> Bool {
        guard let (status, _) = answer else { return true }
        return status == 502 || status == 504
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
