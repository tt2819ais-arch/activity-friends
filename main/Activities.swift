// Activities.swift
// Built-in activities and moods.

import Foundation

struct Activity: Identifiable, Equatable, Hashable {
    let id: String
    let emoji: String
    let nameKey: String     // localization key

    var localizedName: String {
        L10n.string(nameKey)
    }
}

struct Mood: Identifiable, Equatable, Hashable {
    let id: String
    let emoji: String
    let nameKey: String

    var localizedName: String {
        L10n.string(nameKey)
    }
}

enum Activities {
    static let all: [Activity] = [
        Activity(id: "sleep",   emoji: "😴", nameKey: "activity.sleep"),
        Activity(id: "walking", emoji: "🚶", nameKey: "activity.walking"),
        Activity(id: "toilet",  emoji: "🚽", nameKey: "activity.toilet"),
        Activity(id: "home",    emoji: "🏠", nameKey: "activity.home"),
        Activity(id: "work",    emoji: "💼", nameKey: "activity.work"),
        Activity(id: "study",   emoji: "📚", nameKey: "activity.study"),
        Activity(id: "gym",     emoji: "🏋️", nameKey: "activity.gym"),
        Activity(id: "cinema",  emoji: "🎬", nameKey: "activity.cinema"),
        Activity(id: "eating",  emoji: "🍔", nameKey: "activity.eating"),
        Activity(id: "commute", emoji: "🚗", nameKey: "activity.commute")
    ]

    static func by(id: String) -> Activity? {
        all.first { $0.id == id }
    }

    static func emoji(for id: String) -> String {
        by(id: id)?.emoji ?? "❓"
    }

    static func name(for id: String, customName: String? = nil) -> String {
        if let customName, !customName.isEmpty { return customName }
        return by(id: id)?.localizedName ?? id
    }
}

enum Moods {
    static let all: [Mood] = [
        Mood(id: "happy",   emoji: "😊", nameKey: "mood.happy"),
        Mood(id: "neutral", emoji: "😐", nameKey: "mood.neutral"),
        Mood(id: "sad",     emoji: "😔", nameKey: "mood.sad"),
        Mood(id: "love",    emoji: "🥰", nameKey: "mood.love"),
        Mood(id: "tired",   emoji: "😴", nameKey: "mood.tired"),
        Mood(id: "angry",   emoji: "😠", nameKey: "mood.angry"),
        Mood(id: "fire",    emoji: "🔥", nameKey: "mood.fire")
    ]

    static func by(id: String?) -> Mood? {
        guard let id else { return nil }
        return all.first { $0.id == id }
    }
}
