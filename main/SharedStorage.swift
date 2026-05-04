// SharedStorage.swift
// App Group UserDefaults — shared between app and widget.
// Persists current snapshot of "me" + selected friend so the widget
// can render even when offline.

import Foundation

enum SharedStorageKey: String {
    case meSnapshot              = "me_snapshot_v1"
    case friendSnapshot          = "friend_snapshot_v1"
    case widgetSettings          = "widget_settings_v1"
    case didShowWidgetTutorial   = "did_show_widget_tutorial_v1"
    case authUid                 = "auth_uid_v1"
    case appLanguage             = "app_language_v1"
    case appTheme                = "app_theme_v1"
    case appTimezone             = "app_timezone_v1"
}

// Snapshot of the current user, persisted for the widget.
struct MeSnapshot: Codable {
    var displayName: String
    var avatarEmoji: String
    var activityId: String
    var customActivityName: String?
    var moodId: String?
    var stepsToday: Int
    var streakDays: Int
    var updatedAt: Date
}

// Snapshot of the friend selected for the widget.
struct FriendSnapshot: Codable {
    var uid: String
    var displayName: String
    var avatarEmoji: String
    var activityId: String
    var customActivityName: String?
    var moodId: String?
    var stepsToday: Int
    var lastLocation: GeoPoint?
    var updatedAt: Date
}

// Visual settings for the widget.
struct WidgetSettings: Codable, Equatable {
    enum Style: String, Codable, CaseIterable {
        case calm
        case bright
        case minimal
    }
    enum Background: String, Codable, CaseIterable {
        case gradient
        case flat
        case emojis
        case paper
    }

    var style: Style
    var background: Background
    var tintHex: String       // "#FF8866"
    var bgHex: String         // "#FFE6D5"

    static let `default` = WidgetSettings(
        style: .calm,
        background: .gradient,
        tintHex: "#FF8866",
        bgHex: "#FFE6D5"
    )
}

enum SharedStorage {
    // MUST match the app group identifier in entitlements.
    static let appGroupId = "group.com.activityfriends.shared"

    static var defaults: UserDefaults {
        // Falls back to standard if app group is not configured (dev/simulator without entitlement).
        return UserDefaults(suiteName: appGroupId) ?? .standard
    }

    // MARK: Generic

    static func setData<T: Encodable>(_ value: T, for key: SharedStorageKey) {
        if let data = try? JSONEncoder().encode(value) {
            defaults.set(data, forKey: key.rawValue)
        }
    }

    static func getData<T: Decodable>(_ type: T.Type, for key: SharedStorageKey) -> T? {
        guard let data = defaults.data(forKey: key.rawValue) else { return nil }
        return try? JSONDecoder().decode(type, from: data)
    }

    static func setString(_ value: String?, for key: SharedStorageKey) {
        defaults.set(value, forKey: key.rawValue)
    }

    static func getString(_ key: SharedStorageKey) -> String? {
        defaults.string(forKey: key.rawValue)
    }

    static func setBool(_ value: Bool, for key: SharedStorageKey) {
        defaults.set(value, forKey: key.rawValue)
    }

    static func getBool(_ key: SharedStorageKey, default def: Bool = false) -> Bool {
        if defaults.object(forKey: key.rawValue) == nil { return def }
        return defaults.bool(forKey: key.rawValue)
    }

    // MARK: Convenience accessors

    static var me: MeSnapshot? {
        get { getData(MeSnapshot.self, for: .meSnapshot) }
        set {
            if let v = newValue { setData(v, for: .meSnapshot) }
            else { defaults.removeObject(forKey: SharedStorageKey.meSnapshot.rawValue) }
        }
    }

    static var friend: FriendSnapshot? {
        get { getData(FriendSnapshot.self, for: .friendSnapshot) }
        set {
            if let v = newValue { setData(v, for: .friendSnapshot) }
            else { defaults.removeObject(forKey: SharedStorageKey.friendSnapshot.rawValue) }
        }
    }

    static var widgetSettings: WidgetSettings {
        get { getData(WidgetSettings.self, for: .widgetSettings) ?? .default }
        set { setData(newValue, for: .widgetSettings) }
    }
}
