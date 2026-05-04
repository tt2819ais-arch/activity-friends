// OnboardingView.swift
// Four-step widget tutorial shown only once.

import SwiftUI

struct OnboardingStep: Identifiable {
    let id = UUID()
    let icon: String
    let titleKey: String
    let bodyKey: String
}

struct OnboardingView: View {
    @EnvironmentObject var l10n: L10nStore
    var onDone: () -> Void

    @State private var page = 0

    private let steps: [OnboardingStep] = [
        .init(icon: "hand.tap.fill",  titleKey: "onb.step1.title", bodyKey: "onb.step1.body"),
        .init(icon: "plus.app.fill",  titleKey: "onb.step2.title", bodyKey: "onb.step2.body"),
        .init(icon: "magnifyingglass",titleKey: "onb.step3.title", bodyKey: "onb.step3.body"),
        .init(icon: "square.grid.2x2.fill", titleKey: "onb.step4.title", bodyKey: "onb.step4.body")
    ]

    var body: some View {
        VStack(spacing: 0) {
            // Header
            HStack {
                Text("📱")
                Text(tr("onb.title"))
                    .font(.title2.bold())
                Spacer()
                Picker("", selection: Binding(get: { l10n.language }, set: { l10n.set($0) })) {
                    ForEach(AppLanguage.allCases) { l in Text("\(l.flag)").tag(l) }
                }
                .pickerStyle(.segmented)
                .frame(width: 110)
            }
            .padding()

            TabView(selection: $page) {
                ForEach(Array(steps.enumerated()), id: \.element.id) { idx, step in
                    StepView(step: step)
                        .tag(idx)
                        .padding(.horizontal)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .always))
            .indexViewStyle(.page(backgroundDisplayMode: .always))

            HStack {
                if page > 0 {
                    Button(tr("common.back")) { withAnimation { page -= 1 } }
                        .buttonStyle(.bordered)
                }
                Spacer()
                if page < steps.count - 1 {
                    Button(tr("common.next")) { withAnimation { page += 1 } }
                        .buttonStyle(.borderedProminent)
                }
            }
            .padding(.horizontal)

            // Always visible "Done" button
            Button(action: { Haptics.tap(); onDone() }) {
                Text(tr("common.done"))
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .background(
                        LinearGradient(colors: [AppPalette.primary, AppPalette.secondary],
                                       startPoint: .leading, endPoint: .trailing)
                    )
                    .foregroundStyle(.white)
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            }
            .padding()
        }
    }
}

private struct StepView: View {
    let step: OnboardingStep

    var body: some View {
        VStack(spacing: 18) {
            Spacer()
            ZStack {
                Circle()
                    .fill(LinearGradient(colors: [AppPalette.primary.opacity(0.5), AppPalette.secondary.opacity(0.4)],
                                         startPoint: .topLeading, endPoint: .bottomTrailing))
                    .frame(width: 180, height: 180)
                    .shadow(radius: 20)
                Image(systemName: step.icon)
                    .font(.system(size: 80, weight: .bold))
                    .foregroundStyle(.white)
            }
            .padding(.top, 40)

            Text(tr(step.titleKey))
                .font(.title.bold())
                .multilineTextAlignment(.center)
            Text(tr(step.bodyKey))
                .font(.body)
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
                .padding(.horizontal)
            Spacer()
        }
    }
}
