// WidgetContent.swift
// SwiftUI views that render the widget's actual content. Shared between the
// widget extension target (where they're hosted by the timeline provider in
// WidgetMain.swift) and the app target (where WidgetCustomizationView shows
// a live in-app preview using the same renderer).
//
// Keeping the renderer here, separate from the `Widget` declaration in
// WidgetMain.swift, lets the app's preview match exactly what the user
// will see on their home screen.

import SwiftUI

// MARK: - Small layout

struct WidgetSmallContent: View {
    let settings: WidgetSettings
    let me: MeSnapshot?
    let friend: FriendSnapshot?

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Text(meEmoji).font(.system(size: 28))
                VStack(alignment: .leading) {
                    Text(meName).font(.caption2).foregroundStyle(.secondary).lineLimit(1)
                    Text(meActivity).font(.headline).lineLimit(1)
                }
            }
            Divider().opacity(0.3)
            HStack(spacing: 6) {
                Text(friendEmoji).font(.system(size: 22))
                VStack(alignment: .leading, spacing: 0) {
                    Text(friendName).font(.caption2).foregroundStyle(.secondary).lineLimit(1)
                    Text(friendActivity).font(.subheadline).lineLimit(1)
                }
            }
        }
        .padding(8)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .foregroundStyle(textColor(for: settings))
    }

    private var meEmoji: String {
        guard let me else { return "🙂" }
        if me.activityId == "toilet" { return "🚽💩" }
        return Activities.emoji(for: me.activityId)
    }
    private var meActivity: String {
        guard let me else { return "—" }
        if me.activityId == "walking" { return "\(me.stepsToday) 👟" }
        return Activities.name(for: me.activityId, customName: me.customActivityName)
    }
    private var meName: String { me?.displayName ?? L10n.string("widget.you") }

    private var friendEmoji: String {
        guard let f = friend else { return "👤" }
        if f.activityId == "toilet" { return "🚽💩" }
        return Activities.emoji(for: f.activityId)
    }
    private var friendActivity: String {
        guard let f = friend else { return L10n.string("widget.choose.friend") }
        if f.activityId == "walking" { return "\(f.stepsToday) 👟" }
        return Activities.name(for: f.activityId, customName: f.customActivityName)
    }
    private var friendName: String { friend?.displayName ?? L10n.string("widget.friendBlock") }
}

// MARK: - Medium layout

struct WidgetMediumContent: View {
    let settings: WidgetSettings
    let me: MeSnapshot?
    let friend: FriendSnapshot?

    var body: some View {
        HStack(alignment: .center, spacing: 10) {
            block(title: L10n.string("widget.you"),
                  emoji: meEmoji,
                  activity: meActivity,
                  detail: meDetail)

            Divider().background(textColor(for: settings).opacity(0.3))

            block(title: friend?.displayName ?? L10n.string("widget.friendBlock"),
                  emoji: friendEmoji,
                  activity: friendActivity,
                  detail: friendDetail)
        }
        .padding(12)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .foregroundStyle(textColor(for: settings))
    }

    @ViewBuilder
    private func block(title: String, emoji: String, activity: String, detail: String?) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.caption2.bold()).opacity(0.7).lineLimit(1)
            HStack(spacing: 6) {
                Text(emoji).font(.system(size: 38))
                VStack(alignment: .leading, spacing: 1) {
                    Text(activity).font(.headline).lineLimit(1)
                    if let d = detail, !d.isEmpty {
                        Text(d).font(.caption2).opacity(0.7).lineLimit(1)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var meEmoji: String {
        guard let me else { return "🙂" }
        if me.activityId == "toilet" { return "🚽💩" }
        if me.activityId == "walking" { return "🚶👟" }
        return Activities.emoji(for: me.activityId)
    }
    private var meActivity: String {
        guard let me else { return "—" }
        return Activities.name(for: me.activityId, customName: me.customActivityName)
    }
    private var meDetail: String? {
        guard let me else { return nil }
        if me.activityId == "walking" { return String(format: L10n.string("widget.steps"), me.stepsToday) }
        if me.streakDays > 0 { return "🔥 \(me.streakDays)" }
        return nil
    }

    private var friendEmoji: String {
        guard let f = friend else { return "👤" }
        if f.activityId == "toilet" { return "🚽💩" }
        if f.activityId == "walking" { return "🚶🗺️" }
        return Activities.emoji(for: f.activityId)
    }
    private var friendActivity: String {
        guard let f = friend else { return L10n.string("widget.choose.friend") }
        return Activities.name(for: f.activityId, customName: f.customActivityName)
    }
    private var friendDetail: String? {
        guard let f = friend else { return nil }
        if f.activityId == "walking" {
            if let l = f.lastLocation {
                return String(format: "%d 👟 · 📍 %.2f,%.2f", f.stepsToday, l.lat, l.lon)
            }
            return "\(f.stepsToday) 👟"
        }
        return DateFmt.relative(f.updatedAt)
    }
}

// MARK: - Background

struct WidgetBackground: View {
    let settings: WidgetSettings

    var body: some View {
        ZStack {
            switch settings.background {
            case .gradient:
                LinearGradient(colors: [Color(hex: settings.tintHex).opacity(0.7),
                                        Color(hex: settings.bgHex)],
                               startPoint: .topLeading, endPoint: .bottomTrailing)
            case .flat:
                Color(hex: settings.bgHex)
            case .emojis:
                Color(hex: settings.bgHex)
                EmojiShower()
            case .paper:
                Color(hex: settings.bgHex)
                PaperTexture()
            }
            if settings.style == .bright {
                LinearGradient(colors: [.clear, .black.opacity(0.15)],
                               startPoint: .top, endPoint: .bottom)
            }
        }
    }
}

func textColor(for s: WidgetSettings) -> Color {
    switch s.style {
    case .minimal: return .primary
    case .calm:    return .black.opacity(0.85)
    case .bright:  return .white
    }
}

private struct EmojiShower: View {
    let emojis = ["🚶", "💪", "🔥", "✨", "💤", "🍔", "📚", "🎬"]
    var body: some View {
        GeometryReader { geo in
            ForEach(0..<14, id: \.self) { i in
                Text(emojis[i % emojis.count])
                    .opacity(0.18)
                    .font(.system(size: 14 + CGFloat(i % 4) * 4))
                    .position(x: CGFloat((i * 53) % max(1, Int(geo.size.width))),
                              y: CGFloat((i * 91) % max(1, Int(geo.size.height))))
            }
        }
    }
}

private struct PaperTexture: View {
    var body: some View {
        Canvas { ctx, size in
            for i in stride(from: 0, to: 80, by: 1) {
                let x = Double((i * 13) % max(1, Int(size.width)))
                let y = Double((i * 23) % max(1, Int(size.height)))
                let r = 0.5 + Double(i % 3) * 0.5
                ctx.fill(Path(ellipseIn: CGRect(x: x, y: y, width: r, height: r)),
                         with: .color(.black.opacity(0.05)))
            }
        }
    }
}
