import ActivityKit
import Foundation
import OSLog
import WakeDashCore
import WidgetKit

/// Hands the next rings to the widgets, and shows the time between two rings as a Live Activity.
public final class GlanceService: GlancePublishing {
    private let shared: UserDefaults?
    private let logger = Logger.wakedash("Glances")

    public init() {
        shared = WidgetBoardStore.defaults
        // Without the App Group the widgets stay empty. The alarms don't depend on it.
        if shared == nil { logger.error("The App Group isn't available") }
    }

    public func publish(_ board: WidgetBoard) {
        guard let shared, board != WidgetBoardStore.load(from: shared) else { return }
        do {
            try WidgetBoardStore.save(board, to: shared)
            WidgetCenter.shared.reloadAllTimelines()
        } catch {
            logger.error("Could not update the widgets: \(error.localizedDescription)")
        }
    }

    public func show(_ drift: Drift, place: String) async {
        // After the ring the system's alert takes over, and what is left here would be wrong.
        let content = ActivityContent(state: drift, staleDate: drift.ringsAt)
        for activity in Activity<DriftAttributes>.activities {
            guard activity.activityState == .active || activity.activityState == .stale else { continue }
            return await activity.update(content)
        }
        guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }
        do {
            // Allowed in the background too, because the Stop button's intent is a `LiveActivityIntent`.
            _ = try Activity.request(attributes: DriftAttributes(place: place), content: content)
        } catch {
            logger.error("Could not start the Live Activity: \(error.localizedDescription)")
        }
    }

    public func endDrift() async {
        for activity in Activity<DriftAttributes>.activities {
            await activity.end(nil, dismissalPolicy: .immediate)
        }
    }
}
