// FriendRequestsView.swift
// Incoming and outgoing friend requests.

import SwiftUI

struct FriendRequestsView: View {
    @EnvironmentObject var state: AppState

    var body: some View {
        List {
            Section(tr("requests.incoming")) {
                if state.incoming.isEmpty {
                    Text(tr("requests.empty.incoming")).foregroundStyle(.secondary)
                } else {
                    ForEach(state.incoming) { r in
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(r.fromDisplayName).font(.headline)
                                Text("@\(r.fromUsername)").font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer()
                            Button(tr("requests.accept")) {
                                Task { try? await state.acceptRequest(r); Haptics.success() }
                            }
                            .buttonStyle(.borderedProminent)
                            Button(tr("requests.decline")) {
                                Task { try? await state.declineRequest(r) }
                            }
                            .buttonStyle(.bordered)
                        }
                    }
                }
            }
            Section(tr("requests.outgoing")) {
                if state.outgoing.isEmpty {
                    Text(tr("requests.empty.outgoing")).foregroundStyle(.secondary)
                } else {
                    ForEach(state.outgoing) { r in
                        HStack {
                            Text(r.toUserId).font(.subheadline)
                            Spacer()
                            Button(tr("requests.cancel")) {
                                Task { try? await state.cancelRequest(r) }
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                        }
                    }
                }
            }
        }
        .navigationTitle(tr("requests.title"))
        .task { await state.refreshInbox() }
        .refreshable { await state.refreshInbox() }
    }
}
