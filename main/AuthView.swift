// AuthView.swift
// Premium sign-in / sign-up. Big rounded type, gradient hero, animated mode swap.

import SwiftUI

struct AuthView: View {
    @EnvironmentObject var state: AppState
    @EnvironmentObject var l10n: L10nStore

    enum Mode: String { case signIn, signUp }

    @State private var mode: Mode = .signIn
    @State private var username = ""
    @State private var displayName = ""
    @State private var password = ""
    @State private var errorText = ""
    @State private var isLoading = false

    @FocusState private var focused: Field?
    enum Field { case username, displayName, password }

    var body: some View {
        ZStack {
            PremiumBackground()

            ScrollView {
                VStack(alignment: .leading, spacing: 28) {
                    Spacer(minLength: 40)
                    hero
                    formCard
                    if !errorText.isEmpty { errorBanner }
                    submitButton
                    modeToggle
                    Spacer(minLength: 28)
                    languagePicker
                }
                .padding(.horizontal, 22)
                .padding(.bottom, 24)
            }
            .scrollDismissesKeyboard(.interactively)
        }
    }

    // MARK: Hero

    private var hero: some View {
        VStack(alignment: .leading, spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [AppPalette.primary, AppPalette.primaryDeep],
                            startPoint: .topLeading, endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: 78, height: 78)
                    .shadow(color: AppPalette.primary.opacity(0.45), radius: 22, x: 0, y: 14)
                Text("🤝")
                    .font(.system(size: 42))
            }

            HeroGradientText(text: tr("app.name"), size: 44)

            Text(mode == .signIn ? tr("auth.subtitle.signin") : tr("auth.subtitle.signup"))
                .font(.system(.title3, design: .rounded).weight(.medium))
                .foregroundStyle(AppPalette.inkSoft)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    // MARK: Form card

    private var formCard: some View {
        VStack(spacing: 14) {
            if mode == .signUp {
                fieldRow(
                    icon: "person.text.rectangle.fill",
                    placeholder: tr("auth.displayName"),
                    text: $displayName,
                    secure: false,
                    autocap: .words,
                    focusValue: .displayName,
                    submitLabel: .next,
                    onSubmit: { focused = .username }
                )
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
            fieldRow(
                icon: "at",
                placeholder: tr("auth.username"),
                text: $username,
                secure: false,
                autocap: .never,
                focusValue: .username,
                submitLabel: .next,
                onSubmit: { focused = .password }
            )
            if mode == .signUp {
                hint(tr("auth.username.hint"))
            }
            fieldRow(
                icon: "lock.fill",
                placeholder: tr("auth.password"),
                text: $password,
                secure: true,
                autocap: .never,
                focusValue: .password,
                submitLabel: .go,
                onSubmit: submit
            )
            if mode == .signUp {
                hint(tr("auth.password.hint"))
            }
        }
        .card(padding: 20, radius: 26)
    }

    @ViewBuilder
    private func fieldRow(
        icon: String,
        placeholder: String,
        text: Binding<String>,
        secure: Bool,
        autocap: TextInputAutocapitalization,
        focusValue: Field,
        submitLabel: SubmitLabel,
        onSubmit: @escaping () -> Void
    ) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(AppPalette.primary)
                .frame(width: 22)
            Group {
                if secure {
                    SecureField(placeholder, text: text)
                        .textContentType(.password)
                } else {
                    TextField(placeholder, text: text)
                        .textInputAutocapitalization(autocap)
                        .autocorrectionDisabled()
                }
            }
            .focused($focused, equals: focusValue)
            .submitLabel(submitLabel)
            .onSubmit(onSubmit)
            .font(.system(.body, design: .rounded).weight(.medium))
        }
        .padding(.vertical, 12)
        .padding(.horizontal, 14)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(.white.opacity(0.55))
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .stroke(focused == focusValue
                                ? AppPalette.primary.opacity(0.6)
                                : .white.opacity(0.5),
                                lineWidth: 1.2)
                )
        )
    }

    private func hint(_ s: String) -> some View {
        HStack(spacing: 6) {
            Image(systemName: "info.circle.fill")
                .font(.caption2)
                .foregroundStyle(AppPalette.inkSoft.opacity(0.6))
            Text(s)
                .font(.caption)
                .foregroundStyle(AppPalette.inkSoft.opacity(0.85))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.leading, 6)
    }

    // MARK: Error banner

    private var errorBanner: some View {
        HStack(spacing: 10) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(.white)
            Text(errorText)
                .font(.system(.footnote, design: .rounded).weight(.semibold))
                .foregroundStyle(.white)
                .multilineTextAlignment(.leading)
            Spacer()
        }
        .padding(.vertical, 12).padding(.horizontal, 14)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(LinearGradient(colors: [AppPalette.danger, Color(hex: "#C04646")],
                                     startPoint: .topLeading, endPoint: .bottomTrailing))
        )
        .shadow(color: AppPalette.danger.opacity(0.35), radius: 12, x: 0, y: 6)
        .transition(.scale.combined(with: .opacity))
    }

    // MARK: Submit

    private var submitButton: some View {
        Button(action: submit) {
            HStack(spacing: 10) {
                if isLoading {
                    ProgressView().tint(.white).controlSize(.small)
                }
                Text(mode == .signIn ? tr("auth.signin.action") : tr("auth.signup.action"))
                Image(systemName: "arrow.right")
                    .font(.system(size: 14, weight: .heavy))
            }
        }
        .buttonStyle(.primaryCTA)
        .disabled(isLoading)
        .opacity(isLoading ? 0.7 : 1)
    }

    private var modeToggle: some View {
        HStack {
            Spacer()
            Button {
                Haptics.tap()
                withAnimation(.spring(response: 0.45, dampingFraction: 0.8)) {
                    mode = (mode == .signIn) ? .signUp : .signIn
                    errorText = ""
                }
            } label: {
                HStack(spacing: 6) {
                    Text(mode == .signIn ? tr("auth.toggleToSignup.lead") : tr("auth.toggleToSignin.lead"))
                        .foregroundStyle(AppPalette.inkSoft)
                    Text(mode == .signIn ? tr("auth.toggleToSignup.action") : tr("auth.toggleToSignin.action"))
                        .foregroundStyle(AppPalette.primary)
                        .fontWeight(.bold)
                }
                .font(.system(.subheadline, design: .rounded))
            }
            Spacer()
        }
    }

    private var languagePicker: some View {
        HStack {
            Spacer()
            ForEach(AppLanguage.allCases) { lang in
                Button {
                    Haptics.tap()
                    l10n.set(lang)
                } label: {
                    HStack(spacing: 6) {
                        Text(lang.flag)
                        Text(lang.displayName)
                    }
                    .font(.system(.footnote, design: .rounded).weight(.semibold))
                    .padding(.vertical, 8).padding(.horizontal, 14)
                    .background(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .fill(l10n.language == lang ? AppPalette.primary.opacity(0.15) : .white.opacity(0.4))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .stroke(l10n.language == lang ? AppPalette.primary : .white.opacity(0.5), lineWidth: 1)
                    )
                    .foregroundStyle(l10n.language == lang ? AppPalette.primaryDeep : AppPalette.inkSoft)
                }
                .buttonStyle(.pressable)
            }
            Spacer()
        }
    }

    // MARK: Submit logic

    private func submit() {
        errorText = ""
        let u = username.trimmingCharacters(in: .whitespacesAndNewlines)
        let dn = displayName.trimmingCharacters(in: .whitespacesAndNewlines)
        let p = password

        if u.isEmpty || p.isEmpty || (mode == .signUp && dn.isEmpty) {
            withAnimation { errorText = tr("auth.error.requiredFields") }; return
        }
        if !UsernameValidator.isValid(u) {
            withAnimation { errorText = tr("auth.error.usernameFormat") }; return
        }
        if p.count < 6 {
            withAnimation { errorText = tr("auth.error.passwordShort") }; return
        }
        if mode == .signUp, dn.count > 30 {
            withAnimation { errorText = tr("auth.error.displayNameLong") }; return
        }

        focused = nil
        isLoading = true
        Task {
            do {
                if mode == .signIn {
                    try await state.signIn(username: u, password: p)
                } else {
                    try await state.signUp(username: u, displayName: dn, password: p)
                }
                Haptics.success()
            } catch {
                withAnimation { errorText = error.localizedDescription }
                Haptics.error()
            }
            isLoading = false
        }
    }
}
