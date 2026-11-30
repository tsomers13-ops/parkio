// ParkMapLayout.swift — Pure screen-space layout helpers for the park map.
//
//   • ParkScreenSpace         — region + viewport → on-screen points.
//   • ParkPOILabeling         — which pins show their name, with collision checks.
//   • ParkAreaLabelPlacement  — keeps the "Fantasyland"-style label off the pins.
//   • ParkMapFraming          — default camera that keeps pins clear of the
//                               filter bar, wait legend and bottom sheet.
//
// No SwiftUI: everything is deterministic and unit tested.

import MapKit
import CoreGraphics

// MARK: - Screen space

/// Maps coordinates to points inside a map view showing `region`.
struct ParkScreenSpace {
    let region: MKCoordinateRegion
    let viewport: CGSize

    var isValid: Bool {
        viewport.width > 0 && viewport.height > 0
            && region.span.latitudeDelta > 0 && region.span.longitudeDelta > 0
    }

    func point(_ c: CLLocationCoordinate2D) -> CGPoint {
        let pointsPerLat = Double(viewport.height) / region.span.latitudeDelta
        let pointsPerLon = Double(viewport.width)  / region.span.longitudeDelta
        return CGPoint(
            x: Double(viewport.width)  / 2 + (c.longitude - region.center.longitude) * pointsPerLon,
            y: Double(viewport.height) / 2 + (region.center.latitude - c.latitude)   * pointsPerLat
        )
    }
}

// MARK: - Pin name labels

enum ParkPOILabeling {

    /// Visible map width, in metres, at or below which every pin shows its name.
    static let closeZoomWidthMeters: Double = 300

    /// Metres across the visible width of `region`.
    static func visibleWidthMeters(_ region: MKCoordinateRegion) -> Double {
        region.span.longitudeDelta * 111_320 * cos(region.center.latitude * .pi / 180)
    }

    /// Ids of the pins that should draw their name under the pin.
    ///
    /// - Zoomed out (the default view): only priority-1 and priority-2 rides.
    /// - Zoomed in until about 300 m fits across the screen: every pin.
    /// Priority-1 names win collisions: a priority-1 name may cover a
    /// lower-priority pin or cluster (it is drawn on top of them) and is only
    /// dropped if it would cover another priority-1 pin, another priority-1
    /// name, or the selected ride's label. Every other name is dropped when it
    /// would cover any pin, a cluster, the selected ride's label, or a name
    /// already placed (so a lower-priority pin under a priority-1 name loses
    /// its own name instead).
    static func labelledIDs(
        items: [ParkMapItem],
        space: ParkScreenSpace,
        selected: Set<String> = []
    ) -> Set<String> {
        Set(labelWidths(items: items, space: space, selected: selected).keys)
    }

    /// Narrowest a shortened name gets before it is dropped instead.
    static let minLabelWidth: CGFloat = 44
    /// Widths tried, widest first, when the full name collides or would be
    /// cut off by the screen edge.
    private static let shortenedWidths: [CGFloat] = [72, 58, minLabelWidth]
    /// Keep a label this far inside the screen's left and right edges.
    static let edgeMargin: CGFloat = 4

    /// The pins that draw their name and the width each name is drawn at: the
    /// full name when it fits, otherwise shortened (ellipsis) until it clears
    /// every pin, cluster and name it must not cover and stays on screen.
    /// A name that cannot fit even at `minLabelWidth` is dropped.
    static func labelWidths(
        items: [ParkMapItem],
        space: ParkScreenSpace,
        selected: Set<String> = []
    ) -> [String: CGFloat] {
        guard space.isValid else { return [:] }
        let close = visibleWidthMeters(space.region) <= closeZoomWidthMeters

        // What a name must avoid, split by who is allowed to cover what.
        var selectedRects: [CGRect] = []     // the selected ride's pin + label pill
        var clusterRects: [CGRect] = []
        var pinRects: [CGRect] = []          // every non-selected pin
        var priorityOneRects: [CGRect] = []  // the priority-1 subset of pinRects
        var candidates: [(poi: ParkPOI, point: CGPoint, own: CGRect)] = []

        for item in items {
            switch item {
            case .cluster(let cluster):
                let p = space.point(cluster.coordinate)
                let r = ParkPOICluster.badgeSize / 2
                clusterRects.append(CGRect(x: p.x - r, y: p.y - r, width: 2 * r, height: 2 * r))
            case .poi(let poi):
                let p = space.point(poi.coordinate)
                if selected.contains(poi.id) {
                    // The selected ride draws a pin head plus a wide label pill.
                    selectedRects.append(CGRect(x: p.x - 80, y: p.y - 54, width: 160, height: 84))
                    continue
                }
                // The pin head sits above the anchor; a little slack covers the
                // white ring, trend badge and anchor rounding.
                let own = CGRect(x: p.x - 15, y: p.y - 30, width: 30, height: 32)
                pinRects.append(own)
                if poi.priority == 1 { priorityOneRects.append(own) }
                if close || (poi.kind == .ride && poi.priority <= 2) {
                    candidates.append((poi, p, own))
                }
            }
        }

        candidates.sort {
            if $0.poi.priority != $1.poi.priority { return $0.poi.priority < $1.poi.priority }
            let lhsRide = $0.poi.kind == .ride, rhsRide = $1.poi.kind == .ride
            if lhsRide != rhsRide { return lhsRide }
            return $0.poi.id < $1.poi.id
        }

        var accepted: [CGRect] = []
        var widths: [String: CGFloat] = [:]
        for candidate in candidates {
            let fullWidth = labelWidth(for: candidate.poi.name)
            // Centred under the pin, so the room is twice the distance to the
            // nearer side edge.
            let room = 2 * min(candidate.point.x - edgeMargin,
                               space.viewport.width - candidate.point.x - edgeMargin)
            let blockers: [CGRect]
            if candidate.poi.priority == 1 {
                // A headliner's name only yields to other headliners.
                blockers = priorityOneRects + selectedRects
            } else {
                blockers = pinRects + clusterRects + selectedRects
            }
            let tries = ([fullWidth] + shortenedWidths.filter { $0 < fullWidth })
                .filter { $0 <= room }
            for width in tries {
                let rect = CGRect(x: candidate.point.x - width / 2, y: candidate.point.y + 2,
                                  width: width, height: 14)
                let hitsPin = blockers.contains { $0 != candidate.own && $0.intersects(rect) }
                let hitsLabel = accepted.contains { $0.intersects(rect) }
                if hitsPin || hitsLabel { continue }
                accepted.append(rect)
                widths[candidate.poi.id] = width
                break
            }
        }
        return widths
    }

    /// Rendered label width: one line (about 6.3 pt per character at 10 pt
    /// semibold), truncated with an ellipsis at 96 pt.
    static func labelWidth(for name: String) -> CGFloat {
        min(96, CGFloat(name.count) * 6.3 + 6)
    }
}

// MARK: - Area label ("Fantasyland")

enum ParkAreaLabelPlacement {

    /// Where the area label is drawn: top centre, just below the covered top.
    static func rect(text: String, viewportWidth: CGFloat, coveredTop: CGFloat) -> CGRect {
        let width = CGFloat(text.count) * 7.5 + 32
        return CGRect(x: (viewportWidth - width) / 2, y: coveredTop + 6, width: width, height: 30)
    }

    /// True when a pin or cluster would sit under the label.
    static func collides(_ rect: CGRect, items: [ParkMapItem], space: ParkScreenSpace) -> Bool {
        guard space.isValid else { return false }
        let padded = rect.insetBy(dx: -6, dy: -6)
        return items.contains { item in
            switch item {
            case .cluster(let cluster):
                let p = space.point(cluster.coordinate)
                let r = ParkPOICluster.badgeSize / 2
                return padded.intersects(CGRect(x: p.x - r, y: p.y - r, width: 2 * r, height: 2 * r))
            case .poi(let poi):
                let p = space.point(poi.coordinate)
                // Pin head above the anchor plus a possible name label below it.
                return padded.intersects(CGRect(x: p.x - 40, y: p.y - 32, width: 80, height: 50))
            }
        }
    }
}

// MARK: - Camera framing

/// How much of the map view the floating controls cover.
struct ParkMapCoverage: Equatable {
    /// Size of the full map view (it extends under the bars).
    var width: CGFloat
    var height: CGFloat
    /// Space covered at the top (bars, park chips, area label) and bottom
    /// (tab bar, bottom sheet, filter bar, wait legend).
    var top: CGFloat
    var bottom: CGFloat

    /// Equal within a few points, so layout jitter doesn't re-frame the camera.
    func isClose(to other: ParkMapCoverage, tolerance: CGFloat = 4) -> Bool {
        abs(width - other.width) < tolerance && abs(height - other.height) < tolerance
            && abs(top - other.top) < tolerance && abs(bottom - other.bottom) < tolerance
    }
}

enum ParkMapFraming {

    /// A camera that fits every point inside the part of the map the controls
    /// leave clear, at whatever zoom that takes (no clamping to the park
    /// default). Nil when there are no points or no clear area.
    static func fit(
        points: [CLLocationCoordinate2D],
        coverage: ParkMapCoverage,
        verticalMargin: CGFloat = 28,
        horizontalMargin: CGFloat = 28
    ) -> MKCoordinateRegion? {
        let clearHeight = Double(coverage.height - coverage.top - coverage.bottom - 2 * verticalMargin)
        let clearWidth  = Double(coverage.width - 2 * horizontalMargin)
        guard !points.isEmpty, clearHeight > 100, clearWidth > 100 else { return nil }

        let lats = points.map(\.latitude), lons = points.map(\.longitude)
        let minLat = lats.min()!, maxLat = lats.max()!
        let minLon = lons.min()!, maxLon = lons.max()!
        let midLat = (minLat + maxLat) / 2

        // MapKit pixels are square, so latDelta = lonDelta * cosLat * height / width.
        // Take the wider longitude span that fits both extents in the clear area.
        let cosLat = max(0.2, cos(midLat * .pi / 180))
        let lonDeltaForWidth = (maxLon - minLon) * Double(coverage.width) / clearWidth
        let latDeltaForHeight = (maxLat - minLat) * Double(coverage.height) / clearHeight
        let lonDeltaForHeight = latDeltaForHeight * Double(coverage.width) / Double(coverage.height) / cosLat
        let lonDelta = max(lonDeltaForWidth, lonDeltaForHeight, 0.0005)
        let latDelta = lonDelta * Double(coverage.height) / Double(coverage.width) * cosLat

        // Centre the pins in the clear area, not the screen.
        let shiftPoints = Double(coverage.top - coverage.bottom) / 2
        let cameraLat = midLat + shiftPoints * latDelta / Double(coverage.height)
        return MKCoordinateRegion(
            center: CLLocationCoordinate2D(latitude: cameraLat, longitude: (minLon + maxLon) / 2),
            span: MKCoordinateSpan(latitudeDelta: latDelta, longitudeDelta: lonDelta)
        )
    }

    /// A camera that fits the park's pins inside the part of the map the
    /// controls leave clear.
    ///
    /// The span never goes wider than `baseSpan` (wide zoom hides lower
    /// priority pins) and never tighter than 75% of it.
    static func region(
        points: [CLLocationCoordinate2D],
        baseCenter: CLLocationCoordinate2D,
        baseSpan: CLLocationDegrees,
        coverage: ParkMapCoverage,
        verticalMargin: CGFloat = 24,
        // Wide enough for a pin's name (up to 96 pt) to sit half outside the pin.
        horizontalMargin: CGFloat = 48
    ) -> MKCoordinateRegion {
        let base = MKCoordinateRegion(
            center: baseCenter,
            span: MKCoordinateSpan(latitudeDelta: baseSpan, longitudeDelta: baseSpan)
        )
        let clearHeight = coverage.height - coverage.top - coverage.bottom - 2 * verticalMargin
        let clearWidth  = coverage.width - 2 * horizontalMargin
        guard !points.isEmpty, clearHeight > 100, clearWidth > 100, baseSpan > 0 else { return base }

        let lats = points.map(\.latitude), lons = points.map(\.longitude)
        let minLat = lats.min()!, maxLat = lats.max()!
        let minLon = lons.min()!, maxLon = lons.max()!
        let center = CLLocationCoordinate2D(
            latitude: (minLat + maxLat) / 2, longitude: (minLon + maxLon) / 2
        )

        // At the base zoom the region's longitude span fits the view width.
        let cosLat = max(0.2, cos(center.latitude * .pi / 180))
        let pointsPerLon0 = Double(coverage.width) / baseSpan
        let pointsPerLat0 = pointsPerLon0 / cosLat
        let neededWidth  = (maxLon - minLon) * pointsPerLon0
        let neededHeight = (maxLat - minLat) * pointsPerLat0
        let scale = min(1.0, max(0.75, max(neededWidth / Double(clearWidth),
                                           neededHeight / Double(clearHeight))))

        let lonDelta = baseSpan * scale
        let pointsPerLon = Double(coverage.width) / lonDelta
        let pointsPerLat = pointsPerLon / cosLat
        let latDelta = Double(coverage.height) / pointsPerLat

        // Put the pins' centre in the middle of the clear area, not the screen.
        let shiftPoints = Double(coverage.top - coverage.bottom) / 2
        let cameraLat = center.latitude + shiftPoints / pointsPerLat

        return MKCoordinateRegion(
            center: CLLocationCoordinate2D(latitude: cameraLat, longitude: center.longitude),
            span: MKCoordinateSpan(latitudeDelta: latDelta, longitudeDelta: lonDelta)
        )
    }
}
