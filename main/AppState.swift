// AppState.swift
// Central observable holding "me", friends, and reactive plumbing.

import Foundation
import Combine
import SwiftUI
import WidgetKit
import CoreLocation
import FirebaseCore
#if canImport(UserNotifications)
import UserNotifications
#endif

@MainActor
final class AppState: ObservableObject {
    static let shared = AppState()

    let backend: BackendService
    let l10n: L10nStore = .shared

    @Published var me: AppUser?
    @Published var friends: [AppUser] = []
    @Published var incoming: [FriendRequest] = []
    @Published var outgoing: [FriendRequest] = []
    @Published var recentReactions: [Reaction] = []
    @Published var theme: AppTheme = .system
    @Published var stepsToday: Int = 0
    @Published var stepsAvailable: Bool = false
    @Published var motivation: String = ""
    @Published var nearbyNotificationShown: Set<String> = []   // friend uids we already pinged

    private var cancellables = Set<AnyCancellable>()

    init() {
        // Pick backend: real Firebase if FirebaseApp configured, else local mock.
        if FirebaseApp.app() != nil {
            self.backend = FirebaseBackendService()
        } else {
            self.backend = MockBackendService()
        }
        if let raw = SharedStorage.getString(.appTheme), let t = AppTheme(rawValue: raw) {
            self.theme = t
        }

        // Hook location updates -> push to backend if enabled.
        LocationManager.shared.onUpdate = { [weak self] pt in
            Task { await self?.handleLocationUpdate(pt) }
        }

        // Listen for backend changes.
        backend.userChanges
            .receive(on: RunLoop.main)
            .sink { [weak self] uid in
                Task { await self?.handleUserChange(uid: uid) }
            }
            .store(in: &cancellables)

        backend.inboxChanges
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                Task { await self?.refreshInbox() }
            }
            .store(in: &cancellables)
    }

    // MARK: Bootstrap

    var isAuthenticated: Bool { me != nil }

    func bootstrap() async {
        Log.info("app", "Bootstrap started")
        if let uid = backend.currentUid {
            Log.debug("app", "Found persisted uid \(uid.prefix(8))…")
            if let user = try? await backend.getUser(uid: uid) {
                me = user
                Log.info("auth", "Restored session for \(user.username)")
                await refreshAll()
                await refreshSteps()
            } else {
                Log.warn("auth", "Persisted uid found but user document missing")
            }
        } else {
            Log.info("auth", "No persisted session")
        }
    }

    // MARK: Auth

    func signUp(username: String, displayName: String, password: String) async throws {
        Log.info("auth", "Sign-up requested: \(username)")
        do {
            let user = try await backend.signUp(username: username, displayName: displayName, password: password)
            self.me = user
            Log.info("auth", "Sign-up OK: \(user.username) uid=\(user.id.prefix(8))…")
            await refreshAll()
            await refreshSteps()
        } catch {
            Log.error("auth", "Sign-up failed", error: error)
            throw error
        }
    }

    func signIn(username: String, password: String) async throws {
        Log.info("auth", "Sign-in requested: \(username)")
        do {
            let user = try await backend.signIn(username: username, password: password)
            self.me = user
            Log.info("auth", "Sign-in OK: \(user.username)")
            await refreshAll()
            await refreshSteps()
        } catch {
            Log.error("auth", "Sign-in failed", error: error)
            throw error
        }
    }

    func signOut() {
        Log.info("auth", "Sign-out")
        backend.signOut()
        me = nil
        friends = []
        incoming = []
        outgoing = []
        SharedStorage.me = nil
        SharedStorage.friend = nil
        WidgetCenter.shared.reloadAllTimelines()
    }

    // MARK: Refresh

    func refreshAll() async {
        await refreshMe()
        await refreshFriends()
        await refreshInbox()
        await refreshReactions()
        syncSnapshotsToWidget()
    }

    func refreshMe() async {
        guard let uid = me?.id else { return }
        if let u = try? await backend.getUser(uid: uid) { me = u }
    }

    func refreshFriends() async {
        if let f = try? await backend.friends() {
            friends = f
        }
    }

    func refreshInbox() async {
        incoming = (try? await backend.incomingRequests()) ?? []
        outgoing = (try? await backend.outgoingRequests()) ?? []
    }

    func refreshReactions() async {
        guard let uid = me?.id else { return }
        recentReactions = (try? await backend.recentReactions(forMe: uid, limit: 20)) ?? []
    }

    func refreshSteps() async {
        let mgr = HealthKitManager.shared
        guard mgr.isAvailable else {
            stepsAvailable = false
            Log.warn("health", "HealthKit unavailable on device")
            motivation = MotivationalPhrases.phrase(forSteps: stepsToday, language: l10n.language)
            return
        }

        // Always re-request — iOS de-dupes prompts so the user only sees the
        // sheet once, but this lets us re-probe in case they granted access
        // after first denying.
        await mgr.requestAuthorization()
        let s = await mgr.todaySteps(timezone: timezone)
        stepsAvailable = (mgr.authState == .authorized || s > 0)
        stepsToday = s
        Log.info("health", "Steps today: \(s); state=\(mgr.authState)")

        if var u = me {
            let oldSteps = u.stepsToday
            u.stepsToday = s
            u.streakDays = updatedStreak(for: u, newSteps: s, oldSteps: oldSteps)
            me = u
            try? await backend.updateMe(u)
            let day = DateFmt.startOfDay(Date(), in: timezone)
            let f = DateFormatter()
            f.dateFormat = "yyyy-MM-dd"
            f.timeZone = timezone
            let dayKey = f.string(from: day)
            let entry = DailySteps(id: "\(u.id)-\(dayKey)", userId: u.id, date: day, steps: s)
            try? await backend.setDailySteps(entry)
        }
        motivation = MotivationalPhrases.phrase(forSteps: stepsToday, language: l10n.language)
        syncSnapshotsToWidget()
    }

    private func updatedStreak(for user: AppUser, newSteps: Int, oldSteps: Int) -> Int {
        // If user crossed >= 3000 steps for the first time today -> bump streak.
        // (Simple, deterministic enough for demo.)
        if oldSteps < 3000, newSteps >= 3000 {
            return user.streakDays + 1
        }
        return user.streakDays
    }

    // MARK: Activity changes

    func setActivity(_ activityId: String, customName: String? = nil) async {
        guard var u = me else {
            Log.warn("activity", "setActivity called with no user")
            return
        }
        Log.info("activity", "Set activity → \(activityId)" + (customName.map { " (\($0))" } ?? ""))
        u.currentActivityId = activityId
        u.customActivityName = customName
        u.lastActivityChangeAt = Date()
        me = u
        do {
            try await backend.updateMe(u)
            Log.debug("activity", "Synced activity to backend")
        } catch {
            Log.error("activity", "Backend sync failed", error: error)
        }
        let entry = ActivityHistoryEntry(id: UUID().uuidString,
                                         userId: u.id, activityId: activityId, customName: customName,
                                         moodId: u.moodId, startedAt: Date(), endedAt: nil,
                                         stepsAtStart: u.stepsToday)
        try? await backend.appendHistory(entry)
        Haptics.tap()
        syncSnapshotsToWidget()
        if #available(iOS 16.2, *) {
            LiveActivityManager.startOrUpdate(me: u, stepsToday: stepsToday)
        }
    }

    func setMood(_ moodId: String?) async {
        guard var u = me else { return }
        Log.info("mood", "Set mood → \(moodId ?? "nil")")
        u.moodId = moodId
        me = u
        try? await backend.updateMe(u)
        syncSnapshotsToWidget()
    }

    func addCustomActivity(emoji: String, name: String) async {
        guard var u = me else { return }
        let id = "custom_\(UUID().uuidString.prefix(6))"
        u.customActivities.append(CustomActivity(id: id, emoji: emoji, name: name))
        me = u
        try? await backend.updateMe(u)
    }

    // MARK: Friends

    func sendFriendRequest(toUid: String) async throws {
        try await backend.sendFriendRequest(toUid: toUid)
        await refreshInbox()
    }

    func acceptRequest(_ r: FriendRequest) async throws {
        try await backend.acceptFriendRequest(r)
        await refreshAll()
    }

    func declineRequest(_ r: FriendRequest) async throws {
        try await backend.declineFriendRequest(r)
        await refreshInbox()
    }

    func cancelRequest(_ r: FriendRequest) async throws {
        try await backend.cancelFriendRequest(r)
        await refreshInbox()
    }

    func unfriend(uid: String) async throws {
        try await backend.unfriend(uid: uid)
        await refreshAll()
    }

    func selectFriendForWidget(uid: String?) async {
        guard var u = me else { return }
        u.widgetSelectedFriend = uid
        me = u
        try? await backend.updateMe(u)
        await syncFriendSnapshot()
    }

    func sendReaction(toUid: String, emoji: String) async {
        guard let me = me else { return }
        let actId = friends.first(where: { $0.id == toUid })?.currentActivityId ?? ""
        try? await backend.sendReaction(to: toUid, emoji: emoji, activityId: actId)
        Haptics.success()
        _ = me
    }

    // MARK: Privacy

    func setShareLocation(_ on: Bool) async {
        guard var u = me else { return }
        u.shareLocation = on
        me = u
        try? await backend.updateMe(u)
        if on {
            LocationManager.shared.requestWhenInUse()
            LocationManager.shared.start()
        } else {
            LocationManager.shared.stop()
        }
    }

    func setShareSteps(_ on: Bool) async {
        guard var u = me else { return }
        u.shareSteps = on
        me = u
        try? await backend.updateMe(u)
    }

    func setLanguage(_ lang: AppLanguage) async {
        l10n.set(lang)
        guard var u = me else { return }
        u.language = lang.rawValue
        me = u
        try? await backend.updateMe(u)
        syncSnapshotsToWidget()
    }

    func setTheme(_ t: AppTheme) {
        theme = t
        SharedStorage.setString(t.rawValue, for: .appTheme)
        if var u = me {
            u.theme = t.rawValue
            me = u
            Task { try? await backend.updateMe(u) }
        }
    }

    func setTimezone(_ id: String) async {
        SharedStorage.setString(id, for: .appTimezone)
        guard var u = me else { return }
        u.timezone = id
        me = u
        try? await backend.updateMe(u)
        await refreshSteps()
    }

    var timezone: TimeZone {
        if let id = me?.timezone, let tz = TimeZone(identifier: id) { return tz }
        if let id = SharedStorage.getString(.appTimezone), let tz = TimeZone(identifier: id) { return tz }
        return TimeZone(identifier: "Europe/Moscow") ?? .current
    }

    // MARK: Reaction handler from another user

    @MainActor
    private func handleUserChange(uid: String) async {
        if uid == me?.id {
            await refreshMe()
            await refreshReactions()
        } else if friends.contains(where: { $0.id == uid }) {
            await refreshFriends()
        }
        syncSnapshotsToWidget()
    }

    // MARK: Location

    @MainActor
    private func handleLocationUpdate(_ pt: GeoPoint) async {
        guard var u = me, u.shareLocation else { return }
        u.lastLocation = pt
        me = u
        try? await backend.updateMe(u)

        // Smart "friend nearby walking" notification.
        await refreshFriends()
        for f in friends {
            guard f.shareLocation, f.currentActivityId == "walking",
                  let fl = f.lastLocation else { continue }
            let myCL = CLLocation(latitude: pt.lat, longitude: pt.lon)
            let frCL = CLLocation(latitude: fl.lat, longitude: fl.lon)
            if myCL.distance(from: frCL) < 500, !nearbyNotificationShown.contains(f.id) {
                nearbyNotificationShown.insert(f.id)
                postNearbyNotification(friend: f)
            }
        }
    }

    private func postNearbyNotification(friend: AppUser) {
        #if canImport(UserNotifications)
        let content = UNMutableNotificationContent()
        content.title = tr("app.name")
        content.body = String(format: tr("map.nearby.notif"), friend.displayName)
        content.sound = .default
        let req = UNNotificationRequest(identifier: "nearby_\(friend.id)", content: content, trigger: nil)
        Task { try? await UNUserNotificationCenter.current().add(req) }
        #endif
    }

    // MARK: Widget snapshot sync

    func syncSnapshotsToWidget() {
        let isAppGroupAvailable = (UserDefaults(suiteName: SharedStorage.appGroupId) != nil)
        if !isAppGroupAvailable {
            Log.warn("widget", "App Group not available — widget can't read shared snapshot")
        }
        if let me = me {
            SharedStorage.me = MeSnapshot(
                displayName: me.displayName,
                avatarEmoji: me.avatarEmoji,
                activityId: me.currentActivityId,
                customActivityName: me.customActivityName,
                moodId: me.moodId,
                stepsToday: stepsToday,
                streakDays: me.streakDays,
                updatedAt: Date()
            )
            Log.debug("widget", "Wrote me snapshot: act=\(me.currentActivityId) steps=\(stepsToday)")
        } else {
            SharedStorage.me = nil
        }
        Task { await syncFriendSnapshot() }
        WidgetCenter.shared.reloadAllTimelines()
        Log.debug("widget", "Reload all timelines requested")
    }

    func syncFriendSnapshot() async {
        guard let uid = me?.widgetSelectedFriend, let f = try? await backend.getUser(uid: uid) else {
            SharedStorage.friend = nil
            WidgetCenter.shared.reloadAllTimelines()
            return
        }
        SharedStorage.friend = FriendSnapshot(
            uid: f.id,
            displayName: f.displayName,
            avatarEmoji: f.avatarEmoji,
            activityId: f.currentActivityId,
            customActivityName: f.customActivityName,
            moodId: f.moodId,
            stepsToday: f.stepsToday,
            lastLocation: f.lastLocation,
            updatedAt: Date()
        )
        WidgetCenter.shared.reloadAllTimelines()
    }
}
