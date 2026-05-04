// FriendsMapView.swift
// MapKit view of friends with shareLocation = true.

import SwiftUI
import MapKit

struct FriendsMapView: View {
    @EnvironmentObject var state: AppState
    @StateObject private var loc = LocationManager.shared
    @State private var walkingOnly = false
    @State private var position: MapCameraPosition = .automatic

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Toggle(tr("map.filter.walking"), isOn: $walkingOnly)
                    .toggleStyle(.button)
                    .controlSize(.small)
                Spacer()
                if loc.authStatus == .notDetermined {
                    Button {
                        loc.requestWhenInUse()
                    } label: {
                        Label(tr("map.permission.required"), systemImage: "location.fill")
                            .font(.caption)
                    }
                }
            }
            .padding(.horizontal)
            .padding(.vertical, 8)

            if !(state.me?.shareLocation ?? false) {
                bannerHint
            }

            Map(position: $position) {
                if let myLoc = state.me?.lastLocation {
                    Annotation("me", coordinate: myLoc.coordinate) {
                        ZStack {
                            Circle().fill(.blue).frame(width: 18, height: 18)
                            Circle().stroke(.white, lineWidth: 3).frame(width: 18, height: 18)
                        }
                    }
                }
                ForEach(visibleFriends) { f in
                    if let loc = f.lastLocation {
                        Annotation(f.displayName, coordinate: loc.coordinate) {
                            VStack(spacing: 0) {
                                Text(f.avatarEmoji).font(.system(size: 26))
                                Text(activityEmoji(for: f)).font(.caption)
                            }
                            .padding(6)
                            .background(.thinMaterial, in: Capsule())
                        }
                    }
                }
            }
            .mapStyle(.standard(elevation: .realistic))
        }
        .navigationTitle(tr("map.title"))
        .task {
            // Try to start location streaming if user has shareLocation on.
            if state.me?.shareLocation == true {
                loc.requestWhenInUse()
                loc.start()
            }
            // Fit camera to all annotations.
            recenter()
        }
    }

    private var bannerHint: some View {
        HStack {
            Image(systemName: "info.circle.fill").foregroundStyle(.orange)
            Text(tr("map.share.off")).font(.caption)
            Spacer()
        }
        .padding(8)
        .background(.orange.opacity(0.15))
    }

    private var visibleFriends: [AppUser] {
        let base = state.friends.filter { $0.shareLocation && $0.lastLocation != nil }
        return walkingOnly ? base.filter { $0.currentActivityId == "walking" } : base
    }

    private func activityEmoji(for f: AppUser) -> String {
        if f.currentActivityId.hasPrefix("custom_"),
           let c = f.customActivities.first(where: { $0.id == f.currentActivityId }) {
            return c.emoji
        }
        return Activities.emoji(for: f.currentActivityId)
    }

    private func recenter() {
        var coords: [CLLocationCoordinate2D] = []
        if let me = state.me?.lastLocation { coords.append(me.coordinate) }
        coords.append(contentsOf: visibleFriends.compactMap { $0.lastLocation?.coordinate })
        guard !coords.isEmpty else {
            position = .automatic
            return
        }
        let lats = coords.map(\.latitude)
        let lons = coords.map(\.longitude)
        let center = CLLocationCoordinate2D(latitude: (lats.min()! + lats.max()!) / 2,
                                            longitude: (lons.min()! + lons.max()!) / 2)
        let span = MKCoordinateSpan(latitudeDelta: max(0.02, lats.max()! - lats.min()! + 0.01),
                                    longitudeDelta: max(0.02, lons.max()! - lons.min()! + 0.01))
        position = .region(MKCoordinateRegion(center: center, span: span))
    }
}
