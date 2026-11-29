// ParkMapView.swift — The one MapKit park map every park uses.
//
// Inputs are deliberately small: a park's centre coordinate, a zoom span, and
// a list of points of interest (rides, dining, shows, shops, restrooms and
// other guest services). Everything park-specific lives in that data, so every
// park renders and behaves the same way.
//
//   • Standard map style by default; satellite (hybrid) is a toggle — see
//     ParkMapStyle and ParkMapStyleToggle.
//   • The user's location is drawn only when the caller says it is allowed
//     (`showsUserLocation`); RealMapScreen passes LocationService.isAuthorized.
//   • The camera starts framed on `center` / `span`. Callers that move the
//     camera (follow mode, "Map Reset", centre-on-ride) pass a binding; without
//     one the map manages its own camera.
//   • Pins are `ParkPOIPin` unless the caller supplies its own pin view.
//   • Pins closer together than a tap target merge into a cluster (see
//     ParkPOIClustering); tapping a cluster zooms in until its pins separate.

import SwiftUI
import MapKit

// MARK: - Style

/// Base map style. Standard is the default; satellite is a toggle.
enum ParkMapStyle: Equatable {
    case standard
    case satellite

    var mapStyle: MapStyle {
        switch self {
        case .standard:  return .standard(pointsOfInterest: .excludingAll)
        // Hybrid keeps street and place labels on top of the imagery.
        case .satellite: return .hybrid(pointsOfInterest: .excludingAll)
        }
    }

    var toggled: ParkMapStyle { self == .standard ? .satellite : .standard }
}

// MARK: - Point of interest

enum ParkPOIKind {
    case ride
    case dining
    case show
    case shopping
    case restroom
    /// First aid, guest relations, baby care, lockers, ATM, accessibility.
    case service

    init(_ category: RideCategory) {
        switch category {
        case .dining:   self = .dining
        case .show:     self = .show
        case .shopping: self = .shopping
        case .restroom: self = .restroom
        case .firstAid, .guestRelations, .babyCare, .lockers, .atm, .accessibilityService:
            self = .service
        default:        self = .ride
        }
    }

    var systemImage: String {
        switch self {
        case .ride:     return "star.fill"
        case .dining:   return "fork.knife"
        case .show:     return "theatermasks.fill"
        case .shopping: return "bag.fill"
        case .restroom: return "toilet.fill"
        case .service:  return "info.circle.fill"
        }
    }

    var tint: Color {
        switch self {
        case .ride:     return .blue
        case .dining:   return .orange
        case .show:     return .purple
        case .shopping: return .pink
        case .restroom: return .teal
        case .service:  return .gray
        }
    }
}

struct ParkPOI: Identifiable {
    let id: String
    let name: String
    let coordinate: CLLocationCoordinate2D
    let kind: ParkPOIKind
    /// `.hidden` for pins that draw their own label; `.automatic` lets MapKit
    /// show its title bubble when the pin is tapped.
    var titleVisibility: Visibility = .hidden
    /// Never merged into a cluster (e.g. priority-1 headliner rides).
    var alwaysShown: Bool = false
}

/// Polyline drawn on top of the map, e.g. the walking route to a ride.
struct ParkMapRoute {
    let coordinates: [CLLocationCoordinate2D]
    let color: Color
}

// MARK: - ParkMapView

struct ParkMapView<Pin: View>: View {

    let center: CLLocationCoordinate2D
    let span: CLLocationDegrees
    let pointsOfInterest: [ParkPOI]
    var style: ParkMapStyle = .standard
    var showsUserLocation: Bool = false
    var route: ParkMapRoute? = nil
    /// Ids that are never merged into a cluster (e.g. the selected ride).
    var unclusteredIDs: Set<String> = []
    var externalCameraPosition: Binding<MapCameraPosition>? = nil
    @ViewBuilder let pin: (ParkPOI) -> Pin

    /// Used only when the caller doesn't supply a camera binding.
    @State private var ownCameraPosition: MapCameraPosition
    /// Region and size the clusters are computed for; updated when the camera
    /// settles and when the map is laid out.
    @State private var visibleRegion: MKCoordinateRegion
    @State private var viewportSize: CGSize = .zero

    init(
        center: CLLocationCoordinate2D,
        span: CLLocationDegrees,
        pointsOfInterest: [ParkPOI],
        style: ParkMapStyle = .standard,
        showsUserLocation: Bool = false,
        route: ParkMapRoute? = nil,
        unclusteredIDs: Set<String> = [],
        cameraPosition: Binding<MapCameraPosition>? = nil,
        @ViewBuilder pin: @escaping (ParkPOI) -> Pin
    ) {
        self.center = center
        self.span = span
        self.pointsOfInterest = pointsOfInterest
        self.style = style
        self.showsUserLocation = showsUserLocation
        self.route = route
        self.unclusteredIDs = unclusteredIDs
        self.externalCameraPosition = cameraPosition
        self.pin = pin
        _ownCameraPosition = State(initialValue: Self.cameraPosition(center: center, span: span))
        _visibleRegion = State(initialValue: MKCoordinateRegion(
            center: center,
            span: MKCoordinateSpan(latitudeDelta: span, longitudeDelta: span)
        ))
    }

    /// Camera framed on a park's centre at the given span (degrees).
    static func cameraPosition(center: CLLocationCoordinate2D, span: CLLocationDegrees) -> MapCameraPosition {
        .region(MKCoordinateRegion(
            center: center,
            span: MKCoordinateSpan(latitudeDelta: span, longitudeDelta: span)
        ))
    }

    private var cameraBinding: Binding<MapCameraPosition> {
        externalCameraPosition ?? $ownCameraPosition
    }

    private var items: [ParkMapItem] {
        ParkPOIClustering.cluster(
            pointsOfInterest,
            region: visibleRegion,
            viewport: viewportSize,
            keeping: unclusteredIDs
        )
    }

    var body: some View {
        GeometryReader { proxy in
            map
                .onAppear { viewportSize = proxy.size }
                .onChange(of: proxy.size) { _, size in viewportSize = size }
        }
    }

    private var map: some View {
        Map(position: cameraBinding) {
            if showsUserLocation {
                UserAnnotation()
            }

            if let route, route.coordinates.count > 1 {
                MapPolyline(coordinates: route.coordinates)
                    .stroke(route.color, style: StrokeStyle(lineWidth: 4, lineCap: .round, lineJoin: .round))
            }

            ForEach(items) { item in
                switch item {
                case .poi(let poi):
                    Annotation(poi.name, coordinate: poi.coordinate, anchor: .bottom) {
                        pin(poi)
                    }
                    .annotationTitles(poi.titleVisibility)

                case .cluster(let cluster):
                    Annotation("", coordinate: cluster.coordinate, anchor: .center) {
                        ParkPOIClusterPin(count: cluster.count) { zoom(into: cluster) }
                    }
                    .annotationTitles(.hidden)
                }
            }
        }
        .mapStyle(style.mapStyle)
        .onMapCameraChange(frequency: .onEnd) { context in
            visibleRegion = context.region
        }
        // A new park re-frames the camera when the map owns it. Bound cameras
        // are re-framed by their owner (MapViewModel.resetCamera).
        .onChange(of: center.latitude) { _, _ in
            guard externalCameraPosition == nil else { return }
            ownCameraPosition = Self.cameraPosition(center: center, span: span)
        }
    }

    /// Tapping a cluster zooms in so its pins separate.
    private func zoom(into cluster: ParkPOICluster) {
        let region = ParkPOIClustering.zoomRegion(for: cluster, from: visibleRegion)
        withAnimation(.easeInOut(duration: 0.35)) {
            cameraBinding.wrappedValue = .region(region)
        }
    }
}

// MARK: - Default pin

extension ParkMapView where Pin == ParkPOIPin {
    init(
        center: CLLocationCoordinate2D,
        span: CLLocationDegrees,
        pointsOfInterest: [ParkPOI],
        style: ParkMapStyle = .standard,
        showsUserLocation: Bool = false,
        route: ParkMapRoute? = nil,
        unclusteredIDs: Set<String> = [],
        cameraPosition: Binding<MapCameraPosition>? = nil
    ) {
        self.init(
            center: center,
            span: span,
            pointsOfInterest: pointsOfInterest,
            style: style,
            showsUserLocation: showsUserLocation,
            route: route,
            unclusteredIDs: unclusteredIDs,
            cameraPosition: cameraPosition
        ) { ParkPOIPin(poi: $0) }
    }
}

struct ParkPOIPin: View {
    let poi: ParkPOI

    var body: some View {
        Image(systemName: poi.kind.systemImage)
            .font(.system(size: 12, weight: .semibold))
            .foregroundStyle(.white)
            .frame(width: 26, height: 26)
            .background(poi.kind.tint, in: Circle())
            .overlay { Circle().strokeBorder(.white, lineWidth: 1.5) }
            .shadow(color: .black.opacity(0.25), radius: 2, y: 1)
            .accessibilityLabel(poi.name)
    }
}

/// Count badge for a cluster. At least 44 pt so it is a real tap target.
struct ParkPOIClusterPin: View {
    let count: Int
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text("\(count)")
                .font(.subheadline.weight(.bold).monospacedDigit())
                .foregroundStyle(.white)
                .frame(minWidth: 44, minHeight: 44)
                .background(Color.indigo, in: Circle())
                .overlay { Circle().strokeBorder(.white, lineWidth: 2) }
                .shadow(color: .black.opacity(0.25), radius: 3, y: 1)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(count) places")
        .accessibilityHint("Zooms in to show them")
    }
}

// MARK: - Style toggle

/// Round standard / satellite switch. Owned by the caller so it can sit in a
/// navigation bar or over the map wherever the surrounding layout has room.
struct ParkMapStyleToggle: View {
    @Binding var style: ParkMapStyle

    var body: some View {
        Button {
            style = style.toggled
        } label: {
            Image(systemName: style == .standard ? "globe.americas.fill" : "map.fill")
                .font(.system(size: 15, weight: .semibold))
        }
        .accessibilityLabel(style == .standard ? "Show satellite map" : "Show standard map")
    }
}
