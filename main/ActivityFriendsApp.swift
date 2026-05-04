// ActivityFriendsApp.swift
// App entry. Routes to onboarding -> auth -> main.

import SwiftUI
import FirebaseCore
#if canImport(UserNotifications)
import UserNotifications
#endif

@main
struct ActivityFriendsApp: App {
    @StateObject private var state = AppState.shared
    @StateObject private var l10n = L10nStore.shared

    init() {
        // Configure Firebase if GoogleService-Info.plist is bundled.
        // Without the plist, the app falls back to MockBackendService.
        if Bundle.main.path(forResource: "GoogleService-Info", ofType: "plist") != nil {
            FirebaseApp.configure()
        }
        // Ask notification permission on first launch (used for friend-nearby).
        #if canImport(UserNotifications)
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { _, _ in }
        #endif
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(state)
                .environmentObject(l10n)
                .preferredColorScheme(state.theme.colorScheme)
                .task {
                    await state.bootstrap()
                }
                .onChange(of: l10n.language) { _, newLang in
                    // Refresh motivation phrase when language changes (no app restart).
                    state.motivation = MotivationalPhrases.phrase(forSteps: state.stepsToday, language: newLang)
                }
        }
    }
}

struct RootView: View {
    @EnvironmentObject var state: AppState

    @State private var didShowOnboarding = SharedStorage.getBool(.didShowWidgetTutorial)

    var body: some View {
        Group {
            if !didShowOnboarding {
                OnboardingView(onDone: {
                    SharedStorage.setBool(true, for: .didShowWidgetTutorial)
                    withAnimation { didShowOnboarding = true }
                })
            } else if !state.isAuthenticated {
                AuthView()
            } else {
                MainTabView()
            }
        }
        .animation(.easeInOut(duration: 0.25), value: state.isAuthenticated)
        .animation(.easeInOut(duration: 0.25), value: didShowOnboarding)
    }
}

struct MainTabView: View {
    @EnvironmentObject var state: AppState

    var body: some View {
        HomeView()
            // Single root nav stack; Home owns navigation pushes.
    }
}
