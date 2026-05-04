// FriendsMapView.swift
// Friends-on-a-map view. Defaults to a custom OpenStreetMap-tile renderer
// (see TileMap.swift); user can switch to Apple Maps from the floating
// controls if they prefer.

import SwiftUI
import MapKit
import CoreLocation

enum MapBackend: String, CaseIterable, Identifiable {
    case custom, apple
    var id: String { rawValue }
    var label: String {
        switch self {
        case .custom: return "OSM"
        case .apple:  return "Apple"
        }
    }
}

struct FriendsMapView: View {
    @EnvironmentObject var state: AppState
    @StateObject private var loc = LocationManager.shared
    @State private var walkingOnly = false
    @State private var backend: MapBackend = .custom
    @State private var selected: AppUser?
    @State private var applePosition: MapCameraPosition = .automatic

    var body: some View {
        ZStack(alignment: .top) {
            mapBody
                .ignoresSafeArea(edges: .bottom)
            controlBar
                .padding(.horizontal, 12)
                .padding(.top, 8)
            if !(state.me?.shareLocation ?? false) {
                shareOffBanner
                    .frame(maxHeight: .infinity, alignment: .bottom)
                    .padding(.bottom, 12)
                    .padding(.horizontal, 12)
            }
        }
        .navigationTitle(tr("map.title"))
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $selected) { f in friendCard(f) }
        .task {
            Log.info("map", "Map opened (\(backend.label))")
            if state.me?.shareLocation == true {
                loc.requestWhenInUse()
                loc.start()
            }
        }
    }

    // MARK: subviews

    @ViewBuilder
    private var mapBody: some View {
        switch backend {
        case .custom:
            customMap
        case .apple:
            appleMap
        }
    }

    private var customMap: some View {
        TileMapView(
            pins: pins,
            initialCenter: initialCenter,
            initialZoom: initialZoom,
            onTapPin: { pin in
                if case .friend = pin.kind, let f = state.friends.first(where: { $0.id == pin.id }) {
                    Haptics.tap()
                    selected = f
                }
            }
        )
    }

    private var appleMap: some View {
        Map(position: $applePosition) {
            if let myLoc = state.me?.lastLocation {
                Annotation("me", coordinate: myLoc.coordinate) {
                    ZStack {
                        Circle().fill(AppPalette.secondary).frame(width: 18, height: 18)
                        Circle().stroke(.white, lineWidth: 3).frame(width: 18, height: 18)
                    }
                }
            }
            ForEach(visibleFriends) { f in
                if let l = f.lastLocation {
                    Annotation(f.displayName, coordinate: l.coordinate) {
                        Button {
                            Haptics.tap()
                            selected = f
                        } label: {
                            VStack(spacing: 2) {
                                Text(f.avatarEmoji).font(.system(size: 24))
                                Text(activityEmoji(for: f)).font(.caption)
                            }
                            .padding(6)
                            .background(.thinMaterial, in: Capsule())
                        }
                    }
                }
            }
        }
        .mapStyle(.standard(pointsOfInterest: .excludingAll))
        .onAppear { recenterApple() }
    }

    private var controlBar: some View {
        HStack(spacing: 8) {
            // Backend toggle
            HStack(spacing: 0) {
                ForEach(MapBackend.allCases) { b in
                    Button {
                        Haptics.tap()
                        withAnimation(.easeInOut(duration: 0.2)) { backend = b }
                        Log.info("map", "Switched backend → \(b.label)")
                    } label: {
                        Text(b.label)
                            .font(.system(.caption, design: .monospaced).weight(.bold))
                            .foregroundStyle(backend == b ? .white : AppPalette.ink)
                            .padding(.vertical, 7)
                            .frame(width: 56)
                            .background(
                                Capsule().fill(backend == b ? AppPalette.primary : Color.clear)
                            )
                    }
                }
            }
            .padding(2)
            .background(.ultraThinMaterial, in: Capsule())

            // Walking-only filter
            Button {
                Haptics.tap()
                withAnimation(.easeInOut(duration: 0.2)) { walkingOnly.toggle() }
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: walkingOnly ? "figure.walk.circle.fill" : "figure.walk")
                        .font(.system(size: 13, weight: .bold))
                    Text(tr("map.filter.walking"))
                        .font(.system(.caption, design: .rounded).weight(.bold))
                }
                .foregroundStyle(walkingOnly ? .white : AppPalette.ink)
                .padding(.horizontal, 12).padding(.vertical, 8)
                .background(
                    Capsule().fill(walkingOnly ? AppPalette.success : Color.clear)
                )
            }
            .background(.ultraThinMaterial, in: Capsule())

            Spacer()

            if loc.authStatus == .notDetermined {
                Button {
                    Haptics.tap()
                    loc.requestWhenInUse()
                } label: {
                    Image(systemName: "location.fill")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(.white)
                        .padding(8)
                        .background(Circle().fill(AppPalette.secondary))
                }
            }
        }
    }

    private var shareOffBanner: some View {
        HStack(spacing: 8) {
            Image(systemName: "info.circle.fill")
                .foregroundStyle(.white)
            Text(tr("map.share.off"))
                .font(.system(.footnote, design: .rounded).weight(.semibold))
                .foregroundStyle(.white)
        }
        .padding(.horizontal, 14).padding(.vertical, 10)
        .background(
            Capsule().fill(LinearGradient(colors: [AppPalette.warning, AppPalette.primary],
                                          startPoint: .leading, endPoint: .trailing))
        )
        .shadow(color: AppPalette.warning.opacity(0.4), radius: 12, x: 0, y: 6)
    }

    // MARK: friend sheet

    private func friendCard(_ f: AppUser) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 12) {
                Text(f.avatarEmoji).font(.system(size: 44))
                VStack(alignment: .leading, spacing: 2) {
                    Text(f.displayName)
                        .font(.system(.title3, design: .rounded).weight(.bold))
                    Text("@\(f.username)")
                        .font(.system(.subheadline, design: .monospaced))
                        .foregroundStyle(AppPalette.inkSoft.opacity(0.7))
                }
                Spacer()
            }

            HStack(spacing: 8) {
                Text(activityEmoji(for: f)).font(.system(size: 22))
                Text(activityName(for: f))
                    .font(.system(.body, design: .rounded).weight(.semibold))
                    .foregroundStyle(AppPalette.ink)
            }
            .padding(.horizontal, 12).padding(.vertical, 10)
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 14))

            if f.shareSteps {
                HStack {
                    Image(systemName: "figure.walk")
                        .foregroundStyle(AppPalette.success)
                    Text("\(f.stepsToday)")
                        .font(.system(.title2, design: .monospaced).weight(.bold))
                    Text(tr("home.steps"))
                        .font(.system(.subheadline, design: .rounded))
                        .foregroundStyle(AppPalette.inkSoft)
                    Spacer()
                }
            }
            Spacer()
        }
        .padding(20)
        .presentationDetents([.fraction(0.35), .medium])
        .presentationBackground(.thinMaterial)
    }

    // MARK: helpers

    private var visibleFriends: [AppUser] {
        let base = state.friends.filter { $0.shareLocation && $0.lastLocation != nil }
        return walkingOnly ? base.filter { $0.currentActivityId == "walking" } : base
    }

    private var pins: [MapPin] {
        var out: [MapPin] = []
        if let me = state.me, let l = me.lastLocation {
            out.append(MapPin(id: "_me", coord: l.coordinate, kind: .me))
        }
        for f in visibleFriends {
            guard let l = f.lastLocation else { continue }
            out.append(MapPin(id: f.id, coord: l.coordinate,
                              kind: .friend(displayName: f.displayName,
                                            avatarEmoji: f.avatarEmoji,
                                            activityEmoji: activityEmoji(for: f))))
        }
        return out
    }

    private var initialCenter: CLLocationCoordinate2D {
        if let my = state.me?.lastLocation { return my.coordinate }
        if let f = visibleFriends.first?.lastLocation { return f.coordinate }
        return CLLocationCoordinate2D(latitude: 55.7558, longitude: 37.6173) // Moscow fallback
    }

    private var initialZoom: Double {
        let coords: [CLLocationCoordinate2D] = pins.map(\.coord)
        if coords.count <= 1 { return 13 }
        return WebMercator.boundingZoom(coords: coords, screen: CGSize(width: 380, height: 700))?.zoom ?? 11
    }

    private func recenterApple() {
        var coords: [CLLocationCoordinate2D] = []
        if let me = state.me?.lastLocation { coords.append(me.coordinate) }
        coords.append(contentsOf: visibleFriends.compactMap { $0.lastLocation?.coordinate })
        guard !coords.isEmpty else { applePosition = .automatic; return }
        let lats = coords.map(\.latitude)
        let lons = coords.map(\.longitude)
        let center = CLLocationCoordinate2D(latitude: (lats.min()! + lats.max()!) / 2,
                                            longitude: (lons.min()! + lons.max()!) / 2)
        let span = MKCoordinateSpan(latitudeDelta: max(0.02, lats.max()! - lats.min()! + 0.01),
                                    longitudeDelta: max(0.02, lons.max()! - lons.min()! + 0.01))
        applePosition = .region(MKCoordinateRegion(center: center, span: span))
    }

    private func activityEmoji(for f: AppUser) -> String {
        if f.currentActivityId.hasPrefix("custom_"),
           let c = f.customActivities.first(where: { $0.id == f.currentActivityId }) {
            return c.emoji
        }
        return Activities.emoji(for: f.currentActivityId)
    }

    private func activityName(for f: AppUser) -> String {
        if f.currentActivityId.hasPrefix("custom_"),
           let c = f.customActivities.first(where: { $0.id == f.currentActivityId }) {
            return c.name
        }
        return Activities.name(for: f.currentActivityId)
    }
}
