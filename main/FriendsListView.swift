// FriendsListView.swift
// Friends + integrated search and reactions.

import SwiftUI

struct FriendsListView: View {
    @EnvironmentObject var state: AppState
    @State private var searchText = ""
    @State private var foundUser: AppUser?
    @State private var notFound = false
    @State private var isSearching = false
    @State private var didLoad = false
    @State private var quickReactionFor: String?

    var body: some View {
        List {
            Section {
                HStack {
                    TextField(tr("friends.search.field"), text: $searchText)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .onSubmit(doSearch)
                    if isSearching {
                        ProgressView().controlSize(.small)
                    } else {
                        Button(action: doSearch) {
                            Image(systemName: "magnifyingglass.circle.fill").font(.title2)
                        }
                        .disabled(searchText.trimmingCharacters(in: .whitespaces).isEmpty)
                    }
                }
            } header: {
                Text(tr("friends.search"))
            }

            if let f = foundUser {
                Section {
                    foundCell(f)
                }
            } else if notFound {
                Section { Text(tr("friends.notFound")).foregroundStyle(.secondary) }
            }

            Section {
                if !didLoad {
                    ForEach(0..<3, id: \.self) { _ in SkeletonRow() }
                } else if state.friends.isEmpty {
                    Text(tr("friends.empty")).foregroundStyle(.secondary)
                } else {
                    ForEach(state.friends) { f in
                        NavigationLink(value: f.id) {
                            FriendRow(user: f)
                        }
                        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                            Button(role: .destructive) {
                                Task { try? await state.unfriend(uid: f.id); Haptics.warning() }
                            } label: { Label(tr("friends.unfriend"), systemImage: "person.fill.xmark") }
                            Button {
                                Haptics.tap()
                                quickReactionFor = f.id
                            } label: { Label("React", systemImage: "face.smiling") }
                            .tint(.orange)
                        }
                    }
                }
            } header: {
                Text(tr("friends.title"))
            }
        }
        .navigationDestination(for: String.self) { uid in
            FriendProfileView(uid: uid)
        }
        .navigationTitle(tr("friends.title"))
        .task {
            await state.refreshFriends()
            withAnimation { didLoad = true }
        }
        .refreshable { await state.refreshAll() }
        .sheet(item: Binding(
            get: { quickReactionFor.map(QuickReactionTarget.init) },
            set: { quickReactionFor = $0?.uid }
        )) { target in
            QuickReactionSheet(uid: target.uid)
                .presentationDetents([.height(200)])
                .presentationDragIndicator(.visible)
        }
    }

    @ViewBuilder
    private func foundCell(_ f: AppUser) -> some View {
        HStack {
            Text(f.avatarEmoji).font(.system(size: 30))
            VStack(alignment: .leading) {
                Text(f.displayName).font(.headline)
                Text("@\(f.username)").font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            if state.me?.id == f.id {
                Text("Это ты").foregroundStyle(.secondary).font(.caption)
            } else if state.friends.contains(where: { $0.id == f.id }) {
                Text(tr("friends.alreadyFriends")).font(.caption).foregroundStyle(.green)
            } else if state.outgoing.contains(where: { $0.toUserId == f.id }) {
                Text(tr("friends.requested")).font(.caption).foregroundStyle(.orange)
            } else {
                Button(tr("friends.add")) {
                    Task {
                        try? await state.sendFriendRequest(toUid: f.id)
                        Haptics.success()
                    }
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.small)
            }
        }
    }

    private func doSearch() {
        isSearching = true
        notFound = false
        foundUser = nil
        Task {
            let q = searchText.trimmingCharacters(in: .whitespaces)
            let res = try? await state.backend.findUser(byUsername: q)
            if let res {
                foundUser = res
            } else {
                notFound = true
            }
            isSearching = false
        }
    }
}

struct FriendRow: View {
    let user: AppUser
    var body: some View {
        HStack {
            Text(user.avatarEmoji).font(.system(size: 28))
            VStack(alignment: .leading, spacing: 2) {
                Text(user.displayName).font(.headline)
                HStack(spacing: 4) {
                    Text(activityEmoji)
                    Text(activityName).font(.caption)
                    Text("·").foregroundStyle(.secondary)
                    Text(DateFmt.relative(user.lastActivityChangeAt))
                        .font(.caption2).foregroundStyle(.secondary)
                }
            }
            Spacer()
            if user.shareSteps {
                VStack(alignment: .trailing, spacing: 2) {
                    Text("\(user.stepsToday)").font(.callout.bold())
                    Text("👟").font(.caption2)
                }
            }
        }
        .padding(.vertical, 4)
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

// MARK: - Quick reaction sheet (used by swipe action / long-press)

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
            Text(tr("react.send")).font(.headline)
            HStack(spacing: 14) {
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
                        Text(e).font(.system(size: 32))
                            .padding(8)
                            .background(.thinMaterial, in: Circle())
                    }
                    .buttonStyle(.pressable)
                }
            }
            if let e = sentEmoji {
                FloatingEmojiView(emoji: e)
                    .frame(height: 0)
            }
        }
        .padding()
    }
}
