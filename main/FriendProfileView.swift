// FriendProfileView.swift
// Detailed view of one friend: current activity, history, weekly chart, reactions, location, follow on widget.

import SwiftUI
import Charts
import MapKit

struct FriendProfileView: View {
    @EnvironmentObject var state: AppState
    let uid: String

    @State private var friend: AppUser?
    @State private var history: [ActivityHistoryEntry] = []
    @State private var weekSteps: [DailySteps] = []
    @State private var reactions: [Reaction] = []

    let reactionEmojis = ["👍", "🔥", "❤️", "😂", "👏", "😮", "🤝"]

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                if let f = friend {
                    headerCard(f)
                    reactionsBar(f)

                    if let loc = f.lastLocation, f.shareLocation {
                        locationCard(loc)
                    }

                    weekChartCard(f)
                    historyCard(f)

                    Button(role: .destructive) {
                        Task { try? await state.unfriend(uid: f.id) }
                    } label: {
                        Label(tr("friends.unfriend"), systemImage: "person.fill.xmark")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                    .padding(.top, 12)
                } else {
                    ProgressView().padding()
                }
            }
            .padding(.horizontal)
            .padding(.bottom, 30)
        }
        .navigationTitle(friend?.displayName ?? "")
        .task { await load() }
        .refreshable { await load() }
    }

    @ViewBuilder
    private func headerCard(_ f: AppUser) -> some View {
        HStack {
            Text(f.avatarEmoji).font(.system(size: 50))
            VStack(alignment: .leading, spacing: 4) {
                Text(f.displayName).font(.title2.bold())
                Text("@\(f.username)").font(.caption).foregroundStyle(.secondary)
                HStack(spacing: 6) {
                    Text(activityEmoji(for: f)).font(.title3)
                    Text(activityName(for: f)).font(.subheadline)
                    if let mood = Moods.by(id: f.moodId) { Text(mood.emoji) }
                }
                Text(String(format: tr("friends.lastSeen"), DateFmt.relative(f.lastActivityChangeAt)))
                    .font(.caption2).foregroundStyle(.secondary)
            }
            Spacer()
            VStack {
                if f.shareSteps {
                    Text("\(f.stepsToday)").font(.title3.bold())
                    Text("👟").font(.caption2)
                }
                if f.streakDays > 0 {
                    Text("\(f.streakDays)🔥").font(.caption.bold())
                        .padding(.horizontal, 6).padding(.vertical, 2)
                        .background(.orange.opacity(0.2)).clipShape(Capsule())
                }
            }
        }
        .card()

        Button {
            Task {
                let target = (state.me?.widgetSelectedFriend == f.id) ? nil : f.id
                await state.selectFriendForWidget(uid: target)
            }
        } label: {
            HStack {
                Image(systemName: state.me?.widgetSelectedFriend == f.id
                      ? "rectangle.stack.fill.badge.checkmark"
                      : "rectangle.stack.badge.plus")
                Text(state.me?.widgetSelectedFriend == f.id
                     ? tr("friends.followingOnWidget")
                     : tr("friends.followOnWidget"))
            }
            .frame(maxWidth: .infinity).padding(.vertical, 12)
            .background(state.me?.widgetSelectedFriend == f.id
                        ? Color.green.opacity(0.2)
                        : AppPalette.primary.opacity(0.2))
            .clipShape(RoundedRectangle(cornerRadius: 14))
        }
    }

    @ViewBuilder
    private func reactionsBar(_ f: AppUser) -> some View {
        HStack(spacing: 6) {
            ForEach(reactionEmojis, id: \.self) { emoji in
                Button {
                    Task {
                        await state.sendReaction(toUid: f.id, emoji: emoji)
                        await load()
                    }
                } label: {
                    Text(emoji).font(.title2)
                        .padding(8)
                        .background(.thinMaterial, in: Circle())
                }
                .buttonStyle(.plain)
            }
        }
        .frame(maxWidth: .infinity)

        if !reactions.isEmpty {
            VStack(alignment: .leading, spacing: 4) {
                Text(tr("friends.reactions")).font(.headline)
                ForEach(reactions.prefix(5)) { r in
                    HStack {
                        Text(r.emoji)
                        Text(r.fromDisplayName).font(.subheadline)
                        Spacer()
                        Text(DateFmt.relative(r.createdAt))
                            .font(.caption2).foregroundStyle(.secondary)
                    }
                }
            }
            .card()
        }
    }

    @ViewBuilder
    private func locationCard(_ loc: GeoPoint) -> some View {
        VStack(alignment: .leading) {
            Text("📍 \(String(format: "%.4f, %.4f", loc.lat, loc.lon))")
                .font(.caption.monospaced())
            Map(initialPosition: .region(MKCoordinateRegion(
                center: loc.coordinate,
                span: MKCoordinateSpan(latitudeDelta: 0.01, longitudeDelta: 0.01)
            ))) {
                Marker(friend?.displayName ?? "", coordinate: loc.coordinate)
            }
            .frame(height: 180)
            .clipShape(RoundedRectangle(cornerRadius: 14))
        }
        .card()
    }

    @ViewBuilder
    private func weekChartCard(_ f: AppUser) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(tr("friends.weekChart")).font(.headline)
            Chart(weekSteps) { entry in
                BarMark(
                    x: .value("day", DateFmt.dayOfWeekShort(entry.date)),
                    y: .value("steps", entry.steps)
                )
                .foregroundStyle(LinearGradient(colors: [AppPalette.primary, AppPalette.secondary],
                                                startPoint: .top, endPoint: .bottom))
                .cornerRadius(6)
            }
            .frame(height: 160)
        }
        .card()
    }

    @ViewBuilder
    private func historyCard(_ f: AppUser) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(tr("friends.history")).font(.headline)
            if history.isEmpty {
                Text("—").foregroundStyle(.secondary)
            } else {
                ForEach(history) { h in
                    HStack {
                        Text(h.activityId.hasPrefix("custom_") ? "✨" : Activities.emoji(for: h.activityId))
                        Text(Activities.name(for: h.activityId, customName: h.customName))
                            .font(.subheadline)
                        Spacer()
                        Text(DateFmt.short(h.startedAt)).font(.caption2).foregroundStyle(.secondary)
                    }
                }
            }
        }
        .card()
    }

    private func activityEmoji(for f: AppUser) -> String {
        if f.currentActivityId.hasPrefix("custom_"),
           let c = f.customActivities.first(where: { $0.id == f.currentActivityId }) {
            return c.emoji
        }
        return Activities.emoji(for: f.currentActivityId)
    }

    private func activityName(for f: AppUser) -> String {
        if f.currentActivityId.hasPrefix("custom_"),
           let c = f.customActivities.first(where: { $0.id == f.currentActivityId }) {
            return c.name
        }
        return Activities.name(for: f.currentActivityId, customName: f.customActivityName)
    }

    private func load() async {
        if let u = try? await state.backend.getUser(uid: uid) { friend = u }
        history = (try? await state.backend.todayHistory(forUser: uid)) ?? []
        weekSteps = (try? await state.backend.weekSteps(forUser: uid)) ?? []
        reactions = (try? await state.backend.recentReactions(forFriend: uid, limit: 10)) ?? []
    }
}
