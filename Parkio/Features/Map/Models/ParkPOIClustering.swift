// ParkPOIClustering.swift — Screen-space clustering of points of interest.
//
// SwiftUI's Map has no clustering API (MKClusterAnnotation only exists for the
// UIKit MKMapView), so ParkMapView clusters itself. Pins closer together on
// screen than `minSeparation` (a tap target, 44 pt) merge into one cluster so
// a tap can never land on the wrong venue; tapping a cluster zooms in.
//
// Pure and deterministic: input order decides which pin seeds a cluster, so
// callers keep the same ordering between renders and clusters stay stable.

import MapKit
import CoreGraphics

/// One merged group of points of interest.
struct ParkPOICluster: Identifiable {
    /// Stable for a given member set, so SwiftUI animates rather than rebuilds.
    let id: String
    let members: [ParkPOI]
    /// Centroid of the members.
    let coordinate: CLLocationCoordinate2D

    var count: Int { members.count }
}

/// What ParkMapView draws: a single pin or a cluster of them.
enum ParkMapItem: Identifiable {
    case poi(ParkPOI)
    case cluster(ParkPOICluster)

    var id: String {
        switch self {
        case .poi(let poi):         return poi.id
        case .cluster(let cluster): return cluster.id
        }
    }
}

enum ParkPOIClustering {

    /// Minimum on-screen gap between two pins (a tap target).
    static let defaultMinSeparation: CGFloat = 44

    /// Below this latitude span the map is zoomed in as far as is useful, so
    /// clustering stops. That also keeps genuinely co-located pins reachable.
    static let tightZoomSpan: CLLocationDegrees = 0.0012

    /// Groups `pois` that fall within `minSeparation` points of a cluster's
    /// seed pin at the given region and viewport size.
    ///
    /// - `keeping`: ids that are never merged (e.g. the selected ride). Points
    ///   marked `alwaysShown` (priority-1 rides) are never merged either.
    static func cluster(
        _ pois: [ParkPOI],
        region: MKCoordinateRegion,
        viewport: CGSize,
        minSeparation: CGFloat = defaultMinSeparation,
        keeping: Set<String> = []
    ) -> [ParkMapItem] {
        guard viewport.width > 0, viewport.height > 0,
              region.span.latitudeDelta > 0, region.span.longitudeDelta > 0,
              region.span.latitudeDelta >= tightZoomSpan,
              pois.count > 1
        else { return pois.map { .poi($0) } }

        let pointsPerLat = Double(viewport.height) / region.span.latitudeDelta
        let pointsPerLon = Double(viewport.width)  / region.span.longitudeDelta

        func screenPoint(_ c: CLLocationCoordinate2D) -> CGPoint {
            CGPoint(
                x: (c.longitude - region.center.longitude) * pointsPerLon,
                y: (region.center.latitude - c.latitude)   * pointsPerLat
            )
        }

        struct Bucket {
            let seed: CGPoint
            var members: [ParkPOI]
        }
        var groups: [Bucket] = []
        var order: [Int] = []          // group index per input position, for stable output order
        var kept: [ParkPOI] = []
        var keptPosition: [String: Int] = [:]

        for poi in pois {
            if keeping.contains(poi.id) || poi.alwaysShown {
                keptPosition[poi.id] = order.count
                order.append(-1)
                kept.append(poi)
                continue
            }
            let point = screenPoint(poi.coordinate)
            if let index = groups.firstIndex(where: {
                hypot($0.seed.x - point.x, $0.seed.y - point.y) < Double(minSeparation)
            }) {
                groups[index].members.append(poi)
            } else {
                groups.append(Bucket(seed: point, members: [poi]))
                order.append(groups.count - 1)
            }
        }

        // Kept pins (selected ride, priority-1 rides) are emitted as plain pins;
        // they never join or seed a cluster. They are drawn last so they sit on
        // top of, and stay tappable over, any pin or cluster beneath them.
        var items: [ParkMapItem] = []
        var emittedGroups = Set<Int>()
        var keptIndex = 0
        for slot in order {
            if slot == -1 {
                items.append(.poi(kept[keptIndex]))
                keptIndex += 1
            } else if emittedGroups.insert(slot).inserted {
                let members = groups[slot].members
                if members.count == 1 {
                    items.append(.poi(members[0]))
                } else {
                    items.append(.cluster(makeCluster(members)))
                }
            }
        }
        // Stable partition: everything else first, kept pins on top.
        let isKept: (ParkMapItem) -> Bool = {
            if case .poi(let poi) = $0 { return keeping.contains(poi.id) || poi.alwaysShown }
            return false
        }
        return items.filter { !isKept($0) } + items.filter(isKept)
    }

    /// The region to zoom to when a cluster is tapped: centred on the cluster,
    /// four times tighter than the current view, never tighter than the point
    /// where clustering stops (so the members are guaranteed to separate).
    static func zoomRegion(
        for cluster: ParkPOICluster,
        from region: MKCoordinateRegion
    ) -> MKCoordinateRegion {
        let span = max(tightZoomSpan * 0.95, region.span.latitudeDelta / 4)
        return MKCoordinateRegion(
            center: cluster.coordinate,
            span: MKCoordinateSpan(latitudeDelta: span, longitudeDelta: span)
        )
    }

    private static func makeCluster(_ members: [ParkPOI]) -> ParkPOICluster {
        let lat = members.map(\.coordinate.latitude).reduce(0, +) / Double(members.count)
        let lon = members.map(\.coordinate.longitude).reduce(0, +) / Double(members.count)
        // Member ids keep the cluster identity stable while its set is unchanged.
        let id = "cluster|" + members.map(\.id).sorted().joined(separator: "|")
        return ParkPOICluster(
            id: id,
            members: members,
            coordinate: CLLocationCoordinate2D(latitude: lat, longitude: lon)
        )
    }
}
