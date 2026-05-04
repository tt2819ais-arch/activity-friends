// FirebaseBackendService.swift
// Firestore-only backend. We deliberately do NOT use Firebase Auth so the
// app works on any newly-created Firebase project without requiring the
// Email/Password (or any other) provider to be enabled in the console.
//
// Auth strategy:
//  - On sign-up we generate a random uid (UUID), salt + SHA-256 hash the
//    password, and store username/passwordSalt/passwordHash on the user doc.
//  - On sign-in we query users by username, verify the hash client-side.
//  - The current uid is persisted in App Group UserDefaults so listeners
//    can be re-attached on launch.
//
// Firestore security rules required (test mode is fine for personal use):
//   match /databases/{db}/documents {
//     match /{document=**} { allow read, write: if true; }
//   }
//
// Why Firestore not Realtime Database:
//  - addSnapshotListener gives live updates with snapshot diffing — the
//    spec's "friend changes activity → widget updates immediately" works
//    cleanly with a single users/{uid} listener.

import Foundation
import Combine
import CryptoKit
import FirebaseCore
import FirebaseFirestore

final class FirebaseBackendService: BackendService {

    // MARK: shared

    private let db = Firestore.firestore()

    // Session uid — persisted across launches via SharedStorage.
    private var sessionUid: String?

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

        // Restore session uid from app-group defaults so we can re-attach listeners.
        sessionUid = SharedStorage.getString(.authUid)
        if let uid = sessionUid {
            attachListeners(for: uid)
        }
    }

    // MARK: helpers

    private func usersCol() -> CollectionReference { db.collection("users") }
    private func requestsCol() -> CollectionReference { db.collection("friendRequests") }
    private func reactionsCol() -> CollectionReference { db.collection("reactions") }
    private func historyCol(for uid: String) -> CollectionReference {
        db.collection("users").document(uid).collection("history")
    }
    private func dailyStepsCol(for uid: String) -> CollectionReference {
        db.collection("users").document(uid).collection("dailySteps")
    }

    private func userDoc(_ uid: String) -> DocumentReference {
        usersCol().document(uid)
    }

    /// Salt + SHA-256. Output is hex.
    private func hash(password: String, salt: String) -> String {
        let combined = "\(salt):\(password)"
        let digest = SHA256.hash(data: Data(combined.utf8))
        return digest.map { String(format: "%02x", $0) }.joined()
    }

    /// Map raw Firestore errors to friendly BackendError.
    private func mapError(_ error: Error) -> BackendError {
        let ns = error as NSError
        // Firestore unavailable / no network.
        if ns.domain == FirestoreErrorDomain {
            switch ns.code {
            case 14: return .generic("Нет соединения с сервером")
            case 7:  return .generic("Доступ запрещён. Проверь правила Firestore.")
            default: return .generic(ns.localizedDescription)
            }
        }
        return .generic(ns.localizedDescription)
    }

    // MARK: Auth

    var currentUid: String? { sessionUid ?? SharedStorage.getString(.authUid) }

    func signUp(username: String, displayName: String, password: String) async throws -> AppUser {
        let usernameLower = username.lowercased()

        // Check uniqueness.
        do {
            let snap = try await usersCol()
                .whereField("username", isEqualTo: usernameLower)
                .limit(to: 1)
                .getDocuments()
            if !snap.documents.isEmpty { throw BackendError.usernameTaken }
        } catch let err as BackendError {
            throw err
        } catch {
            throw mapError(error)
        }

        let uid = UUID().uuidString
        let salt = UUID().uuidString
        let hashed = hash(password: password, salt: salt)

        var user = AppUser.newDefault(uid: uid, username: usernameLower, displayName: displayName)
        user.language = L10nStore.shared.language.rawValue

        do {
            // Encode user, then attach credential fields. Firestore.Encoder converts
            // the Codable model to a [String: Any] dict.
            var dict = try Firestore.Encoder().encode(user)
            dict["passwordSalt"] = salt
            dict["passwordHash"] = hashed
            try await userDoc(uid).setData(dict)
        } catch {
            throw mapError(error)
        }

        sessionUid = uid
        SharedStorage.setString(uid, for: .authUid)
        attachListeners(for: uid)
        return user
    }

    func signIn(username: String, password: String) async throws -> AppUser {
        let usernameLower = username.lowercased()

        let doc: QueryDocumentSnapshot
        do {
            let snap = try await usersCol()
                .whereField("username", isEqualTo: usernameLower)
                .limit(to: 1)
                .getDocuments()
            guard let first = snap.documents.first else { throw BackendError.userNotFound }
            doc = first
        } catch let err as BackendError {
            throw err
        } catch {
            throw mapError(error)
        }

        let data = doc.data()
        guard let salt = data["passwordSalt"] as? String,
              let storedHash = data["passwordHash"] as? String else {
            throw BackendError.userNotFound
        }
        let computed = hash(password: password, salt: salt)
        guard computed == storedHash else { throw BackendError.wrongPassword }

        let user: AppUser
        do {
            user = try doc.data(as: AppUser.self)
        } catch {
            throw mapError(error)
        }

        let uid = doc.documentID
        sessionUid = uid
        SharedStorage.setString(uid, for: .authUid)
        attachListeners(for: uid)
        return user
    }

    func signOut() {
        sessionUid = nil
        SharedStorage.setString(nil, for: .authUid)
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
