// FriendsListView.swift
// Friends + integrated search and reactions. Custom layout (no Form/List)
// to match the premium block-based look used elsewhere.

import SwiftUI

struct FriendsListView: View {
    @EnvironmentObject var state: AppState
    @State private var searchText = ""
    @State private var foundUser: AppUser?
    @State private var notFound = false
    @State private var isSearching = false
    @State private var didLoad = false
    @State private var quickReactionFor: String?
    @FocusState private var searchFocused: Bool

    var body: some View {
        ZStack {
            PremiumBackground()
            ScrollView {
                VStack(spacing: 22) {
                    searchBlock
                    if let f = foundUser {
                        sectionWrap(icon: "sparkle.magnifyingglass", title: tr("friends.search.result")) {
                            foundCell(f)
                        }
                    } else if notFound {
                        sectionWrap(icon: "questionmark.circle", title: tr("friends.search.result")) {
                            notFoundView
                        }
                    }
                    sectionWrap(icon: "person.2.fill", title: tr("friends.title")) {
                        friendsListBlock
                    }
                    Color.clear.frame(height: 32)
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
            }
            .scrollContentBackground(.hidden)
            .scrollDismissesKeyboard(.interactively)
        }
        .navigationDestination(for: String.self) { uid in
            FriendProfileView(uid: uid)
        }
        .navigationTitle(tr("friends.title"))
        .navigationBarTitleDisplayMode(.large)
        .task {
            Log.info("friends", "Friends list opened")
            await state.refreshFriends()
            withAnimation { didLoad = true }
        }
        .refreshable { await state.refreshAll() }
        .sheet(item: Binding(
            get: { quickReactionFor.map(QuickReactionTarget.init) },
            set: { quickReactionFor = $0?.uid }
        )) { target in
            QuickReactionSheet(uid: target.uid)
                .presentationDetents([.height(220)])
                .presentationDragIndicator(.visible)
        }
    }

    @ViewBuilder
    private func sectionWrap<Content: View>(
        icon: String, title: String,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeading(icon: icon, title: title)
            content()
        }
    }

    // MARK: Search

    private var searchBlock: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeading(icon: "magnifyingglass", title: tr("friends.search"))
            HStack(spacing: 10) {
                Image(systemName: "at")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(AppPalette.inkSoft.opacity(0.7))
                TextField(tr("friends.search.field"), text: $searchText)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .focused($searchFocused)
                    .onSubmit(doSearch)
                    .submitLabel(.search)
                    .font(.system(.body, design: .monospaced))
                if isSearching {
                    ProgressView().controlSize(.small)
                } else if !searchText.isEmpty {
                    Button {
                        searchText = ""; foundUser = nil; notFound = false
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(AppPalette.inkSoft.opacity(0.5))
                    }
                }
            }
            .padding(.horizontal, 14).padding(.vertical, 12)
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16))
            .overlay(RoundedRectangle(cornerRadius: 16)
                .stroke(searchFocused ? AppPalette.primary.opacity(0.5) : .white.opacity(0.4),
                        lineWidth: 1))

            Button(action: doSearch) {
                Text(tr("friends.search.go"))
            }
            .buttonStyle(PrimaryCTAStyle())
            .disabled(searchText.trimmingCharacters(in: .whitespaces).isEmpty)
            .opacity(searchText.trimmingCharacters(in: .whitespaces).isEmpty ? 0.5 : 1.0)
        }
    }

    @ViewBuilder
    private var notFoundView: some View {
        HStack(spacing: 10) {
            Image(systemName: "person.crop.circle.badge.questionmark")
                .font(.system(size: 22))
                .foregroundStyle(AppPalette.inkSoft.opacity(0.5))
            Text(tr("friends.notFound"))
                .font(.system(.callout, design: .rounded).weight(.semibold))
                .foregroundStyle(AppPalette.inkSoft)
            Spacer()
        }
        .card(padding: 14, radius: 18)
    }

    @ViewBuilder
    private func foundCell(_ f: AppUser) -> some View {
        HStack(spacing: 12) {
            Text(f.avatarEmoji).font(.system(size: 36))
            VStack(alignment: .leading, spacing: 2) {
                Text(f.displayName)
                    .font(.system(.body, design: .rounded).weight(.bold))
                Text("@\(f.username)")
                    .font(.system(.caption, design: .monospaced))
                    .foregroundStyle(AppPalette.inkSoft.opacity(0.7))
            }
            Spacer()
            if state.me?.id == f.id {
                Text(tr("friends.thatsYou"))
                    .font(.system(.caption, design: .rounded).weight(.semibold))
                    .foregroundStyle(AppPalette.inkSoft)
            } else if state.friends.contains(where: { $0.id == f.id }) {
                Label(tr("friends.alreadyFriends"), systemImage: "checkmark.seal.fill")
                    .font(.system(.caption, design: .rounded).weight(.bold))
                    .foregroundStyle(AppPalette.success)
            } else if state.outgoing.contains(where: { $0.toUserId == f.id }) {
                Label(tr("friends.requested"), systemImage: "clock.fill")
                    .font(.system(.caption, design: .rounded).weight(.bold))
                    .foregroundStyle(AppPalette.warning)
            } else {
                Button(tr("friends.add")) {
                    Task {
                        Log.info("friends", "Sending request to \(f.username)")
                        try? await state.sendFriendRequest(toUid: f.id)
                        Haptics.success()
                    }
                }
                .buttonStyle(PrimaryCTAStyle(fullWidth: false))
            }
        }
        .card(padding: 14, radius: 18)
    }

    // MARK: Friends list

    @ViewBuilder
    private var friendsListBlock: some View {
        if !didLoad {
            VStack(spacing: 8) {
                ForEach(0..<3, id: \.self) { _ in
                    SkeletonRow().card(padding: 14, radius: 18)
                }
            }
        } else if state.friends.isEmpty {
            VStack(spacing: 10) {
                Image(systemName: "person.2.slash")
                    .font(.system(size: 30))
                    .foregroundStyle(AppPalette.inkSoft.opacity(0.5))
                Text(tr("friends.empty"))
                    .font(.system(.callout, design: .rounded).weight(.semibold))
                    .foregroundStyle(AppPalette.inkSoft)
            }
            .frame(maxWidth: .infinity)
            .card(padding: 28, radius: 22)
        } else {
            VStack(spacing: 8) {
                ForEach(state.friends) { f in
                    NavigationLink(value: f.id) {
                        FriendRow(user: f)
                            .card(padding: 14, radius: 18)
                    }
                    .buttonStyle(.pressable)
                    .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                        Button(role: .destructive) {
                            Task {
                                try? await state.unfriend(uid: f.id)
                                Haptics.warning()
                            }
                        } label: { Label(tr("friends.unfriend"), systemImage: "person.fill.xmark") }
                        Button {
                            Haptics.tap()
                            quickReactionFor = f.id
                        } label: { Label(tr("react.send"), systemImage: "face.smiling") }
                        .tint(.orange)
                    }
                }
            }
        }
    }

    private func doSearch() {
        Log.info("friends", "Search: \(searchText)")
        isSearching = true
        notFound = false
        foundUser = nil
        searchFocused = false
        Task {
            let q = searchText.trimmingCharacters(in: .whitespaces)
            let res = try? await state.backend.findUser(byUsername: q)
            if let res {
                foundUser = res
                Log.info("friends", "Search hit: \(res.username)")
            } else {
                notFound = true
                Log.info("friends", "Search miss")
            }
            isSearching = false
        }
    }
}

struct FriendRow: View {
    let user: AppUser
    var body: some View {
        HStack(spacing: 12) {
            Text(user.avatarEmoji).font(.system(size: 30))
            VStack(alignment: .leading, spacing: 4) {
                Text(user.displayName)
                    .font(.system(.body, design: .rounded).weight(.bold))
                    .foregroundStyle(AppPalette.ink)
                HStack(spacing: 4) {
                    Text(activityEmoji)
                    Text(activityName)
                        .font(.system(.caption, design: .rounded).weight(.semibold))
                        .foregroundStyle(AppPalette.inkSoft)
                    Text("·").foregroundStyle(AppPalette.inkSoft.opacity(0.5))
                    Text(DateFmt.relative(user.lastActivityChangeAt))
                        .font(.system(.caption2, design: .monospaced))
                        .foregroundStyle(AppPalette.inkSoft.opacity(0.6))
                }
            }
            Spacer()
            if user.shareSteps {
                HStack(spacing: 3) {
                    Image(systemName: "figure.walk")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(AppPalette.success)
                    Text("\(user.stepsToday)")
                        .font(.system(.caption, design: .monospaced).weight(.heavy))
                        .foregroundStyle(AppPalette.success)
                }
                .padding(.horizontal, 8).padding(.vertical, 4)
                .background(AppPalette.success.opacity(0.12), in: Capsule())
            }
        }
    }

    private var activityEmoji: String {
        if user.currentActivityId.hasPrefix("custom_"),
           let c = user.customActivities.first(where: { $0.id == user.currentActivityId }) {
            return c.emoji
        }
        return Activities.emoji(for: user.currentActivityId)
    }

    private var activityName: String {
        if user.currentActivityId.hasPrefix("custom_"),
           let c = user.customActivities.first(where: { $0.id == user.currentActivityId }) {
            return c.name
        }
        return Activities.name(for: user.currentActivityId, customName: user.customActivityName)
    }
}

// MARK: - Quick reaction sheet

struct QuickReactionTarget: Identifiable {
    let uid: String
    var id: String { uid }
}

struct QuickReactionSheet: View {
    @EnvironmentObject var state: AppState
    @Environment(\.dismiss) var dismiss
    let uid: String
    @State private var sentEmoji: String?

    let emojis = ["👍", "🔥", "❤️", "😂", "👏", "😮", "🤝"]

    var body: some View {
        VStack(spacing: 18) {
            Text(tr("react.send"))
                .font(.system(.headline, design: .rounded).weight(.bold))
                .padding(.top, 8)
            HStack(spacing: 12) {
                ForEach(emojis, id: \.self) { e in
                    Button {
                        Task {
                            Haptics.success()
                            await state.sendReaction(toUid: uid, emoji: e)
                            sentEmoji = e
                            try? await Task.sleep(nanoseconds: 700_000_000)
                            dismiss()
                        }
                    } label: {
                        Text(e).font(.system(size: 30))
                            .padding(10)
                            .background(.ultraThinMaterial, in: Circle())
                            .overlay(Circle().stroke(.white.opacity(0.5), lineWidth: 1))
                    }
                    .buttonStyle(.pressable)
                }
            }
            if let e = sentEmoji {
                FloatingEmojiView(emoji: e)
                    .frame(height: 0)
            }
            Spacer()
        }
        .padding(20)
    }
}
