// WidgetMain.swift
// Main home-screen widget. Reads its data from App Group UserDefaults
// (populated by the host app) and renders via the shared content views in
// WidgetContent.swift.

import WidgetKit
import SwiftUI

struct ActivityWidgetEntry: TimelineEntry {
    let date: Date
    let me: MeSnapshot?
    let friend: FriendSnapshot?
    let settings: WidgetSettings
}

struct ActivityWidgetProvider: TimelineProvider {
    func placeholder(in context: Context) -> ActivityWidgetEntry {
        ActivityWidgetEntry(date: Date(), me: nil, friend: nil, settings: .default)
    }

    func getSnapshot(in context: Context, completion: @escaping (ActivityWidgetEntry) -> Void) {
        completion(ActivityWidgetEntry(
            date: Date(),
            me: SharedStorage.me,
            friend: SharedStorage.friend,
            settings: SharedStorage.widgetSettings
        ))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<ActivityWidgetEntry>) -> Void) {
        let entry = ActivityWidgetEntry(
            date: Date(),
            me: SharedStorage.me,
            friend: SharedStorage.friend,
            settings: SharedStorage.widgetSettings
        )
        // Refresh ~every 15 min, but the app pushes WidgetCenter.reload on activity changes.
        let next = Calendar.current.date(byAdding: .minute, value: 15, to: Date()) ?? Date().addingTimeInterval(900)
        completion(Timeline(entries: [entry], policy: .after(next)))
    }
}

struct ActivityWidget: Widget {
    let kind = "ActivityFriendsWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: ActivityWidgetProvider()) { entry in
            ActivityWidgetEntryView(entry: entry)
                .containerBackground(for: .widget) {
                    WidgetBackground(settings: entry.settings)
                }
        }
        .configurationDisplayName("Activity Friends")
        .description("Your & your friend's current activity")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

struct ActivityWidgetEntryView: View {
    @Environment(\.widgetFamily) var family
    let entry: ActivityWidgetEntry

    var body: some View {
        switch family {
        case .systemSmall:
            WidgetSmallContent(settings: entry.settings, me: entry.me, friend: entry.friend)
        default:
            WidgetMediumContent(settings: entry.settings, me: entry.me, friend: entry.friend)
        }
    }
}
