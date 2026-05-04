// Theme.swift
// Premium design system: rich palette, soft glass, big rounded type.
// No neon / cyberpunk: warm sunrise tones + deep navy for contrast.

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

// MARK: - Premium palette

enum AppPalette {
    // Warm sunrise primary scale.
    static let primary       = Color(hex: "#FF7B5A") // coral
    static let primaryDeep   = Color(hex: "#E15A3A") // burnt coral
    static let primarySoft   = Color(hex: "#FFD7C5") // peach mist

    // Cool accent (used sparingly, no neon).
    static let secondary     = Color(hex: "#5B6BD9") // royal indigo
    static let secondarySoft = Color(hex: "#D6DBFF")

    // Status.
    static let success  = Color(hex: "#3DB47A") // forest green
    static let warning  = Color(hex: "#F5B23E") // amber
    static let danger   = Color(hex: "#E45858")

    // Neutrals — warm cream, deep ink.
    static let ink        = Color(hex: "#1A1B25") // near-black with violet undertone
    static let inkSoft    = Color(hex: "#3B3D49")
    static let cream      = Color(hex: "#FFF8F1") // bg-light
    static let creamDeep  = Color(hex: "#F4ECDF")
    static let glassDark  = Color(hex: "#23232E")

    // Card backgrounds (legacy aliases).
    static let cardBgLight = Color(hex: "#FFFFFF")
    static let cardBgDark  = Color(hex: "#26262F")
}

// MARK: - Backgrounds

/// Premium scene background. Soft warm gradient + slow-moving blurred blobs.
struct PremiumBackground: View {
    @Environment(\.colorScheme) var colorScheme
    @State private var anim = false

    var body: some View {
        ZStack {
            // Base wash.
            LinearGradient(
                colors: colorScheme == .dark
                    ? [Color(hex: "#11121A"), Color(hex: "#1B1C28")]
                    : [Color(hex: "#FFF4E8"), Color(hex: "#FCEDDC")],
                startPoint: .top, endPoint: .bottom
            )
            .ignoresSafeArea()

            // Coral blob top-left.
            Circle()
                .fill(AppPalette.primary.opacity(colorScheme == .dark ? 0.25 : 0.45))
                .frame(width: 360, height: 360)
                .blur(radius: 90)
                .offset(x: anim ? -120 : -180, y: anim ? -240 : -260)

            // Indigo blob bottom-right.
            Circle()
                .fill(AppPalette.secondary.opacity(colorScheme == .dark ? 0.22 : 0.30))
                .frame(width: 320, height: 320)
                .blur(radius: 100)
                .offset(x: anim ? 160 : 200, y: anim ? 280 : 320)

            // Amber blob center.
            Circle()
                .fill(AppPalette.warning.opacity(colorScheme == .dark ? 0.18 : 0.28))
                .frame(width: 260, height: 260)
                .blur(radius: 90)
                .offset(x: anim ? -50 : 50, y: anim ? 60 : -40)
        }
        .onAppear {
            withAnimation(.easeInOut(duration: 8).repeatForever(autoreverses: true)) {
                anim.toggle()
            }
        }
        .allowsHitTesting(false)
    }
}

// MARK: - Cards / glass

struct CardStyle: ViewModifier {
    @Environment(\.colorScheme) var colorScheme
    var padding: CGFloat = 18
    var cornerRadius: CGFloat = 24

    func body(content: Content) -> some View {
        content
            .padding(padding)
            .background(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(.ultraThinMaterial)
            )
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .stroke(
                        LinearGradient(
                            colors: colorScheme == .dark
                                ? [.white.opacity(0.10), .white.opacity(0.02)]
                                : [.white.opacity(0.95), .white.opacity(0.30)],
                            startPoint: .topLeading, endPoint: .bottomTrailing
                        ),
                        lineWidth: 1
                    )
            )
            .shadow(color: AppPalette.ink.opacity(colorScheme == .dark ? 0.45 : 0.08),
                    radius: 18, x: 0, y: 10)
    }
}

extension View {
    func card(padding: CGFloat = 18, radius: CGFloat = 24) -> some View {
        modifier(CardStyle(padding: padding, cornerRadius: radius))
    }
}

// MARK: - Hero gradient text

struct HeroGradientText: View {
    let text: String
    var size: CGFloat = 40

    var body: some View {
        Text(text)
            .font(.system(size: size, weight: .heavy, design: .rounded))
            .foregroundStyle(
                LinearGradient(
                    colors: [AppPalette.primary, AppPalette.primaryDeep, AppPalette.warning],
                    startPoint: .topLeading, endPoint: .bottomTrailing
                )
            )
    }
}

// MARK: - Primary CTA

struct PrimaryCTAStyle: ButtonStyle {
    var fullWidth: Bool = true

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(.body, design: .rounded).weight(.semibold))
            .foregroundStyle(.white)
            .padding(.vertical, 14)
            .frame(maxWidth: fullWidth ? .infinity : nil)
            .padding(.horizontal, fullWidth ? 0 : 22)
            .background(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [AppPalette.primary, AppPalette.primaryDeep],
                            startPoint: .topLeading, endPoint: .bottomTrailing
                        )
                    )
            )
            .shadow(color: AppPalette.primary.opacity(0.45),
                    radius: configuration.isPressed ? 4 : 14,
                    x: 0, y: configuration.isPressed ? 3 : 8)
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.spring(response: 0.25, dampingFraction: 0.6), value: configuration.isPressed)
    }
}

extension ButtonStyle where Self == PrimaryCTAStyle {
    static var primaryCTA: PrimaryCTAStyle { PrimaryCTAStyle() }
}

// MARK: - Section heading

struct SectionHeading: View {
    let icon: String
    let title: String
    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: icon)
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(AppPalette.primary)
            Text(title)
                .font(.system(.subheadline, design: .rounded).weight(.bold))
                .foregroundStyle(AppPalette.inkSoft)
                .textCase(.uppercase)
                .tracking(1.2)
            Spacer()
        }
    }
}
