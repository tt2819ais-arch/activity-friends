# Activity Friends

iOS app + home-screen widget — share your current activity ("Sleeping", "Walking", "Toilet" 🚽💩, "At the gym", …), step count, mood and live location with friends, and see what they're up to in real time.

Built with **SwiftUI**, **WidgetKit**, **HealthKit**, **MapKit**, **Swift Charts**, **Live Activities** (Dynamic Island).

> **Source layout (per the spec):** all Swift code for both the **app** and the **widget extension** lives in the single flat folder [`main/`](main). The two Xcode targets are generated from [`project.yml`](project.yml) by **XcodeGen**.

---

## What's inside

### Spec-compliant
- ✅ Onboarding (4-step widget tutorial, dismiss via "Готово") — shown once, then `didShowWidgetTutorial` flag set.
- ✅ Username/password sign-up & sign-in, unique-username check, displayName up to 30 chars.
- ✅ Home: greeting, today's steps (HealthKit), 15+ motivational phrases bucketed by step count, horizontal activity selector (10 built-ins), mood selector, friend/map/requests buttons.
- ✅ Friend system: search by username, send/accept/decline/cancel requests, list of friends, profile screen.
- ✅ Friend profile: current activity, last seen, optional location mini-map, **week-of-steps Swift Chart**, today's history, "follow on widget".
- ✅ Friends Map (MapKit) — only friends with `shareLocation = true`, "walking only" filter, my own pin in blue.
- ✅ Settings: language (`ru`/`en`), 12 timezones, theme (system/light/dark), privacy toggles, widget customization, sign-out.
- ✅ Widget (`small` + `medium`): two blocks "Я" / "Мой друг" with emoji + activity name + steps for walking; "🚽💩" for toilet; mini-location for friend; "Choose a friend in the app" placeholder.
- ✅ Widget customization: 3 styles (calm / bright / minimal), 4 backgrounds (gradient / flat / emoji-shower / paper), 7 tint colors, 9 background colors, friend-on-widget picker.
- ✅ App Group `group.com.activityfriends.shared` for app↔widget data sharing.
- ✅ HealthKit step count with timezone-aware day boundary; graceful fallback if unauthorized.
- ✅ Localization `ru`/`en` with hot-swap (no app restart).
- ✅ Animations, haptics, pull-to-refresh.
- ✅ Offline-friendly: all data persists in App Group UserDefaults, widget always has last known data.
- ✅ Code in flat `main/` directory.

### Extra features added
- 🔥 **Streaks** — counts consecutive days you crossed 3000 steps, displayed everywhere.
- 🏆 **Friend list shows steps + last activity time** — quick at-a-glance leaderboard.
- 💬 **Reactions** to a friend's current activity (👍 🔥 ❤️ 😂 👏 😮 🤝) — saved with timestamp, shown on home screen.
- 📊 **Weekly steps chart** (Swift Charts bar chart) on every friend's profile.
- 🎯 **Custom activities** — add your own `(emoji, name)` pair right from home; works in widget too.
- 📍 **"Friend nearby walking" smart notification** — when both share location and a walking friend is closer than 500m, a local notification fires.
- 🌗 **Mood tracker** with 7 emoji moods — visible next to your activity and on friends' profiles.
- 🏝️ **Live Activity / Dynamic Island** for your current activity (iOS 16.2+).
- 🌱 **Three pre-seeded demo friends** (`demo_dasha`, `demo_misha`, `demo_kostya` — password `demo`) so the app isn't empty on first launch.

---

## Build status

CI builds an **unsigned `.ipa`** on every push to `main`/`master` via [GitHub Actions](.github/workflows/build.yml) using a `macos-14` runner with the latest Xcode.

Download the artifact:
1. Open the [Actions tab](../../actions).
2. Click the most recent successful run.
3. Scroll to **Artifacts** → download `ActivityFriends-unsigned-ipa.zip`.
4. Inside is `ActivityFriends.ipa`.

### How to install the unsigned `.ipa`

The build is **unsigned** — Apple won't let you install it directly without re-signing. Pick one:

| Tool | Mac/Win? | Account needed | Lifetime |
| --- | --- | --- | --- |
| **AltStore** | macOS / Windows | Free Apple ID | 7 days, then re-sign |
| **Sideloadly** | macOS / Windows | Free Apple ID | 7 days, then re-sign |
| **TrollStore** | iOS-side install | Compatible iOS only | Permanent |
| Jailbroken device + AppSync | — | — | Permanent |

If you have a paid **Apple Developer** account ($99/yr), open the project in Xcode after running `xcodegen generate` and let Xcode handle automatic signing — then `Product → Archive → Distribute → Development` produces a signed `.ipa`.

---

## Local build (macOS + Xcode)

```bash
# Once
brew install xcodegen

# Generate the .xcodeproj
xcodegen generate

# Open in Xcode
open ActivityFriends.xcodeproj
```

Then `⌘R` to run on the simulator. Min iOS = **17.0** (uses new Map APIs).

To build an unsigned `.ipa` locally exactly like CI:

```bash
xcodebuild \
  -project ActivityFriends.xcodeproj \
  -scheme ActivityFriends \
  -configuration Release \
  -destination 'generic/platform=iOS' \
  -archivePath build/ActivityFriends.xcarchive \
  CODE_SIGNING_ALLOWED=NO CODE_SIGN_IDENTITY="" CODE_SIGNING_REQUIRED=NO \
  archive

mkdir -p build/Payload
cp -R build/ActivityFriends.xcarchive/Products/Applications/ActivityFriends.app build/Payload/
( cd build && zip -qry ActivityFriends.ipa Payload )
```

---

## Backend

Two backends ship inside the app, and the right one is picked at startup:

1. **Firebase** (`FirebaseBackendService` in [`main/FirebaseBackendService.swift`](main/FirebaseBackendService.swift))
   uses Firebase Auth + Firestore with `addSnapshotListener` for real-time updates.
   Activated automatically when `main/Resources/GoogleService-Info.plist` is bundled.
   This repo already includes that plist for project `qwertywq-b2b4c`, so you get
   real auth, real shared state across devices, and live friend updates out of the box.

2. **MockBackendService** (in [`main/BackendService.swift`](main/BackendService.swift))
   keeps a JSON-encoded "database" inside App Group `UserDefaults` and simulates
   real-time updates locally. Used as a fallback if Firebase is not configured —
   handy for quick offline demos. Pre-seeded with three demo friends
   (`demo_dasha`, `demo_misha`, `demo_kostya`, password `demo`).

The Firestore schema matches the JSON shape from the original spec — `users/{uid}`
documents with `friendsList`, `pendingReceived`, etc. Friend requests live in
`friendRequests/{id}`, reactions in `reactions/{id}`, history under
`users/{uid}/history`, daily steps under `users/{uid}/dailySteps`. All queries
use single-field filters so no composite index is required.

---

## Capabilities note

`main/Resources/App.entitlements` and `main/Resources/Widget.entitlements` declare the **App Group** `group.com.activityfriends.shared`. To use HealthKit, Push Notifications, or to deploy to a real device, you'll need the corresponding entitlements provisioned by your Apple Developer account. The unsigned CI build still produces a valid `.ipa` — re-signing tools (AltStore, Sideloadly) handle stripping/replacing entitlements as needed.

---

## License

MIT.
