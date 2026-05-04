// TileMap.swift
// A small but complete OpenStreetMap-tile based map view, written from
// scratch in SwiftUI. We use it instead of MapKit so styling, theming and
// marker layout are 100% under our control.
//
// What it does:
//  • Loads 256×256 PNG tiles from tile.openstreetmap.org via URLSession.
//  • In-memory NSCache + on-disk cache inside the app group.
//  • Pan (drag) + pinch zoom + double-tap zoom.
//  • Web-Mercator coordinate conversion.
//  • Renders custom marker views over the tile grid.
//
// All tile traffic respects the OSM tile-usage policy:
//  • A unique User-Agent string (com.activityfriends.app).
//  • Tiles cached on disk so we don't re-fetch on every render.
//
// Markers are passed in by the caller as `[MapPin]` and laid out in a
// ZStack with offsets calculated from the current pan/zoom transform.

import SwiftUI
import Combine
import CoreLocation

// MARK: - Coordinate math (Web Mercator)

enum WebMercator {
    /// Convert lat/lon → world pixel coordinate at a given zoom.
    /// Tile size = 256px. World size at zoom z = 256 * 2^z.
    static func point(lat: Double, lon: Double, zoom: Double) -> CGPoint {
        let n = pow(2.0, zoom)
        let x = (lon + 180.0) / 360.0 * n * 256.0
        let latRad = lat * .pi / 180.0
        let y = (1.0 - log(tan(latRad) + 1.0 / cos(latRad)) / .pi) / 2.0 * n * 256.0
        return CGPoint(x: x, y: y)
    }

    /// Bounding box covering all coordinates with margin.
    static func boundingZoom(coords: [CLLocationCoordinate2D],
                             screen: CGSize,
                             padding: Double = 64) -> (center: CLLocationCoordinate2D, zoom: Double)? {
        guard let first = coords.first else { return nil }
        if coords.count == 1 { return (first, 14) }
        let minLat = coords.map(\.latitude).min()!
        let maxLat = coords.map(\.latitude).max()!
        let minLon = coords.map(\.longitude).min()!
        let maxLon = coords.map(\.longitude).max()!
        let center = CLLocationCoordinate2D(latitude: (minLat+maxLat)/2,
                                            longitude: (minLon+maxLon)/2)

        // Iteratively pick the largest zoom that still fits.
        for z in stride(from: 18.0, through: 2.0, by: -0.5) {
            let p1 = point(lat: minLat, lon: minLon, zoom: z)
            let p2 = point(lat: maxLat, lon: maxLon, zoom: z)
            if abs(p1.x - p2.x) + 2*padding < screen.width &&
               abs(p1.y - p2.y) + 2*padding < screen.height {
                return (center, z)
            }
        }
        return (center, 2)
    }
}

// MARK: - Tile loader

final class TileLoader {
    static let shared = TileLoader()
    private let memCache = NSCache<NSString, UIImage>()
    private let diskDir: URL?
    private let session: URLSession
    private var inflight: [String: Task<UIImage?, Never>] = [:]

    init() {
        memCache.countLimit = 256
        let fm = FileManager.default
        if let dir = fm.containerURL(forSecurityApplicationGroupIdentifier: SharedStorage.appGroupId) {
            diskDir = dir.appendingPathComponent("tiles", isDirectory: true)
        } else if let dir = fm.urls(for: .cachesDirectory, in: .userDomainMask).first {
            diskDir = dir.appendingPathComponent("tiles", isDirectory: true)
        } else {
            diskDir = nil
        }
        if let d = diskDir { try? fm.createDirectory(at: d, withIntermediateDirectories: true) }

        let cfg = URLSessionConfiguration.default
        cfg.httpAdditionalHeaders = [
            "User-Agent": "ActivityFriends/1.0 (com.activityfriends.app)"
        ]
        cfg.timeoutIntervalForRequest = 20
        session = URLSession(configuration: cfg)
    }

    func tile(z: Int, x: Int, y: Int) async -> UIImage? {
        let key = "\(z)_\(x)_\(y)" as NSString
        if let mem = memCache.object(forKey: key) { return mem }
        if let disk = diskImage(for: key as String) {
            memCache.setObject(disk, forKey: key)
            return disk
        }
        if let existing = inflight[key as String] {
            return await existing.value
        }
        let task = Task<UIImage?, Never> { [weak self] in
            guard let self = self else { return nil }
            // Distribute across a/b/c sub-domains for parallelism.
            let sub = ["a","b","c"][(x &+ y) % 3]
            let url = URL(string: "https://\(sub).tile.openstreetmap.org/\(z)/\(x)/\(y).png")!
            do {
                let (data, resp) = try await session.data(from: url)
                guard let http = resp as? HTTPURLResponse, http.statusCode == 200,
                      let img = UIImage(data: data) else { return nil }
                self.memCache.setObject(img, forKey: key)
                self.writeDisk(name: key as String, data: data)
                return img
            } catch {
                return nil
            }
        }
        inflight[key as String] = task
        let result = await task.value
        inflight.removeValue(forKey: key as String)
        return result
    }

    private func diskImage(for name: String) -> UIImage? {
        guard let dir = diskDir else { return nil }
        let url = dir.appendingPathComponent(name + ".png")
        guard let data = try? Data(contentsOf: url) else { return nil }
        return UIImage(data: data)
    }

    private func writeDisk(name: String, data: Data) {
        guard let dir = diskDir else { return }
        let url = dir.appendingPathComponent(name + ".png")
        try? data.write(to: url, options: .atomic)
    }
}

// MARK: - Marker model

struct MapPin: Identifiable {
    let id: String
    let coord: CLLocationCoordinate2D
    let kind: Kind

    enum Kind {
        case me
        case friend(displayName: String, avatarEmoji: String, activityEmoji: String)
    }
}

// MARK: - The view

struct TileMapView: View {
    let pins: [MapPin]
    var initialCenter: CLLocationCoordinate2D
    var initialZoom: Double = 11
    var onTapPin: ((MapPin) -> Void)? = nil

    @State private var center: CLLocationCoordinate2D
    @State private var zoom: Double
    @State private var dragOffset: CGSize = .zero
    @State private var pinchScale: CGFloat = 1.0
    @State private var canvasSize: CGSize = .zero

    init(pins: [MapPin],
         initialCenter: CLLocationCoordinate2D,
         initialZoom: Double = 11,
         onTapPin: ((MapPin) -> Void)? = nil) {
        self.pins = pins
        self.initialCenter = initialCenter
        self.initialZoom = initialZoom
        self.onTapPin = onTapPin
        _center = State(initialValue: initialCenter)
        _zoom = State(initialValue: initialZoom)
    }

    var body: some View {
        GeometryReader { geo in
            ZStack {
                Color(red: 0.93, green: 0.93, blue: 0.90).ignoresSafeArea()
                TileGrid(center: center, zoom: zoom + log2(Double(pinchScale)),
                         dragOffset: dragOffset, size: geo.size)
                pinsLayer(size: geo.size)
                attribution.padding(8)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
                zoomControls
                    .padding(12)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
            }
            .contentShape(Rectangle())
            .gesture(dragGesture(geo: geo))
            .simultaneousGesture(magnification)
            .onTapGesture(count: 2) { handleDoubleTap() }
            .onAppear { canvasSize = geo.size }
            .onChange(of: geo.size) { _, new in canvasSize = new }
        }
    }

    // MARK: layers

    private func pinsLayer(size: CGSize) -> some View {
        let z = zoom + log2(Double(pinchScale))
        let centerPx = WebMercator.point(lat: center.latitude, lon: center.longitude, zoom: z)
        let half = CGSize(width: size.width/2, height: size.height/2)
        return ZStack {
            ForEach(pins) { pin in
                let p = WebMercator.point(lat: pin.coord.latitude, lon: pin.coord.longitude, zoom: z)
                let dx = (p.x - centerPx.x) + half.width + dragOffset.width
                let dy = (p.y - centerPx.y) + half.height + dragOffset.height
                pinView(pin)
                    .position(x: dx, y: dy)
                    .onTapGesture { onTapPin?(pin) }
            }
        }
        .allowsHitTesting(true)
    }

    @ViewBuilder
    private func pinView(_ pin: MapPin) -> some View {
        switch pin.kind {
        case .me:
            ZStack {
                Circle()
                    .fill(AppPalette.secondary)
                    .frame(width: 22, height: 22)
                    .shadow(color: AppPalette.secondary.opacity(0.5), radius: 6, x: 0, y: 2)
                Circle()
                    .stroke(.white, lineWidth: 3)
                    .frame(width: 22, height: 22)
            }
        case .friend(let name, let avatar, let actEmoji):
            VStack(spacing: 0) {
                ZStack {
                    Capsule()
                        .fill(.ultraThinMaterial)
                        .overlay(
                            Capsule().stroke(AppPalette.primary.opacity(0.5), lineWidth: 1.5)
                        )
                        .shadow(color: .black.opacity(0.18), radius: 8, x: 0, y: 3)
                    HStack(spacing: 4) {
                        Text(avatar).font(.system(size: 22))
                        Text(actEmoji).font(.system(size: 14))
                    }
                    .padding(.horizontal, 8).padding(.vertical, 4)
                }
                Text(name)
                    .font(.system(.caption2, design: .rounded).weight(.bold))
                    .padding(.horizontal, 5).padding(.vertical, 1)
                    .background(.thinMaterial, in: Capsule())
                    .foregroundStyle(AppPalette.ink)
                    .padding(.top, 2)
            }
        }
    }

    private var attribution: some View {
        Text("© OpenStreetMap")
            .font(.system(size: 9, design: .monospaced))
            .padding(.horizontal, 5).padding(.vertical, 2)
            .background(.thinMaterial, in: Capsule())
            .foregroundStyle(AppPalette.inkSoft)
    }

    private var zoomControls: some View {
        VStack(spacing: 6) {
            zoomBtn(systemName: "plus") {
                Haptics.tap()
                zoom = min(zoom + 1, 18)
            }
            zoomBtn(systemName: "minus") {
                Haptics.tap()
                zoom = max(zoom - 1, 2)
            }
            zoomBtn(systemName: "scope") {
                Haptics.tap()
                center = initialCenter
                zoom = initialZoom
                dragOffset = .zero
            }
        }
    }

    private func zoomBtn(systemName: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(AppPalette.ink)
                .frame(width: 36, height: 36)
                .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 10))
                .overlay(RoundedRectangle(cornerRadius: 10).stroke(.white.opacity(0.4), lineWidth: 1))
        }
        .buttonStyle(.plain)
    }

    // MARK: gestures

    private func dragGesture(geo: GeometryProxy) -> some Gesture {
        DragGesture()
            .onChanged { v in
                dragOffset = v.translation
            }
            .onEnded { v in
                // commit drag → adjust center and reset offset.
                let z = zoom + log2(Double(pinchScale))
                let cp = WebMercator.point(lat: center.latitude, lon: center.longitude, zoom: z)
                let newPx = CGPoint(x: cp.x - v.translation.width, y: cp.y - v.translation.height)
                let n = pow(2.0, z)
                let world = n * 256.0
                let lon = newPx.x / world * 360.0 - 180.0
                let yNorm = newPx.y / world
                let latRad = atan(sinh(.pi * (1 - 2 * yNorm)))
                let lat = latRad * 180.0 / .pi
                center = CLLocationCoordinate2D(latitude: lat, longitude: lon)
                dragOffset = .zero
            }
    }

    private var magnification: some Gesture {
        MagnificationGesture()
            .onChanged { val in pinchScale = val }
            .onEnded { val in
                zoom = max(2, min(18, zoom + log2(Double(val))))
                pinchScale = 1
            }
    }

    private func handleDoubleTap() {
        Haptics.tap()
        zoom = min(zoom + 1, 18)
    }
}

// MARK: - Tile grid renderer

private struct TileGrid: View {
    let center: CLLocationCoordinate2D
    let zoom: Double
    let dragOffset: CGSize
    let size: CGSize

    var body: some View {
        let zInt = Int(zoom.rounded(.down))
        let scale = pow(2.0, zoom - Double(zInt))
        let tileSize: CGFloat = 256 * CGFloat(scale)
        let centerPx = WebMercator.point(lat: center.latitude, lon: center.longitude, zoom: Double(zInt))
        let halfW = size.width / 2
        let halfH = size.height / 2

        // Offset (in tile coords) of center
        let cTileX = centerPx.x / 256.0
        let cTileY = centerPx.y / 256.0

        // Number of tiles to render around center
        let cols = Int(ceil(size.width / tileSize)) + 2
        let rows = Int(ceil(size.height / tileSize)) + 2

        let baseTileX = Int(floor(cTileX)) - cols/2
        let baseTileY = Int(floor(cTileY)) - rows/2

        return ZStack(alignment: .topLeading) {
            ForEach(0..<rows, id: \.self) { r in
                ForEach(0..<cols, id: \.self) { c in
                    let tx = baseTileX + c
                    let ty = baseTileY + r
                    let dx = (CGFloat(tx) - CGFloat(cTileX)) * tileSize + halfW + dragOffset.width
                    let dy = (CGFloat(ty) - CGFloat(cTileY)) * tileSize + halfH + dragOffset.height
                    Tile(z: zInt, x: tx, y: ty)
                        .frame(width: tileSize, height: tileSize)
                        .offset(x: dx, y: dy)
                }
            }
        }
        .frame(width: size.width, height: size.height, alignment: .topLeading)
        .clipped()
    }
}

private struct Tile: View {
    let z: Int
    let x: Int
    let y: Int
    @State private var image: UIImage? = nil

    var body: some View {
        Group {
            if let img = image {
                Image(uiImage: img).resizable().interpolation(.high)
            } else {
                Color(red: 0.93, green: 0.93, blue: 0.90)
            }
        }
        .task(id: "\(z)/\(x)/\(y)") {
            // Sanity: tiles outside the world.
            let n = Int(pow(2.0, Double(z)))
            guard z >= 0, z <= 19, x >= 0, x < n, y >= 0, y < n else { return }
            if let img = await TileLoader.shared.tile(z: z, x: x, y: y) {
                image = img
            }
        }
    }
}
