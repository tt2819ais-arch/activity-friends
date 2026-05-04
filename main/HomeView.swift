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
                PremiumBackground()

                ScrollView {
                    VStack(spacing: 22) {
                        header

                        sectionWrap(icon: "sun.max.fill", title: tr("home.section.today")) {
                            VStack(spacing: 12) {
                                stepsHeroCard
                                motivationCard
                                currentActivityCard
                            }
                        }

                        sectionWrap(icon: "face.smiling.fill", title: tr("home.section.howAreYou")) {
                            moodCard
                        }

                        sectionWrap(icon: "bolt.fill", title: tr("home.section.go")) {
                            quickActionsRow
                        }

                        sectionWrap(icon: "bolt.heart.fill", title: tr("home.section.activities"),
                                    trailing: AnyView(addCustomButton)) {
                            activitiesGrid
                        }

                        if !state.recentReactions.isEmpty {
                            sectionWrap(icon: "heart.text.square.fill", title: tr("friends.reactions")) {
                                recentReactionsCard
                            }
                        }

                        Color.clear.frame(height: 12)
                    }
                    .padding(.horizontal, 18)
                    .padding(.bottom, 40)
                }
                .scrollContentBackground(.hidden)
                .refreshable {
                    await state.refreshAll()
                    await state.refreshSteps()
                }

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
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(AppPalette.inkSoft)
                            .padding(8)
                            .background(.ultraThinMaterial, in: Circle())
                    }
                }
            }
            .toolbarBackground(.hidden, for: .navigationBar)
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

    // MARK: Section wrapper

    @ViewBuilder
    private func sectionWrap<Content: View>(
        icon: String,
        title: String,
        trailing: AnyView? = nil,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                SectionHeading(icon: icon, title: title)
                if let t = trailing { t }
            }
            content()
        }
    }

    private var addCustomButton: some View {
        Button {
            Haptics.tap()
            showCustomActivitySheet = true
        } label: {
            HStack(spacing: 4) {
                Image(systemName: "plus")
                    .font(.system(size: 11, weight: .heavy))
                Text(tr("home.activities.add"))
                    .font(.system(.caption2, design: .rounded).weight(.heavy))
                    .textCase(.uppercase)
                    .tracking(0.6)
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 10).padding(.vertical, 5)
            .background(
                Capsule().fill(LinearGradient(
                    colors: [AppPalette.primary, AppPalette.primaryDeep],
                    startPoint: .leading, endPoint: .trailing))
            )
        }
        .buttonStyle(.pressable)
    }

    // MARK: Header

    private var header: some View {
        HStack(alignment: .center, spacing: 14) {
            ZStack {
                Circle()
                    .fill(
                        LinearGradient(
                            colors: [AppPalette.primary.opacity(0.85), AppPalette.warning.opacity(0.85)],
                            startPoint: .topLeading, endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: 56, height: 56)
                    .shadow(color: AppPalette.primary.opacity(0.45), radius: 14, x: 0, y: 6)
                Text(state.me?.avatarEmoji ?? "🙂")
                    .font(.system(size: 28))
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(tr("home.greeting.line"))
                    .font(.system(.footnote, design: .rounded).weight(.semibold))
                    .foregroundStyle(AppPalette.inkSoft.opacity(0.8))
                    .textCase(.uppercase)
                    .tracking(1)
                Text(state.me?.displayName ?? "")
                    .font(.system(.title, design: .rounded).weight(.heavy))
                    .foregroundStyle(AppPalette.ink)
                    .lineLimit(1)
            }
            Spacer()
        }
        .padding(.top, 4)
    }

    // MARK: Steps hero

    private var stepsHeroCard: some View {
        let target = 10000
        let progress = min(Double(state.stepsToday) / Double(target), 1.0)

        return VStack(spacing: 14) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(tr("home.steps"))
                        .font(.system(.footnote, design: .rounded).weight(.semibold))
                        .foregroundStyle(AppPalette.inkSoft.opacity(0.7))
                        .textCase(.uppercase)
                        .tracking(1.2)

                    if state.stepsAvailable {
                        Text("\(state.stepsToday)")
                            .font(.system(size: 56, weight: .heavy, design: .rounded))
                            .foregroundStyle(
                                LinearGradient(
                                    colors: [AppPalette.primary, AppPalette.primaryDeep],
                                    startPoint: .topLeading, endPoint: .bottomTrailing
                                )
                            )
                            .contentTransition(.numericText(value: Double(state.stepsToday)))
                            .animation(.spring(response: 0.5, dampingFraction: 0.7), value: state.stepsToday)
                    } else {
                        Text("—")
                            .font(.system(size: 56, weight: .heavy, design: .rounded))
                            .foregroundStyle(AppPalette.inkSoft)
                    }

                    if !state.stepsAvailable {
                        Label(tr("home.steps.unavailable"), systemImage: "exclamationmark.triangle.fill")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(AppPalette.warning)
                    } else {
                        Text("\(Int(progress * 100))% \(tr("home.dailyGoal"))")
                            .font(.system(.footnote, design: .rounded).weight(.semibold))
                            .foregroundStyle(AppPalette.inkSoft)
                    }
                }
                Spacer()

                ZStack {
                    Circle()
                        .stroke(AppPalette.primary.opacity(0.12), lineWidth: 11)
                    Circle()
                        .trim(from: 0, to: CGFloat(progress))
                        .stroke(
                            LinearGradient(colors: [AppPalette.primary, AppPalette.warning],
                                           startPoint: .topLeading, endPoint: .bottomTrailing),
                            style: StrokeStyle(lineWidth: 11, lineCap: .round)
                        )
                        .rotationEffect(.degrees(-90))
                        .animation(.spring(response: 0.7, dampingFraction: 0.8), value: progress)
                    Text("👟").font(.system(size: 32))
                }
                .frame(width: 92, height: 92)
            }

            if let me = state.me, me.streakDays > 0 {
                HStack(spacing: 8) {
                    Image(systemName: "flame.fill")
                        .foregroundStyle(.white)
                    Text(String(format: tr("home.streak"), me.streakDays))
                        .font(.system(.subheadline, design: .rounded).weight(.bold))
                        .foregroundStyle(.white)
                    Spacer()
                }
                .padding(.vertical, 9).padding(.horizontal, 14)
                .background(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(
                            LinearGradient(colors: [AppPalette.warning, AppPalette.primaryDeep],
                                           startPoint: .leading, endPoint: .trailing)
                        )
                )
                .shadow(color: AppPalette.warning.opacity(0.35), radius: 10, x: 0, y: 5)
            }
        }
        .card(padding: 22, radius: 28)
    }

    // MARK: Motivation

    private var motivationCard: some View {
        HStack(spacing: 12) {
            Text("✨")
                .font(.system(size: 22))
                .frame(width: 38, height: 38)
                .background(
                    Circle().fill(AppPalette.warning.opacity(0.20))
                )
            Text(state.motivation.isEmpty ? "🚀 Время двигаться!" : state.motivation)
                .font(.system(.callout, design: .rounded).weight(.semibold))
                .foregroundStyle(AppPalette.ink)
                .lineLimit(3)
            Spacer()
        }
        .card(padding: 14, radius: 22)
    }

    // MARK: Current activity

    private var currentActivityCard: some View {
        Button {
            Haptics.tap(); showActivityPicker = true
        } label: {
            HStack(spacing: 14) {
                ZStack {
                    Circle()
                        .fill(
                            LinearGradient(colors: [AppPalette.primary.opacity(0.85), AppPalette.warning.opacity(0.7)],
                                           startPoint: .topLeading, endPoint: .bottomTrailing)
                        )
                        .frame(width: 64, height: 64)
                        .shadow(color: AppPalette.primary.opacity(0.35), radius: 10, x: 0, y: 5)
                    Text(currentActivityEmoji).font(.system(size: 32))
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text(tr("home.activity.current"))
                        .font(.system(.footnote, design: .rounded).weight(.semibold))
                        .foregroundStyle(AppPalette.inkSoft.opacity(0.7))
                        .textCase(.uppercase)
                        .tracking(1.2)
                    Text(currentActivityName)
                        .font(.system(.title2, design: .rounded).weight(.heavy))
                        .foregroundStyle(AppPalette.ink)
                        .lineLimit(1)
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(AppPalette.inkSoft.opacity(0.5))
            }
            .card(padding: 16, radius: 24)
        }
        .buttonStyle(.pressable)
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
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 10) {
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
        .padding(.vertical, 12)
        .padding(.horizontal, 4)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 22).stroke(.white.opacity(0.4), lineWidth: 1))
    }

    // MARK: Quick actions

    private var quickActionsRow: some View {
        HStack(spacing: 10) {
            quickActionLink(
                destination: FriendsListView(),
                icon: "person.2.fill",
                titleKey: "home.btn.friends",
                colors: [AppPalette.primary, AppPalette.primaryDeep],
                badge: state.friends.count > 0 ? state.friends.count : nil
            )
            quickActionLink(
                destination: FriendRequestsView(),
                icon: "envelope.badge.fill",
                titleKey: "home.btn.requests",
                colors: [AppPalette.warning, AppPalette.primary],
                badge: state.incoming.count > 0 ? state.incoming.count : nil
            )
            quickActionLink(
                destination: FriendsMapView(),
                icon: "map.fill",
                titleKey: "home.btn.map",
                colors: [AppPalette.secondary, Color(hex: "#3D4DB0")],
                badge: nil
            )
        }
    }

    private func quickActionLink<Dest: View>(
        destination: Dest,
        icon: String,
        titleKey: String,
        colors: [Color],
        badge: Int?
    ) -> some View {
        NavigationLink {
            destination
        } label: {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    ZStack {
                        Image(systemName: icon)
                            .font(.system(size: 19, weight: .bold))
                            .foregroundStyle(.white)
                            .frame(width: 40, height: 40)
                            .background(
                                LinearGradient(colors: colors,
                                               startPoint: .topLeading, endPoint: .bottomTrailing),
                                in: RoundedRectangle(cornerRadius: 12, style: .continuous)
                            )
                            .shadow(color: colors.first?.opacity(0.4) ?? .clear,
                                    radius: 10, x: 0, y: 5)
                        if let b = badge {
                            Text("\(b)")
                                .font(.system(size: 10, weight: .heavy, design: .rounded))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 5).padding(.vertical, 2)
                                .background(Capsule().fill(AppPalette.danger))
                                .offset(x: 18, y: -18)
                        }
                    }
                    Spacer()
                }
                Text(tr(titleKey))
                    .font(.system(.subheadline, design: .rounded).weight(.heavy))
                    .foregroundStyle(AppPalette.ink)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(14)
            .background(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .fill(.ultraThinMaterial)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .stroke(.white.opacity(0.5), lineWidth: 1)
            )
            .shadow(color: AppPalette.ink.opacity(0.06), radius: 10, x: 0, y: 6)
        }
        .buttonStyle(.pressable)
    }

    // MARK: Activities grid

    private var activitiesGrid: some View {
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
            .padding(.vertical, 4)
        }
        .padding(.vertical, 10)
        .padding(.horizontal, 8)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 22).stroke(.white.opacity(0.4), lineWidth: 1))
    }

    // MARK: Reactions

    private var recentReactionsCard: some View {
        VStack(spacing: 8) {
            ForEach(state.recentReactions.prefix(5)) { r in
                HStack(spacing: 12) {
                    Text(r.emoji)
                        .font(.system(size: 22))
                        .frame(width: 38, height: 38)
                        .background(Circle().fill(AppPalette.warning.opacity(0.18)))
                    VStack(alignment: .leading, spacing: 2) {
                        Text(r.fromDisplayName)
                            .font(.system(.subheadline, design: .rounded).weight(.bold))
                            .foregroundStyle(AppPalette.ink)
                        Text(DateFmt.relative(r.createdAt))
                            .font(.caption2)
                            .foregroundStyle(AppPalette.inkSoft.opacity(0.7))
                    }
                    Spacer()
                }
            }
        }
        .card(padding: 16, radius: 22)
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
            VStack(spacing: 6) {
                Text(emoji)
                    .font(.system(size: 32))
                    .scaleEffect(isSelected ? 1.15 : 1.0)
                    .animation(.spring(response: 0.3, dampingFraction: 0.5), value: isSelected)
                Text(name)
                    .font(.system(.caption, design: .rounded).weight(.bold))
                    .foregroundStyle(isSelected ? .white : AppPalette.ink)
                    .lineLimit(1)
            }
            .frame(width: 92, height: 92)
            .background(
                Group {
                    if isSelected {
                        RoundedRectangle(cornerRadius: 20, style: .continuous)
                            .fill(
                                LinearGradient(
                                    colors: [AppPalette.primary, AppPalette.primaryDeep],
                                    startPoint: .topLeading, endPoint: .bottomTrailing
                                )
                            )
                    } else {
                        RoundedRectangle(cornerRadius: 20, style: .continuous)
                            .fill(.white.opacity(0.55))
                    }
                }
            )
            .overlay(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .stroke(isSelected ? .white.opacity(0.5) : .white.opacity(0.7), lineWidth: 1)
            )
            .shadow(color: isSelected ? AppPalette.primary.opacity(0.45) : AppPalette.ink.opacity(0.05),
                    radius: isSelected ? 14 : 6, x: 0, y: isSelected ? 8 : 3)
        }
        .buttonStyle(.pressable)
    }
}

struct MoodChip: View {
    let mood: Mood?
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: { Haptics.tap(); action() }) {
            HStack(spacing: 8) {
                Text(mood?.emoji ?? "🙅")
                    .font(.title3)
                Text(mood?.localizedName ?? "—")
                    .font(.system(.subheadline, design: .rounded).weight(.semibold))
                    .foregroundStyle(isSelected ? .white : AppPalette.ink)
            }
            .padding(.horizontal, 14).padding(.vertical, 9)
            .background(
                Group {
                    if isSelected {
                        Capsule().fill(
                            LinearGradient(colors: [AppPalette.secondary, Color(hex: "#3D4DB0")],
                                           startPoint: .topLeading, endPoint: .bottomTrailing)
                        )
                    } else {
                        Capsule().fill(.white.opacity(0.55))
                    }
                }
            )
            .overlay(
                Capsule().stroke(isSelected ? .white.opacity(0.5) : .white.opacity(0.7), lineWidth: 1)
            )
            .shadow(color: isSelected ? AppPalette.secondary.opacity(0.4) : AppPalette.ink.opacity(0.04),
                    radius: isSelected ? 10 : 4, x: 0, y: isSelected ? 6 : 2)
        }
        .buttonStyle(.pressable)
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
