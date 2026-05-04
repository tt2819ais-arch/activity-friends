// Confetti.swift
// Lightweight confetti / particle burst built with TimelineView + Canvas.
// Used when the user hits step milestones or extends a streak.

import SwiftUI

struct ConfettiView: View {
    /// 0...1: when 1 the particles are at their final position. Drives a single
    /// burst — bind to a state value that flips 0 -> 1 to play.
    @Binding var trigger: Int

    /// Particles are pre-randomised per-burst for performance.
    @State private var particles: [Particle] = []
    private let palette: [Color] = [
        Color(hex: "#FF8866"),
        Color(hex: "#7B9CFF"),
        Color(hex: "#FFC857"),
        Color(hex: "#5CC97E"),
        Color(hex: "#E45858"),
        Color(hex: "#9B65E8")
    ]

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0/60.0)) { tl in
            let now = tl.date.timeIntervalSinceReferenceDate
            Canvas { ctx, size in
                for p in particles {
                    let t = max(0, min(1, (now - p.start) / p.duration))
                    if t >= 1 { continue }
                    // Eased downward with horizontal drift.
                    let easeOut = 1 - pow(1 - t, 2)
                    let x = p.x0 + (p.vx * t * size.width)
                    let y = p.y0 + (p.vy * easeOut * size.height) + 0.5 * 9.81 * 100 * t * t
                    let rotation = Angle.degrees(p.spin * 360 * t)
                    var transform = CGAffineTransform.identity
                    transform = transform.translatedBy(x: x, y: y)
                    transform = transform.rotated(by: rotation.radians)

                    let rect = CGRect(x: -p.size/2, y: -p.size/2,
                                      width: p.size, height: p.size * 0.4)
                    ctx.transform = transform
                    ctx.fill(Path(rect), with: .color(p.color.opacity(1 - t)))
                    ctx.transform = .identity
                }
            }
            .allowsHitTesting(false)
        }
        .onChange(of: trigger) { _, _ in burst() }
    }

    private func burst() {
        let count = 80
        let now = Date().timeIntervalSinceReferenceDate
        particles = (0..<count).map { i in
            Particle(
                x0: CGFloat.random(in: 0...1) * 360,
                y0: -20,
                vx: CGFloat.random(in: -0.4...0.4),
                vy: CGFloat.random(in: 0.4...0.9),
                spin: Double.random(in: -3...3),
                size: CGFloat.random(in: 6...12),
                color: palette[i % palette.count],
                start: now + Double.random(in: 0...0.3),
                duration: Double.random(in: 1.4...2.4)
            )
        }
    }

    private struct Particle: Identifiable {
        let id = UUID()
        let x0, y0: CGFloat
        let vx, vy: CGFloat
        let spin: Double
        let size: CGFloat
        let color: Color
        let start: TimeInterval
        let duration: TimeInterval
    }
}

// MARK: - Reaction floating overlay

/// One-shot floating emoji that drifts up and fades. Used after sending a reaction.
struct FloatingEmojiView: View {
    let emoji: String
    @State private var offset: CGFloat = 0
    @State private var opacity: Double = 1

    var body: some View {
        Text(emoji)
            .font(.system(size: 60))
            .opacity(opacity)
            .offset(y: offset)
            .onAppear {
                withAnimation(.easeOut(duration: 1.2)) {
                    offset = -120
                    opacity = 0
                }
            }
    }
}
