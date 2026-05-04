// WidgetLiveActivity.swift
// Lock-screen / Dynamic Island UI for the Live Activity. Only built into the
// widget extension target — `ActivityFriendsAttributes` itself lives in
// `LiveActivityShared.swift` so the host app can start/update activities too.

import SwiftUI
import WidgetKit
import ActivityKit

@available(iOS 16.2, *)
struct ActivityLiveActivityWidget: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: ActivityFriendsAttributes.self) { context in
            HStack {
                Text(context.state.emoji).font(.system(size: 40))
                VStack(alignment: .leading) {
                    Text(context.state.displayName).font(.headline)
                    Text(activityName(context)).font(.subheadline)
                }
                Spacer()
                if context.state.activityId == "walking" {
                    VStack {
                        Text("\(context.state.stepsToday)").font(.title3.bold())
                        Text("👟").font(.caption2)
                    }
                }
            }
            .padding()
            .activityBackgroundTint(Color(hex: "#FFE6D5"))
            .activitySystemActionForegroundColor(.black)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Text(context.state.emoji).font(.system(size: 32))
                }
                DynamicIslandExpandedRegion(.trailing) {
                    if context.state.activityId == "walking" {
                        Text("\(context.state.stepsToday) 👟").font(.headline)
                    }
                }
                DynamicIslandExpandedRegion(.bottom) {
                    Text(activityName(context)).font(.headline)
                }
            } compactLeading: {
                Text(context.state.emoji)
            } compactTrailing: {
                if context.state.activityId == "walking" {
                    Text("\(context.state.stepsToday)")
                        .font(.caption2.bold())
                } else {
                    Text("•")
                }
            } minimal: {
                Text(context.state.emoji)
            }
        }
    }

    private func activityName(_ context: ActivityViewContext<ActivityFriendsAttributes>) -> String {
        if let custom = context.state.customName, !custom.isEmpty { return custom }
        return Activities.name(for: context.state.activityId, customName: nil)
    }
}
