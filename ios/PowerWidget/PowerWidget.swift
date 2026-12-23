import AppIntents
import SwiftUI
import WidgetKit

// MARK: - Toggle Intent

struct TogglePowerIntent: AppIntent {
    static var title: LocalizedStringResource = "Toggle Decenza Power"
    static var description = IntentDescription("Toggles the espresso machine on or off")

    func perform() async throws -> some IntentResult {
        let wake = PocketStore.nextTapWakes
        let outcome = await PocketAPI.power(wake: wake)
        PocketStore.widgetState = PocketAPI.widgetState(outcome, awake: wake)
        if case .ok = outcome {
            if wake {
                PocketStore.wokeAt = Date()
                var average: Int?
                if case .ok(let status) = await PocketAPI.status() {
                    average = status["averageWarmupSec"] as? Int
                }
                ReadyEstimate.schedule(averageWarmupSec: average)
            } else {
                PocketStore.wokeAt = nil
                ReadyEstimate.cancel()
            }
        }
        return .result()
    }
}

// MARK: - Timeline Provider

struct PowerTimelineProvider: TimelineProvider {
    private static let refreshInterval: TimeInterval = 15 * 60  // a request; iOS rations reloads

    func placeholder(in context: Context) -> PowerEntry {
        PowerEntry(date: Date(), state: "asleep", readyAt: nil, status: nil)
    }

    func getSnapshot(in context: Context, completion: @escaping (PowerEntry) -> Void) {
        completion(PowerEntry(date: Date(), state: PocketStore.widgetState, readyAt: PocketStore.readyAt,
                              status: PowerEntry.storedStatus(for: PocketStore.widgetState),
                              heating: PocketStore.widgetStatusHeating))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<PowerEntry>) -> Void) {
        Task {
            let outcome = await PocketAPI.status()
            let state: String
            var refreshAt = Date().addingTimeInterval(Self.refreshInterval)
            if case .ok(let status) = outcome, !(status["awake"] as? Bool ?? false),
               let graceEnd = PocketStore.wokeAt?.addingTimeInterval(PocketStore.wakeGrace), graceEnd > Date() {
                // Just woken from here and not reported yet: keep the estimate and look again.
                state = "awake"
                PocketStore.widgetState = state
                refreshAt = graceEnd
            } else if case .ok(let status) = outcome {
                let awake = status["awake"] as? Bool ?? false
                PocketStore.wokeAt = nil
                if !awake { ReadyEstimate.cancel() }
                state = PocketAPI.widgetState(outcome, awake: awake)
                PocketStore.publishWidgetState(state, status: PocketAPI.statusText(status),
                                               heating: PocketAPI.isHeating(status))
            } else {
                state = PocketAPI.widgetState(outcome, awake: false)
                PocketStore.widgetState = state
            }

            let now = Date()
            let status = PowerEntry.storedStatus(for: state)
            let heating = PocketStore.widgetStatusHeating
            var entries = [PowerEntry(date: now, state: state, readyAt: PocketStore.readyAt, status: status,
                                      heating: heating)]
            if let readyAt = PocketStore.readyAt, readyAt > now, state == "awake" {
                entries.append(PowerEntry(date: readyAt, state: state, readyAt: readyAt, status: status,
                                          heating: heating))
            }
            completion(Timeline(entries: entries,
                                policy: .after(refreshAt)))
        }
    }
}

// MARK: - Timeline Entry

struct PowerEntry: TimelineEntry {
    let date: Date
    let state: String
    let readyAt: Date?
    let status: String?  // from the status read behind state; nil without one
    var heating = false

    static func storedStatus(for state: String) -> String? {
        guard state == "awake" || state == "asleep" else { return nil }
        return PocketStore.widgetStatus
    }

    var caption: String? {
        switch state {
        case "awake":
            if let readyAt, heating || status == nil {
                let estimate = date >= readyAt ? String(localized: "Should be ready")
                    : String(localized: "Ready ~\(readyAt.formatted(date: .omitted, time: .shortened))")
                return status.map { "\($0) · \(estimate)" } ?? estimate
            }
            return status
        case "asleep": return status ?? String(localized: "Asleep")
        case "unreachable": return String(localized: "Offline")
        case "signin": return String(localized: "Open Pocket to sign in")
        case "relink": return String(localized: "Scan new code")
        case "update": return String(localized: "Update Decenza")
        default: return String(localized: "Open Pocket to pair")
        }
    }

    // States only Pocket can resolve open Pocket instead of toggling power.
    var togglesPower: Bool { ["awake", "asleep", "unreachable"].contains(state) }
}

// MARK: - Widget View

struct PowerWidgetView: View {
    var entry: PowerEntry

    var body: some View {
        ZStack(alignment: .bottom) {
            if entry.togglesPower {
                Button(intent: TogglePowerIntent()) { icon }
                    .buttonStyle(.plain)
            } else {
                icon
            }
            if let caption = entry.caption {
                Text(caption)
                    .font(.caption2.bold())
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .foregroundStyle(.white)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(Color(red: 0.10, green: 0.10, blue: 0.18).opacity(0.8), in: Capsule())
            }
        }
    }

    private var icon: some View {
        Image(entry.state == "awake" ? "WidgetOn" : "WidgetOff")
            .resizable()
            .aspectRatio(contentMode: .fit)
    }
}

// MARK: - Widget Configuration

struct PowerWidget: Widget {
    let kind = "PowerWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: PowerTimelineProvider()) { entry in
            PowerWidgetView(entry: entry)
                .containerBackground(.clear, for: .widget)
        }
        .configurationDisplayName("Decenza Power")
        .description("Toggle your espresso machine on or off")
        .supportedFamilies([.systemSmall])
    }
}
