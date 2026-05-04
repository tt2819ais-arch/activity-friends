// Helpers.swift
// Tiny utilities used across views.

import Foundation
import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

enum Haptics {
    static func tap() {
        #if canImport(UIKit)
        let g = UIImpactFeedbackGenerator(style: .light)
        g.prepare()
        g.impactOccurred()
        #endif
    }
    static func success() {
        #if canImport(UIKit)
        let g = UINotificationFeedbackGenerator()
        g.notificationOccurred(.success)
        #endif
    }
    static func error() {
        #if canImport(UIKit)
        let g = UINotificationFeedbackGenerator()
        g.notificationOccurred(.error)
        #endif
    }
    static func warning() {
        #if canImport(UIKit)
        let g = UINotificationFeedbackGenerator()
        g.notificationOccurred(.warning)
        #endif
    }
    static func soft() {
        #if canImport(UIKit)
        let g = UIImpactFeedbackGenerator(style: .soft)
        g.prepare()
        g.impactOccurred()
        #endif
    }
}

enum DateFmt {
    static func relative(_ date: Date) -> String {
        let f = RelativeDateTimeFormatter()
        f.unitsStyle = .short
        return f.localizedString(for: date, relativeTo: Date())
    }

    static func short(_ date: Date) -> String {
        let f = DateFormatter()
        f.dateStyle = .short
        f.timeStyle = .short
        return f.string(from: date)
    }

    static func dayOfWeekShort(_ date: Date) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: L10nStore.shared.language == .ru ? "ru_RU" : "en_US")
        f.dateFormat = "EEE"
        return f.string(from: date).capitalized
    }

    static func startOfDay(_ date: Date, in tz: TimeZone) -> Date {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = tz
        return cal.startOfDay(for: date)
    }
}

enum UsernameValidator {
    static func isValid(_ s: String) -> Bool {
        guard s.count >= 3, s.count <= 20 else { return false }
        let allowed = CharacterSet(charactersIn: "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_")
        return s.unicodeScalars.allSatisfy { allowed.contains($0) }
    }
}

extension View {
    @ViewBuilder
    func ifLet<T, Out: View>(_ value: T?, _ transform: (Self, T) -> Out) -> some View {
        if let v = value { transform(self, v) } else { self }
    }
}

extension Array {
    func chunked(into size: Int) -> [[Element]] {
        guard size > 0 else { return [self] }
        return stride(from: 0, to: count, by: size).map { Array(self[$0..<Swift.min($0 + size, count)]) }
    }
}
