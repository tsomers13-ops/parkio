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
//   • Pins that overlap or touch merge into a cluster (see ParkPOIClustering);
//     tapping a cluster zooms in until its pins separate.
//   • Pin names: priority-1/2 rides at the default zoom, every pin once zoomed
//     in (ParkPOILabeling). Names are drawn in one layer above the map, so a
//     priority-1 name is never hidden under another pin or a cluster.
//   • An optional park outline and an area label ("Fantasyland") that hides
//     itself instead of covering a pin.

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
    /// Festival of the Holidays food booth (numbered on the festival map).
    case festivalBooth
    /// Festival of the Holidays show spot (lettered on the festival map).
    case festivalShow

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

    /// Festival of the Holidays booth or show pin.
    var isFestival: Bool { self == .festivalBooth || self == .festivalShow }

    var systemImage: String {
        switch self {
        case .ride:     return "star.fill"
        case .dining:   return "fork.knife"
        case .show:     return "theatermasks.fill"
        case .shopping: return "bag.fill"
        case .restroom: return "toilet.fill"
        case .service:  return "info.circle.fill"
        case .festivalBooth: return "fork.knife"
        case .festivalShow:  return "theatermasks.fill"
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
        case .festivalBooth: return Color(red: 0.70, green: 0.10, blue: 0.18)
        case .festivalShow:  return .purple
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
    /// 1 = headliner … 3 = background; decides whose name is shown first.
    var priority: Int = 2
}

/// Subtle line around the park's boundary.
struct ParkOutline {
    let rings: [[CLLocationCoordinate2D]]
    let color: Color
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
    var outline: ParkOutline? = nil
    /// Area name drawn at the top ("Fantasyland"); hidden where it would cover a pin.
    var areaLabel: String? = nil
    /// Distance from the map's top edge to the area the top bars leave clear.
    var coveredTop: CGFloat = 0
    var externalCameraPosition: Binding<MapCameraPosition>? = nil
    /// Faded (but still tappable) clusters while the festival pins are on.
    var dimsClusters = false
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
        outline: ParkOutline? = nil,
        areaLabel: String? = nil,
        coveredTop: CGFloat = 0,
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
        self.outline = outline
        self.areaLabel = areaLabel
        self.coveredTop = coveredTop
        self.externalCameraPosition = cameraPosition
        self.pin = pin
        _ownCameraPosition = State(initialValue: Self.cameraPosition(center: center, span: span))
        _visibleRegion = State(initialValue: MKCoordinateRegion(
            center: center,
            span: MKCoordinateSpan(latitudeDelta: span, longitudeDelta: span)
        ))
    }

    /// The same map with its clusters drawn faded (rides dim behind the
    /// festival pins).
    func dimmingClusters(_ dim: Bool) -> Self {
        var copy = self
        copy.dimsClusters = dim
        return copy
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

    private var clusteredItems: [ParkMapItem] {
        // Festival pins only merge with each other, and are drawn on top.
        let festival = pointsOfInterest.filter { $0.kind.isFestival }
        let others = pointsOfInterest.filter { !$0.kind.isFestival }
        func clustered(_ pois: [ParkPOI]) -> [ParkMapItem] {
            ParkPOIClustering.cluster(pois, region: visibleRegion, viewport: viewportSize,
                                      keeping: unclusteredIDs)
        }
        return clustered(others) + clustered(festival)
    }

    private var space: ParkScreenSpace {
        ParkScreenSpace(region: visibleRegion, viewport: viewportSize)
    }

    var body: some View {
        let items = clusteredItems
        let labelWidths = ParkPOILabeling.labelWidths(items: items, space: space, selected: unclusteredIDs)
        GeometryReader { proxy in
            map(items: items, labelWidths: labelWidths)
                .overlay(alignment: .top) { areaLabelView(items: items, width: proxy.size.width) }
                .onAppear { viewportSize = proxy.size }
                .onChange(of: proxy.size) { _, size in viewportSize = size }
        }
    }

    @ViewBuilder
    private func areaLabelView(items: [ParkMapItem], width: CGFloat) -> some View {
        if let areaLabel {
            let rect = ParkAreaLabelPlacement.rect(text: areaLabel, viewportWidth: width, coveredTop: coveredTop)
            let hidden = ParkAreaLabelPlacement.collides(rect, items: items, space: space)
            Text(areaLabel)
                .font(.caption.weight(.semibold))
                .foregroundStyle(AppColor.textPrimary)
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(.regularMaterial, in: Capsule())
                .overlay { Capsule().strokeBorder(Color.primary.opacity(0.08), lineWidth: 0.5) }
                .shadow(color: .black.opacity(0.10), radius: 6, x: 0, y: 2)
                .padding(.top, coveredTop + 6)
                .opacity(hidden ? 0 : 1)
                .allowsHitTesting(false)
                .animation(.easeInOut(duration: 0.2), value: hidden)
                .accessibilityHidden(hidden)
        }
    }

    /// A pin with its name directly under it. The name is part of the pin's own
    /// annotation, so MapKit moves it with the pin (it can never trail or
    /// float near another pin) and a priority-1 pin, which is emitted last,
    /// draws its name above the pins it covers.
    @ViewBuilder
    private func labelledPin(_ poi: ParkPOI, width: CGFloat?) -> some View {
        pin(poi)
            .overlay(alignment: .bottom) {
                if let width {
                    ParkPinNameLabel(name: poi.name, width: width)
                        // Hang the name just below the pin's anchor point.
                        .alignmentGuide(.bottom) { $0[.top] - 2 }
                }
            }
    }

    private func map(items: [ParkMapItem], labelWidths: [String: CGFloat]) -> some View {
        Map(position: cameraBinding) {
            if let outline {
                // Drawn first so every pin sits above it.
                ForEach(Array(outline.rings.enumerated()), id: \.offset) { _, ring in
                    MapPolygon(coordinates: ring)
                        .foregroundStyle(.clear)
                        .stroke(outline.color.opacity(0.55), lineWidth: 1.5)
                }
            }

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
                        labelledPin(poi, width: labelWidths[poi.id])
                    }
                    .annotationTitles(poi.titleVisibility)

                case .cluster(let cluster):
                    Annotation("", coordinate: cluster.coordinate, anchor: .center) {
                        let isFestival = cluster.members.first?.kind.isFestival == true
                        ParkPOIClusterPin(count: cluster.count, tint: isFestival ? ParkPOIKind.festivalBooth.tint : .indigo) {
                            zoom(into: cluster)
                        }
                        // Festival clusters list their members so a UI test can find
                        // the one holding a given booth.
                        .accessibilityIdentifier(isFestival
                            ? "parkio.map.festival.cluster|" + cluster.members.map(\.id).sorted().joined(separator: "|")
                            : "parkio.map.cluster")
                        .opacity(dimsClusters && !isFestival ? 0.35 : 1)
                    }
                    .annotationTitles(.hidden)
                }
            }
        }
        .mapStyle(style.mapStyle)
        // Continuous, so clusters and pin names follow the map while it moves.
        .onMapCameraChange(frequency: .continuous) { context in
            visibleRegion = context.region
        }
        // On iOS 26 a camera move made in code (zooming into a bubble, fitting the
        // festival pins) can end without a final continuous update, which left
        // the clusters computed for the old zoom. The end-of-move update fixes that.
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
        let region = ParkPOIClustering.zoomRegion(for: cluster, from: visibleRegion, viewport: viewportSize)
        withAnimation(.easeInOut(duration: 0.35)) {
            cameraBinding.wrappedValue = .region(region)
        }
        // Recompute the clusters for the zoom we are heading to straight away,
        // rather than waiting for the camera callbacks.
        visibleRegion = region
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
        outline: ParkOutline? = nil,
        areaLabel: String? = nil,
        coveredTop: CGFloat = 0,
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
            outline: outline,
            areaLabel: areaLabel,
            coveredTop: coveredTop,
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

/// One-line pin name: truncated with an ellipsis, with a light halo so it
/// stays readable over map labels and imagery.
struct ParkPinNameLabel: View {
    let name: String
    /// Width chosen by ParkPOILabeling (shortened near collisions and edges);
    /// the full-name width when nil.
    var width: CGFloat? = nil

    var body: some View {
        Text(name)
            .font(.system(size: 10, weight: .semibold))
            .foregroundStyle(AppColor.textPrimary)
            .lineLimit(1)
            .truncationMode(.tail)
            // An explicit width: inside a pin overlay the label would otherwise
            // be offered only the dot's width and truncate to "S…". The same
            // width feeds the collision check in ParkPOILabeling.
            .frame(width: width ?? ParkPOILabeling.labelWidth(for: name))
            .fixedSize()
            .shadow(color: .white.opacity(0.95), radius: 1.5)
            .shadow(color: .white.opacity(0.95), radius: 1.5)
            .allowsHitTesting(false)
    }
}

/// Count badge for a cluster, sized to match the 28 pt merge distance so it
/// doesn't swallow the pins next to it.
struct ParkPOIClusterPin: View {
    let count: Int
    var tint: Color = .indigo
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text("\(count)")
                .font(.footnote.weight(.bold).monospacedDigit())
                .foregroundStyle(.white)
                .frame(width: ParkPOICluster.badgeSize, height: ParkPOICluster.badgeSize)
                .background(tint, in: Circle())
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
