// SettingsView.swift
// Premium grouped settings. Each block is its own card, headers use
// monospace tracking + icon, picker rows show selected value clearly.

import SwiftUI

struct SettingsView: View {
    @EnvironmentObject var state: AppState
    @EnvironmentObject var l10n: L10nStore

    @State private var showSignOutConfirm = false

    private let timezones: [(id: String, label: String)] = [
        ("Europe/Moscow",       "🇷🇺 Москва (UTC+3)"),
        ("Europe/Kaliningrad",  "🇷🇺 Калининград (UTC+2)"),
        ("Asia/Yekaterinburg",  "🇷🇺 Екатеринбург (UTC+5)"),
        ("Asia/Novosibirsk",    "🇷🇺 Новосибирск (UTC+7)"),
        ("Asia/Vladivostok",    "🇷🇺 Владивосток (UTC+10)"),
        ("Europe/London",       "🇬🇧 London"),
        ("Europe/Berlin",       "🇩🇪 Berlin"),
        ("Europe/Paris",        "🇫🇷 Paris"),
        ("Asia/Dubai",          "🇦🇪 Dubai"),
        ("Asia/Tokyo",          "🇯🇵 Tokyo"),
        ("America/New_York",    "🇺🇸 New York"),
        ("America/Los_Angeles", "🇺🇸 Los Angeles")
    ]

    var body: some View {
        ZStack {
            PremiumBackground()
            ScrollView {
                VStack(spacing: 16) {
                    languageBlock
                    themeBlock
                    timezoneBlock
                    privacyBlock
                    widgetBlock
                    diagnosticsBlock
                    signOutBlock
                    aboutBlock
                    Color.clear.frame(height: 24)
                }
                .padding(.horizontal, 16)
                .padding(.top, 12)
            }
            .scrollContentBackground(.hidden)
        }
        .navigationTitle(tr("settings.title"))
        .navigationBarTitleDisplayMode(.large)
        .confirmationDialog(tr("settings.signOut.confirm"),
                            isPresented: $showSignOutConfirm,
                            titleVisibility: .visible) {
            Button(tr("settings.signOut"), role: .destructive) { state.signOut() }
            Button(tr("common.cancel"), role: .cancel) { }
        }
    }

    // MARK: Blocks

    private var languageBlock: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeading(icon: "globe", title: tr("settings.language"))
            Picker("", selection: Binding(
                get: { l10n.language },
                set: { lang in Task { await state.setLanguage(lang) } }
            )) {
                ForEach(AppLanguage.allCases) { l in
                    Text("\(l.flag) \(l.displayName)").tag(l)
                }
            }
            .pickerStyle(.segmented)
        }
        .card(padding: 16, radius: 22)
    }

    private var themeBlock: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeading(icon: "paintpalette.fill", title: tr("settings.theme"))
            Picker("", selection: Binding(
                get: { state.theme },
                set: { state.setTheme($0) }
            )) {
                ForEach(AppTheme.allCases) { t in Text(tr(t.titleKey)).tag(t) }
            }
            .pickerStyle(.segmented)
        }
        .card(padding: 16, radius: 22)
    }

    private var timezoneBlock: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeading(icon: "clock.fill", title: tr("settings.timezone"))
            Menu {
                Picker("", selection: Binding(
                    get: { state.me?.timezone ?? "Europe/Moscow" },
                    set: { id in Task { await state.setTimezone(id) } }
                )) {
                    ForEach(timezones, id: \.id) { tz in
                        Text(tz.label).tag(tz.id)
                    }
                }
            } label: {
                HStack {
                    Text(currentTimezoneLabel)
                        .font(.system(.body, design: .rounded).weight(.semibold))
                        .foregroundStyle(AppPalette.ink)
                    Spacer()
                    Image(systemName: "chevron.up.chevron.down")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(AppPalette.inkSoft.opacity(0.5))
                }
                .padding(.horizontal, 14).padding(.vertical, 12)
                .background(.white.opacity(0.55), in: RoundedRectangle(cornerRadius: 14))
            }
            .buttonStyle(.pressable)
        }
        .card(padding: 16, radius: 22)
    }

    private var currentTimezoneLabel: String {
        let id = state.me?.timezone ?? "Europe/Moscow"
        return timezones.first(where: { $0.id == id })?.label ?? id
    }

    private var privacyBlock: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeading(icon: "lock.shield.fill", title: tr("settings.privacy"))
            VStack(spacing: 0) {
                toggleRow(
                    icon: "location.fill",
                    title: tr("settings.privacy.shareLocation"),
                    isOn: Binding(
                        get: { state.me?.shareLocation ?? false },
                        set: { v in Task { await state.setShareLocation(v) } }
                    )
                )
                divider
                toggleRow(
                    icon: "figure.walk",
                    title: tr("settings.privacy.shareSteps"),
                    isOn: Binding(
                        get: { state.me?.shareSteps ?? true },
                        set: { v in Task { await state.setShareSteps(v) } }
                    )
                )
            }
        }
        .card(padding: 16, radius: 22)
    }

    private func toggleRow(icon: String, title: String, isOn: Binding<Bool>) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(.white)
                .frame(width: 28, height: 28)
                .background(
                    LinearGradient(colors: [AppPalette.primary, AppPalette.primaryDeep],
                                   startPoint: .topLeading, endPoint: .bottomTrailing),
                    in: RoundedRectangle(cornerRadius: 8)
                )
            Text(title)
                .font(.system(.body, design: .rounded).weight(.semibold))
                .foregroundStyle(AppPalette.ink)
            Spacer()
            Toggle("", isOn: isOn)
                .labelsHidden()
                .tint(AppPalette.primary)
        }
        .padding(.vertical, 8)
    }

    private var divider: some View {
        Rectangle()
            .fill(AppPalette.inkSoft.opacity(0.1))
            .frame(height: 1)
    }

    private var widgetBlock: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeading(icon: "rectangle.stack.fill", title: tr("settings.widget"))
            NavigationLink {
                WidgetCustomizationView()
            } label: {
                navRow(icon: "wand.and.stars",
                       title: tr("settings.widget.customize"),
                       gradient: [AppPalette.secondary, Color(hex: "#3D4DB0")])
            }
            .buttonStyle(.pressable)
        }
        .card(padding: 16, radius: 22)
    }

    private var diagnosticsBlock: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeading(icon: "stethoscope", title: "DIAGNOSTICS")
            NavigationLink {
                LogsView()
            } label: {
                navRow(icon: "doc.text.below.ecg",
                       title: tr("settings.logs"),
                       subtitle: tr("settings.logs.subtitle"),
                       gradient: [AppPalette.warning, AppPalette.primary])
            }
            .buttonStyle(.pressable)
        }
        .card(padding: 16, radius: 22)
    }

    private func navRow(icon: String, title: String, subtitle: String? = nil,
                        gradient: [Color]) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 16, weight: .bold))
                .foregroundStyle(.white)
                .frame(width: 36, height: 36)
                .background(
                    LinearGradient(colors: gradient,
                                   startPoint: .topLeading, endPoint: .bottomTrailing),
                    in: RoundedRectangle(cornerRadius: 10)
                )
                .shadow(color: gradient.first?.opacity(0.4) ?? .clear,
                        radius: 8, x: 0, y: 4)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(.body, design: .rounded).weight(.bold))
                    .foregroundStyle(AppPalette.ink)
                if let s = subtitle {
                    Text(s)
                        .font(.system(.caption, design: .rounded))
                        .foregroundStyle(AppPalette.inkSoft.opacity(0.7))
                }
            }
            Spacer()
            Image(systemName: "chevron.right")
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(AppPalette.inkSoft.opacity(0.5))
        }
        .padding(.vertical, 4)
    }

    private var signOutBlock: some View {
        Button(role: .destructive) {
            Haptics.warning()
            showSignOutConfirm = true
        } label: {
            HStack(spacing: 12) {
                Image(systemName: "rectangle.portrait.and.arrow.right")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: 36, height: 36)
                    .background(
                        LinearGradient(colors: [AppPalette.danger, Color(hex: "#B23636")],
                                       startPoint: .topLeading, endPoint: .bottomTrailing),
                        in: RoundedRectangle(cornerRadius: 10)
                    )
                Text(tr("settings.signOut"))
                    .font(.system(.body, design: .rounded).weight(.bold))
                    .foregroundStyle(AppPalette.danger)
                Spacer()
            }
            .card(padding: 14, radius: 20)
        }
        .buttonStyle(.pressable)
    }

    private var aboutBlock: some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionHeading(icon: "info.circle.fill", title: tr("settings.about"))
            HStack {
                Text("Activity Friends")
                    .font(.system(.subheadline, design: .rounded).weight(.bold))
                    .foregroundStyle(AppPalette.ink)
                Spacer()
                Text("v1.0")
                    .font(.system(.subheadline, design: .monospaced))
                    .foregroundStyle(AppPalette.inkSoft.opacity(0.7))
            }
        }
        .card(padding: 16, radius: 22)
    }
}
