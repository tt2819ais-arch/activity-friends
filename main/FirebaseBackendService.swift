// FirebaseBackendService.swift
// Real backend backed by Firebase Auth + Firestore.
//
// Why Firestore not Realtime Database:
//  - addSnapshotListener gives us live updates with snapshot diffing — the
//    spec's “friend changes activity → my widget updates immediately” works
//    cleanly with a single users/{uid} listener that we keep open while the
//    app is foregrounded.
//  - Schema matches the JSON shape the spec described.
//
// Auth strategy:
//  - We let the user pick a `username`. Firebase Auth requires email, so we
//    derive `username@activityfriends.local`. The username is stored in the
//    user document as a unique key for search.

import Foundation
import Combine
import FirebaseAuth
import FirebaseCore
import FirebaseFirestore

final class FirebaseBackendService: BackendService {

    // MARK: shared

    private let db = Firestore.firestore()
    private let auth = Auth.auth()

    // Listeners we hold for the lifetime of the signed-in session.
    private var meListener: ListenerRegistration?
    private var friendListeners: [String: ListenerRegistration] = [:]
    private var inboxListener: ListenerRegistration?
    private var reactionListener: ListenerRegistration?

    // Publishers
    private let userChangesSubject = PassthroughSubject<String, Never>()
    private let inboxChangesSubject = PassthroughSubject<Void, Never>()
    var userChanges: AnyPublisher<String, Never> { userChangesSubject.eraseToAnyPublisher() }
    var inboxChanges: AnyPublisher<Void, Never> { inboxChangesSubject.eraseToAnyPublisher() }

    init() {
        // FirebaseApp.configure() is called from app init — but we double-check.
        if FirebaseApp.app() == nil { FirebaseApp.configure() }
        // Offline persistence: keeps the app working without network.
        let settings = db.settings
        settings.cacheSettings = PersistentCacheSettings(sizeBytes: NSNumber(value: 100 * 1024 * 1024))
        db.settings = settings

        // If we have a current Firebase user, set up listeners immediately.
        if let uid = auth.currentUser?.uid {
            attachListeners(for: uid)
        }
    }

    // MARK: helpers

    private func emailFor(username: String) -> String {
        "\(username.lowercased())@activityfriends.local"
    }

    private func usersCol() -> CollectionReference { db.collection("users") }
    private func requestsCol() -> CollectionReference { db.collection("friendRequests") }
    private func reactionsCol() -> CollectionReference { db.collection("reactions") }
    private func historyCol(for uid: String) -> CollectionReference {
        db.collection("users").document(uid).collection("history")
    }
    private func dailyStepsCol(for uid: String) -> CollectionReference {
        db.collection("users").document(uid).collection("dailySteps")
    }

    // Encode/decode AppUser via Firestore's auto-codable.
    private func userDoc(_ uid: String) -> DocumentReference {
        usersCol().document(uid)
    }

    // MARK: Auth

    var currentUid: String? { auth.currentUser?.uid }

    func signUp(username: String, displayName: String, password: String) async throws -> AppUser {
        // Check that username is free.
        let snap = try await usersCol()
            .whereField("username", isEqualTo: username.lowercased())
            .limit(to: 1)
            .getDocuments()
        if !snap.documents.isEmpty { throw BackendError.usernameTaken }

        let result: AuthDataResult
        do {
            result = try await auth.createUser(withEmail: emailFor(username: username), password: password)
        } catch {
            let ns = error as NSError
            // 17007 = emailAlreadyInUse in FIRAuthErrorCode.
            if ns.code == 17007 { throw BackendError.usernameTaken }
            throw BackendError.generic(ns.localizedDescription)
        }

        let uid = result.user.uid
        var user = AppUser.newDefault(uid: uid, username: username.lowercased(), displayName: displayName)
        user.language = L10nStore.shared.language.rawValue
        try userDoc(uid).setData(from: user)
        attachListeners(for: uid)
        return user
    }

    func signIn(username: String, password: String) async throws -> AppUser {
        do {
            let result = try await auth.signIn(withEmail: emailFor(username: username), password: password)
            let uid = result.user.uid
            guard let user = try? await userDoc(uid).getDocument(as: AppUser.self) else {
                throw BackendError.userNotFound
            }
            attachListeners(for: uid)
            return user
        } catch {
            let ns = error as NSError
            // FIRAuthErrorCode raw values:
            // 17009 wrongPassword, 17011 userNotFound, 17004 invalidCredential.
            if ns.code == 17011 { throw BackendError.userNotFound }
            if ns.code == 17009 || ns.code == 17004 { throw BackendError.wrongPassword }
            throw BackendError.generic(ns.localizedDescription)
        }
    }

    func signOut() {
        try? auth.signOut()
        meListener?.remove()
        meListener = nil
        friendListeners.values.forEach { $0.remove() }
        friendListeners.removeAll()
        inboxListener?.remove()
        inboxListener = nil
        reactionListener?.remove()
        reactionListener = nil
    }

    // MARK: Listeners

    private func attachListeners(for uid: String) {
        meListener?.remove()
        meListener = userDoc(uid).addSnapshotListener { [weak self] snap, _ in
            guard snap?.data() != nil else { return }
            self?.userChangesSubject.send(uid)
            if let user = try? snap?.data(as: AppUser.self) {
                self?.refreshFriendListeners(friends: user.friendsList)
            }
        }
        inboxListener?.remove()
        // Single-field listener — no composite index needed; status is filtered client-side.
        inboxListener = requestsCol()
            .whereField("toUserId", isEqualTo: uid)
            .addSnapshotListener { [weak self] _, _ in
                self?.inboxChangesSubject.send()
            }
        reactionListener?.remove()
        // Single equality only — combining with order(by:) would require a composite index.
        reactionListener = reactionsCol()
            .whereField("toUserId", isEqualTo: uid)
            .addSnapshotListener { [weak self] _, _ in
                self?.userChangesSubject.send(uid)
            }
    }

    private func refreshFriendListeners(friends: [String]) {
        let want = Set(friends)
        let have = Set(friendListeners.keys)
        // Remove obsolete.
        for uid in have.subtracting(want) {
            friendListeners[uid]?.remove()
            friendListeners[uid] = nil
        }
        // Add new.
        for uid in want.subtracting(have) {
            friendListeners[uid] = userDoc(uid).addSnapshotListener { [weak self] _, _ in
                self?.userChangesSubject.send(uid)
            }
        }
    }

    // MARK: Users

    func getUser(uid: String) async throws -> AppUser? {
        try? await userDoc(uid).getDocument(as: AppUser.self)
    }

    func findUser(byUsername username: String) async throws -> AppUser? {
        let snap = try await usersCol()
            .whereField("username", isEqualTo: username.lowercased())
            .limit(to: 1)
            .getDocuments()
        return try snap.documents.first?.data(as: AppUser.self)
    }

    func updateMe(_ user: AppUser) async throws {
        try userDoc(user.id).setData(from: user, merge: true)
    }

    // MARK: Friends / Requests

    func sendFriendRequest(toUid: String) async throws {
        guard let me = currentUid else { throw BackendError.notAuthenticated }
        guard let myUser = try await getUser(uid: me) else { throw BackendError.notAuthenticated }
        // Skip if already friends or pending.
        if myUser.friendsList.contains(toUid) { return }
        let existing = try await requestsCol()
            .whereField("fromUserId", isEqualTo: me)
            .whereField("toUserId", isEqualTo: toUid)
            .whereField("status", isEqualTo: "pending")
            .limit(to: 1)
            .getDocuments()
        if !existing.documents.isEmpty { return }

        let req = FriendRequest(
            id: UUID().uuidString,
            fromUserId: me, toUserId: toUid,
            fromUsername: myUser.username,
            fromDisplayName: myUser.displayName,
            status: "pending",
            createdAt: Date()
        )
        try requestsCol().document(req.id).setData(from: req)

        // Mirror in users docs.
        try await userDoc(me).updateData(["pendingSent": FieldValue.arrayUnion([toUid])])
        try await userDoc(toUid).updateData(["pendingReceived": FieldValue.arrayUnion([me])])
    }

    func acceptFriendRequest(_ request: FriendRequest) async throws {
        try await requestsCol().document(request.id).updateData(["status": "accepted"])
        try await userDoc(request.fromUserId).updateData([
            "friendsList": FieldValue.arrayUnion([request.toUserId]),
            "pendingSent": FieldValue.arrayRemove([request.toUserId])
        ])
        try await userDoc(request.toUserId).updateData([
            "friendsList": FieldValue.arrayUnion([request.fromUserId]),
            "pendingReceived": FieldValue.arrayRemove([request.fromUserId])
        ])
    }

    func declineFriendRequest(_ request: FriendRequest) async throws {
        try await requestsCol().document(request.id).updateData(["status": "declined"])
        try await userDoc(request.fromUserId).updateData([
            "pendingSent": FieldValue.arrayRemove([request.toUserId])
        ])
        try await userDoc(request.toUserId).updateData([
            "pendingReceived": FieldValue.arrayRemove([request.fromUserId])
        ])
    }

    func cancelFriendRequest(_ request: FriendRequest) async throws {
        try await declineFriendRequest(request)
    }

    func unfriend(uid: String) async throws {
        guard let me = currentUid else { throw BackendError.notAuthenticated }
        try await userDoc(me).updateData([
            "friendsList": FieldValue.arrayRemove([uid])
        ])
        try await userDoc(uid).updateData([
            "friendsList": FieldValue.arrayRemove([me])
        ])
    }

    func incomingRequests() async throws -> [FriendRequest] {
        // Single-field equality only — avoids needing a composite index.
        guard let me = currentUid else { return [] }
        let snap = try await requestsCol()
            .whereField("toUserId", isEqualTo: me)
            .getDocuments()
        return snap.documents.compactMap { try? $0.data(as: FriendRequest.self) }
            .filter { $0.status == "pending" }
            .sorted { $0.createdAt > $1.createdAt }
    }

    func outgoingRequests() async throws -> [FriendRequest] {
        guard let me = currentUid else { return [] }
        let snap = try await requestsCol()
            .whereField("fromUserId", isEqualTo: me)
            .getDocuments()
        return snap.documents.compactMap { try? $0.data(as: FriendRequest.self) }
            .filter { $0.status == "pending" }
            .sorted { $0.createdAt > $1.createdAt }
    }

    func friends() async throws -> [AppUser] {
        guard let me = currentUid, let mine = try await getUser(uid: me) else { return [] }
        // Firestore "in" supports up to 30 elements; chunk if larger.
        let ids = mine.friendsList
        guard !ids.isEmpty else { return [] }
        var users: [AppUser] = []
        for chunk in ids.chunked(into: 30) {
            let snap = try await usersCol()
                .whereField(FieldPath.documentID(), in: chunk)
                .getDocuments()
            users += snap.documents.compactMap { try? $0.data(as: AppUser.self) }
        }
        return users
    }

    // MARK: Reactions

    func sendReaction(to uid: String, emoji: String, activityId: String) async throws {
        guard let me = currentUid, let mine = try await getUser(uid: me) else { throw BackendError.notAuthenticated }
        let r = Reaction(id: UUID().uuidString, fromUserId: me, toUserId: uid,
                         fromDisplayName: mine.displayName, emoji: emoji,
                         activityId: activityId, createdAt: Date())
        try reactionsCol().document(r.id).setData(from: r)
    }

    func recentReactions(forMe uid: String, limit: Int) async throws -> [Reaction] {
        // Single equality + client-side sort to avoid composite index requirement.
        let snap = try await reactionsCol()
            .whereField("toUserId", isEqualTo: uid)
            .getDocuments()
        return snap.documents.compactMap { try? $0.data(as: Reaction.self) }
            .sorted { $0.createdAt > $1.createdAt }
            .prefix(limit)
            .map { $0 }
    }

    func recentReactions(forFriend uid: String, limit: Int) async throws -> [Reaction] {
        try await recentReactions(forMe: uid, limit: limit)
    }

    // MARK: History / Steps

    func appendHistory(_ entry: ActivityHistoryEntry) async throws {
        try historyCol(for: entry.userId).document(entry.id).setData(from: entry)
    }

    func todayHistory(forUser uid: String) async throws -> [ActivityHistoryEntry] {
        // Single-field range filter — works without a composite index.
        let cal = Calendar.current
        let startOfDay = cal.startOfDay(for: Date())
        let snap = try await historyCol(for: uid)
            .whereField("startedAt", isGreaterThanOrEqualTo: startOfDay)
            .order(by: "startedAt", descending: true)
            .limit(to: 100)
            .getDocuments()
        return snap.documents.compactMap { try? $0.data(as: ActivityHistoryEntry.self) }
    }

    func weekSteps(forUser uid: String) async throws -> [DailySteps] {
        let snap = try await dailyStepsCol(for: uid)
            .order(by: "date", descending: true)
            .limit(to: 7)
            .getDocuments()
        let entries = snap.documents.compactMap { try? $0.data(as: DailySteps.self) }
        return entries.sorted { $0.date < $1.date }
    }

    func setDailySteps(_ entry: DailySteps) async throws {
        try dailyStepsCol(for: entry.userId).document(entry.id).setData(from: entry, merge: true)
    }
}
