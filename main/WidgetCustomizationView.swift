// WidgetCustomizationView.swift
// Lets the user pick widget style/background/colors and the friend to display.

import SwiftUI
import WidgetKit

struct WidgetCustomizationView: View {
    @EnvironmentObject var state: AppState
    @State private var settings: WidgetSettings = SharedStorage.widgetSettings

    let presetTints: [String] = ["#FF8866", "#7B9CFF", "#5CC97E", "#FFC857", "#E45858", "#9B65E8", "#3CC9C9"]
    let presetBgs:   [String] = ["#FFE6D5", "#DDE6FF", "#D5F0DD", "#FFF5D0", "#F8DADA", "#E5D5F8", "#D5F2F2",
                                 "#1C1C1E", "#10101A"]

    var body: some View {
        Form {
            Section(tr("widget.preview")) {
                WidgetPreview(settings: settings,
                              me: SharedStorage.me, friend: SharedStorage.friend)
                    .frame(height: 170)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
            }

            Section(tr("widget.style")) {
                Picker("", selection: $settings.style) {
                    Text(tr("widget.style.calm")).tag(WidgetSettings.Style.calm)
                    Text(tr("widget.style.bright")).tag(WidgetSettings.Style.bright)
                    Text(tr("widget.style.minimal")).tag(WidgetSettings.Style.minimal)
                }
                .pickerStyle(.segmented)
            }

            Section(tr("widget.background")) {
                Picker("", selection: $settings.background) {
                    Text(tr("widget.bg.gradient")).tag(WidgetSettings.Background.gradient)
                    Text(tr("widget.bg.flat")).tag(WidgetSettings.Background.flat)
                    Text(tr("widget.bg.emojis")).tag(WidgetSettings.Background.emojis)
                    Text(tr("widget.bg.paper")).tag(WidgetSettings.Background.paper)
                }
                .pickerStyle(.segmented)
            }

            Section(tr("widget.tint")) {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack {
                        ForEach(presetTints, id: \.self) { hex in
                            ColorSwatch(hex: hex, isSelected: settings.tintHex == hex) {
                                settings.tintHex = hex
                            }
                        }
                    }
                }
            }
            Section(tr("widget.bgColor")) {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack {
                        ForEach(presetBgs, id: \.self) { hex in
                            ColorSwatch(hex: hex, isSelected: settings.bgHex == hex) {
                                settings.bgHex = hex
                            }
                        }
                    }
                }
            }

            Section(tr("widget.friend")) {
                Picker(tr("widget.friend"), selection: Binding(
                    get: { state.me?.widgetSelectedFriend ?? "" },
                    set: { newId in
                        let v: String? = newId.isEmpty ? nil : newId
                        Task { await state.selectFriendForWidget(uid: v) }
                    }
                )) {
                    Text(tr("widget.friend.none")).tag("")
                    ForEach(state.friends) { f in
                        Text("\(f.avatarEmoji) \(f.displayName)").tag(f.id)
                    }
                }
            }
        }
        .navigationTitle(tr("settings.widget.customize"))
        .onChange(of: settings) { _, newValue in
            SharedStorage.widgetSettings = newValue
            WidgetCenter.shared.reloadAllTimelines()
        }
    }
}

struct ColorSwatch: View {
    let hex: String
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: { Haptics.tap(); action() }) {
            Circle()
                .fill(Color(hex: hex))
                .frame(width: 30, height: 30)
                .overlay(Circle().stroke(isSelected ? .white : .clear, lineWidth: 2))
                .overlay(Circle().stroke(.gray.opacity(0.3), lineWidth: 1))
                .shadow(radius: isSelected ? 4 : 0)
        }
        .buttonStyle(.plain)
    }
}

// In-app preview of how the widget will look. Reuses the widget renderer.
struct WidgetPreview: View {
    let settings: WidgetSettings
    let me: MeSnapshot?
    let friend: FriendSnapshot?

    var body: some View {
        WidgetMediumContent(settings: settings, me: me, friend: friend)
            .frame(width: 320, height: 158)
            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
    }
}
