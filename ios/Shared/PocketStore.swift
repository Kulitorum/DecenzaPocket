import Foundation

// What the app and the widget share. Compiled into both targets.
// Credentials sit in the Keychain under the App Group; widget state in its UserDefaults.
struct PocketCredentials: Codable, Equatable {
    var safeUrl: String
    var admission: String
    var session: String

    var origin: String? {
        guard let range = safeUrl.range(of: "/web/") else { return nil }
        return String(safeUrl[..<range.lowerBound])
    }
}

enum PocketStore {
    // The POCKET_APP_GROUP build setting, which also fills the entitlements.
    static let appGroup: String = {
        guard let group = Bundle.main.object(forInfoDictionaryKey: "PocketAppGroup") as? String,
              !group.isEmpty, !group.hasPrefix("$(") else {
            fatalError("PocketAppGroup missing from Info.plist: POCKET_APP_GROUP is not set")
        }
        return group
    }()

    private static var defaults: UserDefaults? { UserDefaults(suiteName: appGroup) }
    private static let keychainQuery: [String: Any] = [
        kSecClass as String: kSecClassGenericPassword,
        kSecAttrService as String: "DecenzaPocket",
        kSecAttrAccount as String: "credentials",
        kSecAttrAccessGroup as String: appGroup,
    ]

    static var credentials: PocketCredentials? {
        get {
            var query = keychainQuery
            query[kSecReturnData as String] = true
            query[kSecMatchLimit as String] = kSecMatchLimitOne
            var item: CFTypeRef?
            guard SecItemCopyMatching(query as CFDictionary, &item) == errSecSuccess,
                  let data = item as? Data,
                  let stored = try? JSONDecoder().decode(PocketCredentials.self, from: data),
                  !stored.safeUrl.isEmpty else { return nil }
            return stored
        }
        set {
            SecItemDelete(keychainQuery as CFDictionary)
            guard let value = newValue, !value.safeUrl.isEmpty,
                  let data = try? JSONEncoder().encode(value) else { return }
            var add = keychainQuery
            add[kSecValueData as String] = data
            // The widget refreshes in the background, possibly while the phone is locked.
            add[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlock
            SecItemAdd(add as CFDictionary, nil)
        }
    }

    // Stores a request's result only while the link and the value it was sent with are still
    // the stored ones: Pocket may have unpaired, re-paired or signed in meanwhile.
    static func replace(_ field: WritableKeyPath<PocketCredentials, String>,
                        of sent: PocketCredentials, with value: String) {
        guard var current = credentials, current.safeUrl == sent.safeUrl,
              current[keyPath: field] == sent[keyPath: field] else { return }
        current[keyPath: field] = value
        credentials = current
    }

    // "awake", "asleep", "unreachable", "signin", "relink", "update"; empty when unpaired.
    // Setting a state drops the stored status: it no longer describes the machine.
    // publishWidgetState(_:status:) sets both from one status read.
    static var widgetState: String {
        get { defaults?.string(forKey: "widgetState") ?? "" }
        set {
            defaults?.set(newValue, forKey: "widgetState")
            defaults?.removeObject(forKey: "widgetStatus")
            defaults?.removeObject(forKey: "widgetStatusHeating")
            if newValue == "awake" || newValue == "asleep" {
                defaults?.set(newValue == "awake", forKey: "knownAwake")
            } else if newValue.isEmpty {
                defaults?.removeObject(forKey: "knownAwake")
            }
        }
    }

    // The last confirmed power state outlives a failed request, so the tap after "Offline"
    // repeats the command that failed instead of always waking.
    static var nextTapWakes: Bool { !(defaults?.bool(forKey: "knownAwake") ?? false) }

    // When the widget last woke the machine; nil once a status shows it awake. The DE1 can
    // still report Sleep for a while after a wake (WarmupWorker allows the same on Android).
    static let wakeGrace: TimeInterval = 60
    static var wokeAt: Date? {
        get { defaults?.object(forKey: "wokeAt") as? Date }
        set { defaults?.set(newValue, forKey: "wokeAt") }
    }

    // Sleep-to-Ready times Pocket has seen, the last ten: the estimate when Decenza sends none.
    static func recordWarmup(_ seconds: Int) {
        guard seconds > 0 else { return }
        let samples = (defaults?.array(forKey: "warmups") as? [Int] ?? []) + [seconds]
        defaults?.set(Array(samples.suffix(10)), forKey: "warmups")
    }

    static var localAverageWarmupSec: Int? {
        let samples = (defaults?.array(forKey: "warmups") as? [Int] ?? []).sorted()
        return samples.isEmpty ? nil : samples[samples.count / 2]
    }

    // The admission a Decenza without the power API dropped. Each admission is a 90-day
    // entry on Decenza, so the widget does not ask for another until the app has one.
    static var updateAdmission: String? {
        get { defaults?.string(forKey: "updateAdmission") }
        set { defaults?.set(newValue, forKey: "updateAdmission") }
    }

    static func publishWidgetState(_ state: String, status: String, heating: Bool) {
        widgetState = state
        defaults?.set(status, forKey: "widgetStatus")
        defaults?.set(heating, forKey: "widgetStatusHeating")
    }

    // The status text from the read behind the current state, and whether it was heating.
    static var widgetStatus: String? { defaults?.string(forKey: "widgetStatus") }
    static var widgetStatusHeating: Bool { defaults?.bool(forKey: "widgetStatusHeating") ?? false }

    // When a wake from Pocket should be warm, from the average warm-up time.
    static var readyAt: Date? {
        get { defaults?.object(forKey: "readyAt") as? Date }
        set { defaults?.set(newValue, forKey: "readyAt") }
    }
}
