// LocationManager.swift
// Periodically reports user location to backend (only if shareLocation is on).

import Foundation
import CoreLocation
import Combine

final class LocationManager: NSObject, ObservableObject, CLLocationManagerDelegate {
    static let shared = LocationManager()

    private let manager = CLLocationManager()

    @Published private(set) var lastCoordinate: CLLocationCoordinate2D?
    @Published private(set) var authStatus: CLAuthorizationStatus = .notDetermined

    /// Called whenever a new authoritative coordinate arrives. AppState wires this up.
    var onUpdate: ((GeoPoint) -> Void)?

    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyHundredMeters
        manager.distanceFilter = 50    // 50m per spec
        authStatus = manager.authorizationStatus
    }

    func requestWhenInUse() {
        manager.requestWhenInUseAuthorization()
    }

    func start() {
        manager.startUpdatingLocation()
    }

    func stop() {
        manager.stopUpdatingLocation()
    }

    // MARK: CLLocationManagerDelegate

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        authStatus = manager.authorizationStatus
        if authStatus == .authorizedWhenInUse || authStatus == .authorizedAlways {
            manager.startUpdatingLocation()
        }
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let loc = locations.last else { return }
        lastCoordinate = loc.coordinate
        let pt = GeoPoint(lat: loc.coordinate.latitude, lon: loc.coordinate.longitude, timestamp: Date())
        onUpdate?(pt)
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        // Silent ignore — geo is best effort.
    }
}
