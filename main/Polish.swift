// Polish.swift
// Reusable interactive modifiers (bounce, shimmer, press-scale, haptic-on-appear).

import SwiftUI

// MARK: - Press scale

/// Scales down on press for a tactile feel. Pairs well with .buttonStyle(.plain).
struct PressableScaleStyle: ButtonStyle {
    var scale: CGFloat = 0.94

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? scale : 1)
            .animation(.spring(response: 0.25, dampingFraction: 0.5), value: configuration.isPressed)
    }
}

extension ButtonStyle where Self == PressableScaleStyle {
    static var pressable: PressableScaleStyle { PressableScaleStyle() }
}

// MARK: - Shimmer (skeleton loader)

struct ShimmerModifier: ViewModifier {
    @State private var phase: CGFloat = -1

    func body(content: Content) -> some View {
        content
            .overlay(
                GeometryReader { geo in
                    LinearGradient(
                        colors: [.white.opacity(0), .white.opacity(0.4), .white.opacity(0)],
                        startPoint: .leading, endPoint: .trailing
                    )
                    .frame(width: geo.size.width * 0.6)
                    .offset(x: phase * geo.size.width * 1.6)
                    .blendMode(.overlay)
                }
            )
            .onAppear {
                withAnimation(.linear(duration: 1.4).repeatForever(autoreverses: false)) {
                    phase = 1
                }
            }
            .clipped()
    }
}

extension View {
    func shimmer() -> some View { modifier(ShimmerModifier()) }
}

// MARK: - Skeleton row

struct SkeletonRow: View {
    var body: some View {
        HStack(spacing: 12) {
            Circle().fill(.gray.opacity(0.2))
                .frame(width: 36, height: 36)
            VStack(alignment: .leading, spacing: 6) {
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(.gray.opacity(0.2))
                    .frame(width: 140, height: 12)
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(.gray.opacity(0.15))
                    .frame(width: 90, height: 10)
            }
            Spacer()
        }
        .padding(.vertical, 6)
        .shimmer()
    }
}

// MARK: - Pulse on appear

struct PulseOnAppearModifier: ViewModifier {
    @State private var on = false

    func body(content: Content) -> some View {
        content
            .scaleEffect(on ? 1.0 : 0.9)
            .opacity(on ? 1 : 0)
            .onAppear {
                withAnimation(.spring(response: 0.4, dampingFraction: 0.6)) {
                    on = true
                }
            }
    }
}

extension View {
    func popIn() -> some View { modifier(PulseOnAppearModifier()) }
}

// MARK: - Animated counter

/// Smoothly counts a number towards `value` over `duration`. Triggers haptic
/// on every full step.
struct AnimatedCounter: View, Animatable {
    var value: Double
    var format: (Int) -> String = { String($0) }

    var animatableData: Double {
        get { value }
        set { value = newValue }
    }

    var body: some View {
        Text(format(Int(value)))
            .contentTransition(.numericText(value: value))
    }
}
