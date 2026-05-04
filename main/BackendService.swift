// BackendService.swift
// Abstract backend layer + a fully functional mock backend.
//
// The app calls into `BackendService` for all data operations. The default
// implementation `MockBackendService` keeps state in App Group UserDefaults
// (so it survives launches) and simulates real-time updates via a
// PassthroughSubject. Multiple users can be registered locally for demo.
//
// To swap in Firebase later: implement `FirebaseBackendService: BackendService`
// using FirebaseAuth + Firestore listeners, then assign
// `AppState.shared.backend = FirebaseBackendService()` at startup.

import Foundation
import Combine

protocol BackendService: AnyObject {
    // MARK: Auth
    var currentUid: String? { get }
    func signUp(username: String, displayName: String, password: String) async throws -> AppUser
    func signIn(username: String, password: String) async throws -> AppUser
    func signOut()

    // MARK: Users
    func getUser(uid: String) async throws -> AppUser?
    func findUser(byUsername username: String) async throws -> AppUser?
    func updateMe(_ user: AppUser) async throws

    // MARK: Friends / Requests
    func sendFriendRequest(toUid: String) async throws
    func acceptFriendRequest(_ request: FriendRequest) async throws
    func declineFriendRequest(_ request: FriendRequest) async throws
    func cancelFriendRequest(_ request: FriendRequest) async throws
    func unfriend(uid: String) async throws

    func incomingRequests() async throws -> [FriendRequest]
    func outgoingRequests() async throws -> [FriendRequest]
    func friends() async throws -> [AppUser]

    // MARK: Reactions
    func sendReaction(to uid: String, emoji: String, activityId: String) async throws
    func recentReactions(forMe uid: String, limit: Int) async throws -> [Reaction]
    func recentReactions(forFriend uid: String, limit: Int) async throws -> [Reaction]

    // MARK: History / Steps
    func appendHistory(_ entry: ActivityHistoryEntry) async throws
    func todayHistory(forUser uid: String) async throws -> [ActivityHistoryEntry]
    func weekSteps(forUser uid: String) async throws -> [DailySteps]
    func setDailySteps(_ entry: DailySteps) async throws

    // MARK: Real-time
    /// Emits a uid whose user document changed.
    var userChanges: AnyPublisher<String, Never> { get }

    /// Emits when the inbox of friend requests / reactions changes for current user.
    var inboxChanges: AnyPublisher<Void, Never> { get }
}

// MARK: - Errors

enum BackendError: LocalizedError {
    case usernameTaken
    case userNotFound
    case wrongPassword
    case notAuthenticated
    case generic(String)

    var errorDescription: String? {
        switch self {
        case .usernameTaken:    return tr("auth.error.usernameTaken")
        case .userNotFound:     return tr("friends.notFound")
        case .wrongPassword:    return tr("auth.error.invalid")
        case .notAuthenticated: return tr("auth.error.invalid")
        case .generic(let s):   return s
        }
    }
}

// MARK: - MockBackendService (file-backed, persistent across launches)

/// Persisted "database" file inside AppGroup container.
private struct MockDB: Codable {
    var users: [String: AppUser] = [:]                       // uid -> user
    var passwords: [String: String] = [:]                    // uid -> password (hashed not needed for mock)
    var usernameIndex: [String: String] = [:]                // username (lowercased) -> uid
    var requests: [FriendRequest] = []
    var reactions: [Reaction] = []
    var history: [ActivityHistoryEntry] = []
    var dailySteps: [DailySteps] = []
}

final class MockBackendService: BackendService {

    // MARK: storage

    private let dbKey = "mock_db_v1"
    private let authKey = "auth_uid_v1"
    private let queue = DispatchQueue(label: "MockBackend.queue")
    private var db: MockDB

    // MARK: publishers

    private let userChangesSubject = PassthroughSubject<String, Never>()
    private let inboxChangesSubject = PassthroughSubject<Void, Never>()

    var userChanges: AnyPublisher<String, Never> { userChangesSubject.eraseToAnyPublisher() }
    var inboxChanges: AnyPublisher<Void, Never> { inboxChangesSubject.eraseToAnyPublisher() }

    init() {
        let defaults = SharedStorage.defaults
        if let data = defaults.data(forKey: dbKey),
           let decoded = try? JSONDecoder().decode(MockDB.self, from: data) {
            self.db = decoded
        } else {
            self.db = MockDB()
            // Seed with a couple of demo friends so the empty app isn't lonely.
            seedDemoUsers()
        }
    }

    private func persist() {
        if let data = try? JSONEncoder().encode(db) {
            SharedStorage.defaults.set(data, forKey: dbKey)
        }
    }

    private func seedDemoUsers() {
        let demos: [(String, String, String, String)] = [
            ("demo_dasha",  "Даша",  "🌸", "walking"),
            ("demo_misha",  "Миша",  "🦊", "gym"),
            ("demo_kostya", "Костя", "🐺", "toilet")
        ]
        for (uname, name, emoji, act) in demos {
            let uid = "u_\(uname)"
            var u = AppUser.newDefault(uid: uid, username: uname, displayName: name)
            u.avatarEmoji = emoji
            u.currentActivityId = act
            u.stepsToday = Int.random(in: 1500...12000)
            u.streakDays = Int.random(in: 1...30)
            db.users[uid] = u
            db.passwords[uid] = "demo"
            db.usernameIndex[uname.lowercased()] = uid
        }
        persist()
    }

    // MARK: Auth

    var currentUid: String? {
        SharedStorage.getString(.authUid)
    }

    func signUp(username: String, displayName: String, password: String) async throws -> AppUser {
        try await withCheckedThrowingContinuation { cont in
            queue.async { [self] in
                let key = username.lowercased()
                if db.usernameIndex[key] != nil {
                    cont.resume(throwing: BackendError.usernameTaken); return
                }
                let uid = "u_" + UUID().uuidString.prefix(8).lowercased()
                var user = AppUser.newDefault(uid: uid, username: username, displayName: displayName)
                user.language = L10nStore.shared.language.rawValue
                db.users[uid] = user
                db.passwords[uid] = password
                db.usernameIndex[key] = uid
                persist()
                SharedStorage.setString(uid, for: .authUid)
                cont.resume(returning: user)
            }
        }
    }

    func signIn(username: String, password: String) async throws -> AppUser {
        try await withCheckedThrowingContinuation { cont in
            queue.async { [self] in
                let key = username.lowercased()
                guard let uid = db.usernameIndex[key], let user = db.users[uid] else {
                    cont.resume(throwing: BackendError.userNotFound); return
                }
                guard db.passwords[uid] == password else {
                    cont.resume(throwing: BackendError.wrongPassword); return
                }
                SharedStorage.setString(uid, for: .authUid)
                cont.resume(returning: user)
            }
        }
    }

    func signOut() {
        SharedStorage.setString(nil, for: .authUid)
    }

    // MARK: Users

    func getUser(uid: String) async throws -> AppUser? {
        await withCheckedContinuation { cont in
            queue.async { [self] in cont.resume(returning: db.users[uid]) }
        }
    }

    func findUser(byUsername username: String) async throws -> AppUser? {
        await withCheckedContinuation { cont in
            queue.async { [self] in
                let key = username.lowercased()
                if let uid = db.usernameIndex[key] {
                    cont.resume(returning: db.users[uid])
                } else {
                    cont.resume(returning: nil)
                }
            }
        }
    }

    func updateMe(_ user: AppUser) async throws {
        await withCheckedContinuation { cont in
            queue.async { [self] in
                db.users[user.id] = user
                persist()
                userChangesSubject.send(user.id)
                cont.resume()
            }
        }
    }

    // MARK: Friends / Requests

    func sendFriendRequest(toUid: String) async throws {
        guard let me = currentUid else { throw BackendError.notAuthenticated }
        try await withCheckedThrowingContinuation { (cont: CheckedContinuation<Void, Error>) in
            queue.async { [self] in
                guard var fromUser = db.users[me], let toUser = db.users[toUid] else {
                    cont.resume(throwing: BackendError.userNotFound); return
                }
                if fromUser.friendsList.contains(toUid) { cont.resume(); return }
                if db.requests.contains(where: { $0.fromUserId == me && $0.toUserId == toUid && $0.status == "pending" }) {
                    cont.resume(); return
                }
                let req = FriendRequest(
                    id: UUID().uuidString,
                    fromUserId: me, toUserId: toUid,
                    fromUsername: fromUser.username,
                    fromDisplayName: fromUser.displayName,
                    status: "pending",
                    createdAt: Date()
                )
                db.requests.append(req)
                fromUser.pendingSent.append(toUid)
                var to = toUser
                to.pendingReceived.append(me)
                db.users[me] = fromUser
                db.users[toUid] = to
                persist()
                userChangesSubject.send(toUid)
                inboxChangesSubject.send()
                cont.resume()
            }
        }
    }

    func acceptFriendRequest(_ request: FriendRequest) async throws {
        try await withCheckedThrowingContinuation { (cont: CheckedContinuation<Void, Error>) in
            queue.async { [self] in
                guard let idx = db.requests.firstIndex(where: { $0.id == request.id }) else {
                    cont.resume(); return
                }
                db.requests[idx].status = "accepted"
                if var a = db.users[request.fromUserId], var b = db.users[request.toUserId] {
                    if !a.friendsList.contains(b.id) { a.friendsList.append(b.id) }
                    if !b.friendsList.contains(a.id) { b.friendsList.append(a.id) }
                    a.pendingSent.removeAll { $0 == b.id }
                    b.pendingReceived.removeAll { $0 == a.id }
                    db.users[a.id] = a
                    db.users[b.id] = b
                }
                persist()
                userChangesSubject.send(request.fromUserId)
                userChangesSubject.send(request.toUserId)
                inboxChangesSubject.send()
                cont.resume()
            }
        }
    }

    func declineFriendRequest(_ request: FriendRequest) async throws {
        try await withCheckedThrowingContinuation { (cont: CheckedContinuation<Void, Error>) in
            queue.async { [self] in
                if let idx = db.requests.firstIndex(where: { $0.id == request.id }) {
                    db.requests[idx].status = "declined"
                }
                if var b = db.users[request.toUserId] {
                    b.pendingReceived.removeAll { $0 == request.fromUserId }
                    db.users[b.id] = b
                }
                if var a = db.users[request.fromUserId] {
                    a.pendingSent.removeAll { $0 == request.toUserId }
                    db.users[a.id] = a
                }
                persist()
                inboxChangesSubject.send()
                cont.resume()
            }
        }
    }

    func cancelFriendRequest(_ request: FriendRequest) async throws {
        try await declineFriendRequest(request)
    }

    func unfriend(uid: String) async throws {
        guard let me = currentUid else { throw BackendError.notAuthenticated }
        try await withCheckedThrowingContinuation { (cont: CheckedContinuation<Void, Error>) in
            queue.async { [self] in
                if var a = db.users[me] {
                    a.friendsList.removeAll { $0 == uid }
                    if a.widgetSelectedFriend == uid { a.widgetSelectedFriend = nil }
                    db.users[me] = a
                }
                if var b = db.users[uid] {
                    b.friendsList.removeAll { $0 == me }
                    db.users[uid] = b
                }
                persist()
                userChangesSubject.send(me)
                userChangesSubject.send(uid)
                cont.resume()
            }
        }
    }

    func incomingRequests() async throws -> [FriendRequest] {
        guard let me = currentUid else { return [] }
        return await withCheckedContinuation { cont in
            queue.async { [self] in
                cont.resume(returning: db.requests.filter { $0.toUserId == me && $0.status == "pending" }
                    .sorted { $0.createdAt > $1.createdAt })
            }
        }
    }

    func outgoingRequests() async throws -> [FriendRequest] {
        guard let me = currentUid else { return [] }
        return await withCheckedContinuation { cont in
            queue.async { [self] in
                cont.resume(returning: db.requests.filter { $0.fromUserId == me && $0.status == "pending" }
                    .sorted { $0.createdAt > $1.createdAt })
            }
        }
    }

    func friends() async throws -> [AppUser] {
        guard let me = currentUid else { return [] }
        return await withCheckedContinuation { cont in
            queue.async { [self] in
                let friends = (db.users[me]?.friendsList ?? []).compactMap { db.users[$0] }
                cont.resume(returning: friends)
            }
        }
    }

    // MARK: Reactions

    func sendReaction(to uid: String, emoji: String, activityId: String) async throws {
        guard let me = currentUid else { throw BackendError.notAuthenticated }
        try await withCheckedThrowingContinuation { (cont: CheckedContinuation<Void, Error>) in
            queue.async { [self] in
                let from = db.users[me]?.displayName ?? ""
                let r = Reaction(id: UUID().uuidString, fromUserId: me, toUserId: uid,
                                 fromDisplayName: from, emoji: emoji,
                                 activityId: activityId, createdAt: Date())
                db.reactions.append(r)
                if db.reactions.count > 500 { db.reactions.removeFirst(db.reactions.count - 500) }
                persist()
                userChangesSubject.send(uid)
                inboxChangesSubject.send()
                cont.resume()
            }
        }
    }

    func recentReactions(forMe uid: String, limit: Int) async throws -> [Reaction] {
        await withCheckedContinuation { cont in
            queue.async { [self] in
                let rs = db.reactions.filter { $0.toUserId == uid }
                    .sorted { $0.createdAt > $1.createdAt }
                    .prefix(limit)
                cont.resume(returning: Array(rs))
            }
        }
    }

    func recentReactions(forFriend uid: String, limit: Int) async throws -> [Reaction] {
        await withCheckedContinuation { cont in
            queue.async { [self] in
                let rs = db.reactions.filter { $0.toUserId == uid }
                    .sorted { $0.createdAt > $1.createdAt }
                    .prefix(limit)
                cont.resume(returning: Array(rs))
            }
        }
    }

    // MARK: History

    func appendHistory(_ entry: ActivityHistoryEntry) async throws {
        await withCheckedContinuation { cont in
            queue.async { [self] in
                db.history.append(entry)
                if db.history.count > 5000 { db.history.removeFirst(db.history.count - 5000) }
                persist()
                cont.resume()
            }
        }
    }

    func todayHistory(forUser uid: String) async throws -> [ActivityHistoryEntry] {
        await withCheckedContinuation { cont in
            queue.async { [self] in
                let cal = Calendar.current
                let entries = db.history.filter { $0.userId == uid && cal.isDateInToday($0.startedAt) }
                    .sorted { $0.startedAt > $1.startedAt }
                cont.resume(returning: entries)
            }
        }
    }

    func weekSteps(forUser uid: String) async throws -> [DailySteps] {
        await withCheckedContinuation { cont in
            queue.async { [self] in
                var cal = Calendar(identifier: .gregorian)
                cal.timeZone = TimeZone.current
                let today = cal.startOfDay(for: Date())
                var result: [DailySteps] = []
                for i in 0..<7 {
                    if let day = cal.date(byAdding: .day, value: -i, to: today) {
                        if let existing = db.dailySteps.first(where: { $0.userId == uid && cal.isDate($0.date, inSameDayAs: day) }) {
                            result.append(existing)
                        } else {
                            // Synthetic value so charts don't look empty.
                            let synth = DailySteps(id: "\(uid)-syn-\(day.timeIntervalSince1970)",
                                                   userId: uid, date: day,
                                                   steps: i == 0 ? (db.users[uid]?.stepsToday ?? 0) : Int.random(in: 1500...10000))
                            result.append(synth)
                        }
                    }
                }
                cont.resume(returning: result.reversed())
            }
        }
    }

    func setDailySteps(_ entry: DailySteps) async throws {
        await withCheckedContinuation { cont in
            queue.async { [self] in
                if let idx = db.dailySteps.firstIndex(where: { $0.userId == entry.userId && Calendar.current.isDate($0.date, inSameDayAs: entry.date) }) {
                    db.dailySteps[idx] = entry
                } else {
                    db.dailySteps.append(entry)
                }
                persist()
                cont.resume()
            }
        }
    }
}
