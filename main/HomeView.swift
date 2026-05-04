// HomeView.swift
// Main screen: greeting, steps, motivation, current activity, mood, action buttons.

import SwiftUI

struct HomeView: View {
    @EnvironmentObject var state: AppState
    @EnvironmentObject var l10n: L10nStore
    @State private var showActivityPicker = false
    @State private var showCustomActivitySheet = false
    @State private var confettiTrigger = 0
    @State private var lastCelebratedSteps = 0
    @State private var lastCelebratedStreak = 0

    var body: some View {
        NavigationStack {
            ZStack {
                ScrollView {
                    VStack(spacing: 16) {
                        header

                        stepsCard
                        motivationCard
                        currentActivityCard
                        moodCard
                        quickActionsRow
                        activitiesGrid

                        if !state.recentReactions.isEmpty {
                            recentReactionsCard
                        }
                    }
                    .padding(.horizontal)
                    .padding(.bottom, 40)
                }
                .refreshable {
                    await state.refreshAll()
                    await state.refreshSteps()
                }

                // Particle layer sits on top, ignores hits.
                ConfettiView(trigger: $confettiTrigger)
                    .allowsHitTesting(false)
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    NavigationLink {
                        SettingsView()
                    } label: {
                        Image(systemName: "gearshape.fill")
                    }
                }
            }
            .sheet(isPresented: $showActivityPicker) {
                ActivityPickerView(isPresented: $showActivityPicker)
            }
            .sheet(isPresented: $showCustomActivitySheet) {
                CustomActivitySheet(isPresented: $showCustomActivitySheet)
            }
            .onChange(of: state.stepsToday) { _, newSteps in
                checkStepMilestone(steps: newSteps)
            }
            .onChange(of: state.me?.streakDays ?? 0) { _, newStreak in
                checkStreakMilestone(streak: newStreak)
            }
        }
    }

    private func checkStepMilestone(steps: Int) {
        // Celebrate first time crossing 5k / 10k / 15k / 20k in a session.
        let thresholds = [5000, 10000, 15000, 20000]
        for t in thresholds where steps >= t && lastCelebratedSteps < t {
            celebrate()
            lastCelebratedSteps = t
            return
        }
    }

    private func checkStreakMilestone(streak: Int) {
        // Celebrate at every multiple of 7 (week, two weeks, …).
        if streak > 0, streak % 7 == 0, streak != lastCelebratedStreak {
            celebrate()
            lastCelebratedStreak = streak
        }
    }

    private func celebrate() {
        confettiTrigger += 1
        Haptics.success()
    }

    // MARK: Header

    private var header: some View {
        HStack(alignment: .center) {
            Text(state.me?.avatarEmoji ?? "🙂")
                .font(.system(size: 44))
            VStack(alignment: .leading, spacing: 2) {
                Text(String(format: tr("home.greeting"), state.me?.displayName ?? ""))
                    .font(.title2.bold())
                Text("@\(state.me?.username ?? "")")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
        }
        .padding(.top)
    }

    // MARK: Steps

    private var stepsCard: some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text(tr("home.steps"))
                    .font(.subheadline).foregroundStyle(.secondary)
                if state.stepsAvailable {
                    Text("\(state.stepsToday)")
                        .font(.system(size: 38, weight: .heavy, design: .rounded))
                        .contentTransition(.numericText(value: Double(state.stepsToday)))
                        .animation(.spring(response: 0.5, dampingFraction: 0.7), value: state.stepsToday)
                } else {
                    Text("—")
                        .font(.system(size: 38, weight: .heavy, design: .rounded))
                    Text(tr("home.steps.unavailable"))
                        .font(.caption2).foregroundStyle(.orange)
                }
                if let me = state.me, me.streakDays > 0 {
                    Text(String(format: tr("home.streak"), me.streakDays))
                        .font(.caption.bold())
                        .padding(.horizontal, 8).padding(.vertical, 3)
                        .background(.orange.opacity(0.2))
                        .foregroundStyle(.orange)
                        .clipShape(Capsule())
                }
            }
            Spacer()
            ZStack {
                Circle().stroke(.gray.opacity(0.2), lineWidth: 10)
                Circle()
                    .trim(from: 0, to: CGFloat(min(Double(state.stepsToday) / 10000.0, 1.0)))
                    .stroke(LinearGradient(colors: [AppPalette.primary, AppPalette.secondary],
                                           startPoint: .topLeading, endPoint: .bottomTrailing),
                            style: StrokeStyle(lineWidth: 10, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                Text("👟").font(.system(size: 28))
            }
            .frame(width: 84, height: 84)
        }
        .card()
    }

    // MARK: Motivation

    private var motivationCard: some View {
        HStack {
            Text("✨")
            Text(state.motivation.isEmpty ? "🚀" : state.motivation)
                .font(.headline)
            Spacer()
        }
        .card()
    }

    // MARK: Current activity

    private var currentActivityCard: some View {
        Button {
            Haptics.tap(); showActivityPicker = true
        } label: {
            HStack {
                Text(currentActivityEmoji)
                    .font(.system(size: 40))
                    .frame(width: 56, height: 56)
                    .background(AppPalette.primary.opacity(0.18))
                    .clipShape(Circle())
                VStack(alignment: .leading, spacing: 2) {
                    Text(tr("home.activity.current")).font(.caption).foregroundStyle(.secondary)
                    Text(currentActivityName)
                        .font(.title3.bold())
                }
                Spacer()
                Image(systemName: "pencil.circle.fill").foregroundStyle(.secondary)
            }
            .card()
        }
        .buttonStyle(.plain)
    }

    private var currentActivityEmoji: String {
        guard let me = state.me else { return "❓" }
        if me.currentActivityId.hasPrefix("custom_"),
           let c = me.customActivities.first(where: { $0.id == me.currentActivityId }) {
            return c.emoji
        }
        return Activities.emoji(for: me.currentActivityId)
    }

    private var currentActivityName: String {
        guard let me = state.me else { return "—" }
        if me.currentActivityId.hasPrefix("custom_"),
           let c = me.customActivities.first(where: { $0.id == me.currentActivityId }) {
            return c.name
        }
        return Activities.name(for: me.currentActivityId, customName: me.customActivityName)
    }

    // MARK: Mood

    private var moodCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(tr("home.mood")).font(.caption).foregroundStyle(.secondary)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    MoodChip(mood: nil, isSelected: state.me?.moodId == nil) {
                        Task { await state.setMood(nil) }
                    }
                    ForEach(Moods.all) { m in
                        MoodChip(mood: m, isSelected: state.me?.moodId == m.id) {
                            Task { await state.setMood(m.id) }
                        }
                    }
                }
                .padding(.horizontal, 2)
            }
        }
        .card()
    }

    // MARK: Quick actions

    private var quickActionsRow: some View {
        HStack(spacing: 10) {
            NavigationLink {
                FriendsListView()
            } label: {
                quickButton(icon: "person.2.fill", titleKey: "home.btn.friends",
                            badge: state.friends.count > 0 ? state.friends.count : nil)
            }
            NavigationLink {
                FriendRequestsView()
            } label: {
                quickButton(icon: "envelope.badge.fill", titleKey: "home.btn.requests",
                            badge: state.incoming.count > 0 ? state.incoming.count : nil)
            }
            NavigationLink {
                FriendsMapView()
            } label: {
                quickButton(icon: "map.fill", titleKey: "home.btn.map", badge: nil)
            }
        }
    }

    private func quickButton(icon: String, titleKey: String, badge: Int?) -> some View {
        VStack(spacing: 6) {
            ZStack {
                Image(systemName: icon)
                    .font(.system(size: 22, weight: .bold))
                    .foregroundStyle(.white)
                if let b = badge {
                    Text("\(b)")
                        .font(.caption2.bold())
                        .padding(4)
                        .background(.red)
                        .foregroundStyle(.white)
                        .clipShape(Circle())
                        .offset(x: 18, y: -16)
                }
            }
            .frame(width: 46, height: 46)
            .background(LinearGradient(colors: [AppPalette.primary, AppPalette.secondary],
                                       startPoint: .top, endPoint: .bottom))
            .clipShape(Circle())
            Text(tr(titleKey)).font(.caption.bold())
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
        .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 16))
    }

    // MARK: Activities grid

    private var activitiesGrid: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(tr("home.pickActivity")).font(.headline)
                Spacer()
                Button {
                    showCustomActivitySheet = true
                } label: {
                    Label(tr("home.btn.addCustomActivity"), systemImage: "plus.circle.fill")
                        .labelStyle(.iconOnly)
                        .font(.title3)
                }
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    ForEach(Activities.all) { a in
                        ActivityChip(emoji: a.emoji, name: a.localizedName,
                                     isSelected: state.me?.currentActivityId == a.id) {
                            Task { await state.setActivity(a.id) }
                        }
                    }
                    ForEach(state.me?.customActivities ?? []) { c in
                        ActivityChip(emoji: c.emoji, name: c.name,
                                     isSelected: state.me?.currentActivityId == c.id) {
                            Task { await state.setActivity(c.id, customName: c.name) }
                        }
                    }
                }
                .padding(.horizontal, 2)
            }
        }
        .card()
    }

    // MARK: Reactions

    private var recentReactionsCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(tr("friends.reactions")).font(.headline)
            ForEach(state.recentReactions.prefix(5)) { r in
                HStack {
                    Text(r.emoji).font(.title3)
                    Text(String(format: tr("react.received"), r.fromDisplayName, r.emoji))
                        .font(.subheadline)
                    Spacer()
                    Text(DateFmt.relative(r.createdAt))
                        .font(.caption2).foregroundStyle(.secondary)
                }
            }
        }
        .card()
    }
}

// MARK: - Reusable chips

struct ActivityChip: View {
    let emoji: String
    let name: String
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: { Haptics.tap(); action() }) {
            VStack(spacing: 4) {
                Text(emoji).font(.system(size: 32))
                    .scaleEffect(isSelected ? 1.15 : 1.0)
                    .animation(.spring(response: 0.3, dampingFraction: 0.5), value: isSelected)
                Text(name).font(.caption.bold())
                    .lineLimit(1)
            }
            .frame(width: 84, height: 84)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(isSelected ? AppPalette.primary.opacity(0.25) : Color.gray.opacity(0.12))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .stroke(isSelected ? AppPalette.primary : .clear, lineWidth: 2)
            )
        }
        .buttonStyle(.plain)
    }
}

struct MoodChip: View {
    let mood: Mood?
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: { Haptics.tap(); action() }) {
            HStack(spacing: 6) {
                Text(mood?.emoji ?? "🙅").font(.title3)
                Text(mood?.localizedName ?? "—").font(.subheadline)
            }
            .padding(.horizontal, 12).padding(.vertical, 8)
            .background(isSelected ? AppPalette.secondary.opacity(0.25) : Color.gray.opacity(0.12),
                        in: Capsule())
            .overlay(Capsule().stroke(isSelected ? AppPalette.secondary : .clear, lineWidth: 2))
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Custom activity sheet

struct CustomActivitySheet: View {
    @EnvironmentObject var state: AppState
    @Binding var isPresented: Bool
    @State private var emoji = "✨"
    @State private var name = ""

    var body: some View {
        NavigationStack {
            Form {
                Section(tr("home.customActivity.emoji")) {
                    TextField("✨", text: $emoji)
                        .font(.system(size: 30))
                }
                Section(tr("home.customActivity.name")) {
                    TextField(tr("home.customActivity.name"), text: $name)
                }
            }
            .navigationTitle(tr("home.customActivity.title"))
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(tr("common.cancel")) { isPresented = false }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(tr("common.save")) {
                        Task {
                            await state.addCustomActivity(emoji: emoji.isEmpty ? "✨" : String(emoji.prefix(1)),
                                                          name: name.isEmpty ? "Custom" : name)
                            isPresented = false
                        }
                    }
                    .disabled(name.isEmpty)
                }
            }
        }
    }
}
