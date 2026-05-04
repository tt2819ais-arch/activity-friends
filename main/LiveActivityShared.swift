// LiveActivityShared.swift
// Types and manager shared between the app target (which starts/updates Live Activities)
// and the widget extension (which defines the Live Activity UI).
//
// Min iOS deployment target is 17.0, so the @available(iOS 16.2, *) on ActivityKit
// requirements is satisfied unconditionally.

import Foundation
import ActivityKit

@available(iOS 16.2, *)
struct ActivityFriendsAttributes: ActivityAttributes {
    public struct ContentState: Codable, Hashable {
        var activityId: String
        var emoji: String
        var displayName: String
        var customName: String?
        var stepsToday: Int
    }
    var ownerName: String
}

@available(iOS 16.2, *)
enum LiveActivityManager {
    typealias LA = ActivityKit.Activity<ActivityFriendsAttributes>

    static func startOrUpdate(me: AppUser, stepsToday: Int) {
        let state = ActivityFriendsAttributes.ContentState(
            activityId: me.currentActivityId,
            emoji: emoji(for: me),
            displayName: me.displayName,
            customName: me.customActivityName,
            stepsToday: stepsToday
        )
        let attrs = ActivityFriendsAttributes(ownerName: me.displayName)

        if let existing = LA.activities.first {
            Task { await existing.update(using: state) }
        } else {
            do {
                _ = try LA.request(attributes: attrs, contentState: state, pushType: nil)
            } catch {
                // Live Activities may be disabled by user — this is non-fatal.
            }
        }
    }

    static func stop() {
        for a in LA.activities {
            Task { await a.end(dismissalPolicy: .immediate) }
        }
    }

    private static func emoji(for me: AppUser) -> String {
        if me.currentActivityId.hasPrefix("custom_"),
           let c = me.customActivities.first(where: { $0.id == me.currentActivityId }) {
            return c.emoji
        }
        if me.currentActivityId == "toilet" { return "🚽💩" }
        return Activities.emoji(for: me.currentActivityId)
    }
}
