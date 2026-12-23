import Foundation
import UserNotifications

// The iOS ready alert: a local notification at the wake time plus this machine's average
// warm-up time, Decenza's when it sends one, else the median of the warm-ups Pocket has seen. It is an estimate, worded as one, and withdrawn when the machine sleeps.
enum ReadyEstimate {
    private static let identifier = "pocket.ready"

    static func schedule(averageWarmupSec: Int?) {
        cancel()
        let sent = averageWarmupSec.flatMap { $0 > 0 ? $0 : nil }  // Decenza sends 0 without a history
        guard let seconds = sent ?? PocketStore.localAverageWarmupSec, seconds > 0 else { return }
        PocketStore.readyAt = Date().addingTimeInterval(TimeInterval(seconds))
        let content = UNMutableNotificationContent()
        content.title = "Your machine should be ready"
        content.body = "Based on how long it usually takes to warm up."
        content.sound = .default
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: TimeInterval(seconds), repeats: false)
        UNUserNotificationCenter.current().add(
            UNNotificationRequest(identifier: identifier, content: content, trigger: trigger))
    }

    static func cancel() {
        PocketStore.readyAt = nil
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [identifier])
    }
}
