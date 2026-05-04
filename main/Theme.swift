// Theme.swift
// Color/Theme helpers shared between app and widget.

import SwiftUI

enum AppTheme: String, CaseIterable, Identifiable {
    case system, light, dark
    var id: String { rawValue }

    var colorScheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .light:  return .light
        case .dark:   return .dark
        }
    }

    var titleKey: String {
        switch self {
        case .system: return "theme.system"
        case .light:  return "theme.light"
        case .dark:   return "theme.dark"
        }
    }
}

extension Color {
    init(hex: String) {
        var s = hex.trimmingCharacters(in: .whitespacesAndNewlines)
        if s.hasPrefix("#") { s.removeFirst() }
        if s.count == 6 { s += "FF" }
        var v: UInt64 = 0
        Scanner(string: s).scanHexInt64(&v)
        let r = Double((v >> 24) & 0xFF) / 255.0
        let g = Double((v >> 16) & 0xFF) / 255.0
        let b = Double((v >> 8)  & 0xFF) / 255.0
        let a = Double(v & 0xFF) / 255.0
        self.init(.sRGB, red: r, green: g, blue: b, opacity: a)
    }
}

enum AppPalette {
    static let primary  = Color(hex: "#FF8866")
    static let secondary = Color(hex: "#7B9CFF")
    static let success  = Color(hex: "#5CC97E")
    static let warning  = Color(hex: "#FFC857")
    static let danger   = Color(hex: "#E45858")

    static let cardBgLight = Color(hex: "#FFFFFF")
    static let cardBgDark  = Color(hex: "#1C1C1E")
}

struct CardStyle: ViewModifier {
    func body(content: Content) -> some View {
        content
            .padding(16)
            .background(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(.thinMaterial)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .stroke(.white.opacity(0.08), lineWidth: 1)
            )
    }
}

extension View {
    func card() -> some View { modifier(CardStyle()) }
}
