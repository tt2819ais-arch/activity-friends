// SettingsView.swift
// All settings: language, timezone, theme, privacy, widget customization, sign out.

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
        Form {
            Section(tr("settings.language")) {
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

            Section(tr("settings.theme")) {
                Picker("", selection: Binding(
                    get: { state.theme },
                    set: { state.setTheme($0) }
                )) {
                    ForEach(AppTheme.allCases) { t in Text(tr(t.titleKey)).tag(t) }
                }
                .pickerStyle(.segmented)
            }

            Section(tr("settings.timezone")) {
                Picker(tr("settings.timezone"), selection: Binding(
                    get: { state.me?.timezone ?? "Europe/Moscow" },
                    set: { id in Task { await state.setTimezone(id) } }
                )) {
                    ForEach(timezones, id: \.id) { tz in
                        Text(tz.label).tag(tz.id)
                    }
                }
            }

            Section(tr("settings.privacy")) {
                Toggle(tr("settings.privacy.shareLocation"), isOn: Binding(
                    get: { state.me?.shareLocation ?? false },
                    set: { v in Task { await state.setShareLocation(v) } }
                ))
                Toggle(tr("settings.privacy.shareSteps"), isOn: Binding(
                    get: { state.me?.shareSteps ?? true },
                    set: { v in Task { await state.setShareSteps(v) } }
                ))
            }

            Section(tr("settings.widget")) {
                NavigationLink(destination: WidgetCustomizationView()) {
                    Label(tr("settings.widget.customize"), systemImage: "rectangle.stack.fill")
                }
            }

            Section {
                Button(role: .destructive) {
                    showSignOutConfirm = true
                } label: {
                    Label(tr("settings.signOut"), systemImage: "rectangle.portrait.and.arrow.right")
                }
            }

            Section {
                HStack {
                    Text(tr("settings.about"))
                    Spacer()
                    Text("Activity Friends v1.0").foregroundStyle(.secondary)
                }
            }
        }
        .navigationTitle(tr("settings.title"))
        .confirmationDialog(tr("settings.signOut.confirm"),
                            isPresented: $showSignOutConfirm,
                            titleVisibility: .visible) {
            Button(tr("settings.signOut"), role: .destructive) { state.signOut() }
            Button(tr("common.cancel"), role: .cancel) { }
        }
    }
}
