import Foundation
import UserNotifications
import WidgetKit

// The app's way into the shared Swift code, called from nativebridge_ios.mm.
@objc(PocketBridge)
final class PocketBridge: NSObject {
    @objc static func credentialsJSON() -> String? {
        guard let stored = PocketStore.credentials,
              let data = try? JSONEncoder().encode(stored) else { return nil }
        return String(data: data, encoding: .utf8)
    }

    @objc static func saveCredentialsJSON(_ json: String) {
        PocketStore.credentials = try? JSONDecoder().decode(PocketCredentials.self, from: Data(json.utf8))
    }

    @objc static func publishWidgetState(_ state: String) {
        PocketStore.widgetState = state
        WidgetCenter.shared.reloadAllTimelines()
    }

    @objc static func scheduleReadyEstimate(_ averageWarmupSec: Int) {
        ReadyEstimate.schedule(averageWarmupSec: averageWarmupSec > 0 ? averageWarmupSec : nil)
        WidgetCenter.shared.reloadAllTimelines()
    }

    @objc static func cancelReadyEstimate() {
        ReadyEstimate.cancel()
        WidgetCenter.shared.reloadAllTimelines()
    }

    @objc static func recordWarmup(_ seconds: Int) {
        PocketStore.recordWarmup(seconds)
    }

    @objc static func requestNotificationPermission() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { _, _ in }
    }
}
