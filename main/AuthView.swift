// AuthView.swift
// Sign-in / sign-up screen.

import SwiftUI

struct AuthView: View {
    @EnvironmentObject var state: AppState
    @EnvironmentObject var l10n: L10nStore

    enum Mode { case signIn, signUp }

    @State private var mode: Mode = .signIn
    @State private var username = ""
    @State private var displayName = ""
    @State private var password = ""
    @State private var errorText = ""
    @State private var isLoading = false

    var body: some View {
        ZStack {
            LinearGradient(colors: [AppPalette.primary.opacity(0.25), AppPalette.secondary.opacity(0.2)],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
                .ignoresSafeArea()

            VStack(spacing: 16) {
                Spacer()
                Text("🤝")
                    .font(.system(size: 70))
                Text(tr("app.name"))
                    .font(.largeTitle.bold())

                VStack(spacing: 12) {
                    if mode == .signUp {
                        TextField(tr("auth.displayName"), text: $displayName)
                            .textInputAutocapitalization(.words)
                            .padding(12)
                            .background(.thickMaterial, in: RoundedRectangle(cornerRadius: 12))
                    }
                    TextField(tr("auth.username"), text: $username)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .padding(12)
                        .background(.thickMaterial, in: RoundedRectangle(cornerRadius: 12))
                    if mode == .signUp {
                        Text(tr("auth.username.hint"))
                            .font(.caption).foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, 4)
                    }
                    SecureField(tr("auth.password"), text: $password)
                        .padding(12)
                        .background(.thickMaterial, in: RoundedRectangle(cornerRadius: 12))
                    if mode == .signUp {
                        Text(tr("auth.password.hint"))
                            .font(.caption).foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, 4)
                    }
                }
                .padding(.horizontal)

                if !errorText.isEmpty {
                    Text(errorText).font(.footnote).foregroundStyle(.red)
                }

                Button(action: submit) {
                    HStack {
                        if isLoading { ProgressView().tint(.white) }
                        Text(mode == .signIn ? tr("auth.signin.action") : tr("auth.signup.action"))
                            .font(.headline)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .background(LinearGradient(colors: [AppPalette.primary, AppPalette.secondary],
                                               startPoint: .leading, endPoint: .trailing))
                    .foregroundStyle(.white)
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
                .disabled(isLoading)
                .padding(.horizontal)

                Button(action: { withAnimation { mode = mode == .signIn ? .signUp : .signIn; errorText = "" } }) {
                    Text(mode == .signIn ? tr("auth.toggleToSignup") : tr("auth.toggleToSignin"))
                        .font(.subheadline)
                }
                Spacer()

                Picker("", selection: Binding(get: { l10n.language }, set: { l10n.set($0) })) {
                    ForEach(AppLanguage.allCases) { l in Text("\(l.flag) \(l.displayName)").tag(l) }
                }
                .pickerStyle(.segmented)
                .padding(.horizontal)
                .padding(.bottom, 8)
            }
            .padding(.vertical)
        }
    }

    private func submit() {
        errorText = ""
        let u = username.trimmingCharacters(in: .whitespacesAndNewlines)
        let dn = displayName.trimmingCharacters(in: .whitespacesAndNewlines)
        let p = password

        if u.isEmpty || p.isEmpty || (mode == .signUp && dn.isEmpty) {
            errorText = tr("auth.error.requiredFields"); return
        }
        if !UsernameValidator.isValid(u) {
            errorText = tr("auth.error.usernameFormat"); return
        }
        if p.count < 6 {
            errorText = tr("auth.error.passwordShort"); return
        }
        if mode == .signUp, dn.count > 30 {
            errorText = tr("auth.error.displayNameLong"); return
        }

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
                errorText = error.localizedDescription
                Haptics.error()
            }
            isLoading = false
        }
    }
}
