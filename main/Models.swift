// Models.swift
// All shared data models for Activity Friends.
// Codable so they can be persisted to App Group / Firestore.

import Foundation
import CoreLocation

// MARK: - User

struct AppUser: Codable, Identifiable, Equatable, Hashable {
    var id: String                     // uid
    var username: String
    var displayName: String
    var avatarEmoji: String
    var currentActivityId: String      // matches Activity.id
    var customActivityName: String?    // when user picked a custom activity
    var moodId: String?                // optional mood
    var shareLocation: Bool
    var shareSteps: Bool
    var lastLocation: GeoPoint?
    var stepsToday: Int
    var streakDays: Int
    var friendsList: [String]
    var pendingReceived: [String]
    var pendingSent: [String]
    var widgetSelectedFriend: String?
    var theme: String                  // "system" | "light" | "dark"
    var language: String               // "ru" | "en"
    var timezone: String               // "Europe/Moscow"
    var lastActivityChangeAt: Date
    var customActivities: [CustomActivity]

    static func newDefault(uid: String, username: String, displayName: String) -> AppUser {
        AppUser(
            id: uid,
            username: username,
            displayName: displayName,
            avatarEmoji: "🙂",
            currentActivityId: "home",
            customActivityName: nil,
            moodId: nil,
            shareLocation: false,
            shareSteps: true,
            lastLocation: nil,
            stepsToday: 0,
            streakDays: 0,
            friendsList: [],
            pendingReceived: [],
            pendingSent: [],
            widgetSelectedFriend: nil,
            theme: "system",
            language: "ru",
            timezone: "Europe/Moscow",
            lastActivityChangeAt: Date(),
            customActivities: []
        )
    }
}

// MARK: - GeoPoint (Codable wrapper for CLLocationCoordinate2D)

struct GeoPoint: Codable, Equatable, Hashable {
    var lat: Double
    var lon: Double
    var timestamp: Date

    var coordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: lat, longitude: lon)
    }

    init(lat: Double, lon: Double, timestamp: Date = Date()) {
        self.lat = lat
        self.lon = lon
        self.timestamp = timestamp
    }
}

// MARK: - CustomActivity (user-defined)

struct CustomActivity: Codable, Identifiable, Equatable, Hashable {
    var id: String
    var emoji: String
    var name: String
}

// MARK: - FriendRequest

struct FriendRequest: Codable, Identifiable, Equatable, Hashable {
    var id: String
    var fromUserId: String
    var toUserId: String
    var fromUsername: String
    var fromDisplayName: String
    var status: String   // "pending" | "accepted" | "declined" | "cancelled"
    var createdAt: Date
}

// MARK: - Reaction (one user reacts to another's current activity)

struct Reaction: Codable, Identifiable, Equatable, Hashable {
    var id: String
    var fromUserId: String
    var toUserId: String
    var fromDisplayName: String
    var emoji: String     // 👍 🔥 ❤️ 😂 etc.
    var activityId: String
    var createdAt: Date
}

// MARK: - ActivityHistoryEntry

struct ActivityHistoryEntry: Codable, Identifiable, Equatable, Hashable {
    var id: String
    var userId: String
    var activityId: String
    var customName: String?
    var moodId: String?
    var startedAt: Date
    var endedAt: Date?
    var stepsAtStart: Int?
}

// MARK: - DailySteps (for charts)

struct DailySteps: Codable, Identifiable, Equatable, Hashable {
    var id: String        // "\(userId)-\(yyyy-MM-dd)"
    var userId: String
    var date: Date        // start-of-day in user TZ
    var steps: Int
}
