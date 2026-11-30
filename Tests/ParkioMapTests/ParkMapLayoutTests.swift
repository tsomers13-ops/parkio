import XCTest
import MapKit

@testable import Parkio

@MainActor
final class ParkMapLayoutTests: XCTestCase {

    private let viewport = CGSize(width: 390, height: 844)

    private func region(latSpan: Double = 0.013) -> MKCoordinateRegion {
        MKCoordinateRegion(
            center: CLLocationCoordinate2D(latitude: 28.4195, longitude: -81.5812),
            span: MKCoordinateSpan(latitudeDelta: latSpan, longitudeDelta: latSpan * 390 / 844)
        )
    }

    /// A POI `dx`/`dy` points right/below the region's centre.
    private func poi(_ id: String, dx: Double = 0, dy: Double = 0, region r: MKCoordinateRegion,
                     kind: ParkPOIKind = .ride, priority: Int = 2, name: String? = nil) -> ParkPOI {
        let latPerPt = r.span.latitudeDelta / Double(viewport.height)
        let lonPerPt = r.span.longitudeDelta / Double(viewport.width)
        return ParkPOI(
            id: id, name: name ?? id,
            coordinate: CLLocationCoordinate2D(
                latitude: r.center.latitude - dy * latPerPt,
                longitude: r.center.longitude + dx * lonPerPt
            ),
            kind: kind, priority: priority
        )
    }

    private func space(_ r: MKCoordinateRegion) -> ParkScreenSpace { ParkScreenSpace(region: r, viewport: viewport) }

    private func pins(_ items: [ParkMapItem]) -> [ParkPOI] {
        items.compactMap { if case .poi(let p) = $0 { return p } else { return nil } }
    }

    // MARK: - Clustering distance (28 pt)

    func testMergeDistanceIs28Points() {
        XCTAssertEqual(ParkPOIClustering.defaultMinSeparation, 28)
    }

    func testPairsThatDoNotOverlapStaySeparate() {
        let r = region()
        let items = ParkPOIClustering.cluster(
            [poi("a", region: r), poi("b", dy: 36, region: r)], region: r, viewport: viewport
        )
        XCTAssertEqual(items.count, 2, "36 pt apart (previously merged at 44) must stay two pins")
        XCTAssertEqual(pins(items).count, 2)
    }

    func testOverlappingPairsStillMerge() {
        let r = region()
        let items = ParkPOIClustering.cluster(
            [poi("a", region: r), poi("b", dy: 20, region: r)], region: r, viewport: viewport
        )
        XCTAssertEqual(items.count, 1)
    }

    // MARK: - Pin names

    func testDefaultZoomLabelsOnlyPriorityOneAndTwoRides() {
        let r = region()
        let items = [
            poi("p1", dx: -100, region: r, priority: 1),
            poi("p2", dx: 0, region: r, priority: 2),
            poi("p3", dx: 100, region: r, priority: 3),
            poi("dining", dx: -100, dy: 120, region: r, kind: .dining, priority: 2),
        ].map { ParkMapItem.poi($0) }
        let ids = ParkPOILabeling.labelledIDs(items: items, space: space(r))
        XCTAssertEqual(ids, ["p1", "p2"])
    }

    func testZoomedInLabelsEveryPin() {
        // 0.0025° of latitude on this screen is about 110 m across.
        let r = region(latSpan: 0.0025)
        let items = [
            poi("ride", dx: -100, region: r, priority: 3),
            poi("dining", dx: 0, region: r, kind: .dining),
            poi("shop", dx: 100, region: r, kind: .shopping),
        ].map { ParkMapItem.poi($0) }
        XCTAssertEqual(ParkPOILabeling.labelledIDs(items: items, space: space(r)), ["ride", "dining", "shop"])
    }

    func testEveryPinIsLabelledOnceAbout300MetresFitAcrossTheScreen() {
        func ids(widthMeters: Double) -> Set<String> {
            // longitudeDelta that spans `widthMeters` at this latitude.
            let lonDelta = widthMeters / (111_320 * cos(28.4195 * .pi / 180))
            let r = MKCoordinateRegion(
                center: CLLocationCoordinate2D(latitude: 28.4195, longitude: -81.5812),
                span: MKCoordinateSpan(latitudeDelta: lonDelta * 844 / 390, longitudeDelta: lonDelta)
            )
            let dining = poi("dining", region: r, kind: .dining)
            return ParkPOILabeling.labelledIDs(items: [.poi(dining)], space: space(r))
        }
        XCTAssertEqual(ids(widthMeters: 280), ["dining"], "under 300 m wide: every pin is named")
        XCTAssertTrue(ids(widthMeters: 700).isEmpty, "at the default zoom a dining pin is not named")
    }

    func testOverlappingLabelsKeepTheHigherPriorityOne() {
        let r = region()
        let items = [
            poi("headliner", dx: 0, region: r, priority: 1),
            poi("secondary", dx: 40, region: r, priority: 2),
        ].map { ParkMapItem.poi($0) }
        let ids = ParkPOILabeling.labelledIDs(items: items, space: space(r))
        XCTAssertTrue(ids.contains("headliner"))
        XCTAssertFalse(ids.contains("secondary"),
                       "the pins clear each other but the names overlap even when shortened")
    }

    // MARK: Shortening and screen edges

    private let longName = "A Very Long Restaurant Name"   // wider than the 96 pt cap

    func testNameThatCollidesIsShortenedInsteadOfDropped() {
        let r = region()
        let items = [
            poi("a", dx: 0, region: r, priority: 1, name: longName),
            poi("b", dx: 72, region: r, priority: 2, name: longName),
        ].map { ParkMapItem.poi($0) }
        let widths = ParkPOILabeling.labelWidths(items: items, space: space(r))
        XCTAssertEqual(widths["a"], 96, "an uncontested name keeps its full width")
        let b = try! XCTUnwrap(widths["b"], "b should be shortened, not dropped")
        XCTAssertLessThan(b, 96)
        XCTAssertGreaterThanOrEqual(b, ParkPOILabeling.minLabelWidth)
    }

    func testNameNearTheScreenEdgeIsShortenedSoItIsNotCutOff() {
        let r = region()
        // 30 pt from the left edge: a 96 pt name centred there would run off screen.
        let pin = poi("edge", dx: 30 - Double(viewport.width) / 2, region: r, name: longName)
        let widths = ParkPOILabeling.labelWidths(items: [.poi(pin)], space: space(r))
        let width = try! XCTUnwrap(widths["edge"])
        let x = space(r).point(pin.coordinate).x
        XCTAssertLessThan(width, 96)
        XCTAssertGreaterThanOrEqual(x - width / 2, ParkPOILabeling.edgeMargin - 0.001)
    }

    func testNameTooCloseToTheEdgeIsHidden() {
        let r = region()
        let left = poi("left", dx: 10 - Double(viewport.width) / 2, region: r, name: longName)
        let right = poi("right", dx: Double(viewport.width) / 2 - 10, region: r, name: longName)
        let ids = ParkPOILabeling.labelledIDs(items: [.poi(left), .poi(right)], space: space(r))
        XCTAssertTrue(ids.isEmpty, "a name that cannot stay on screen even when shortened is hidden")
    }

    func testLabelsStayWithinTheScreenAtSeveralZoomLevels() {
        for latSpan in [0.013, 0.006, 0.0028, 0.0014] {
            let r = region(latSpan: latSpan)
            let items = stride(from: -190.0, through: 190.0, by: 38.0).map {
                ParkMapItem.poi(poi("p\(Int($0))", dx: $0, dy: $0.magnitude, region: r, name: longName))
            }
            let s = space(r)
            let widths = ParkPOILabeling.labelWidths(items: items, space: s)
            for item in items {
                guard case .poi(let p) = item, let width = widths[p.id] else { continue }
                let x = s.point(p.coordinate).x
                XCTAssertGreaterThanOrEqual(x - width / 2, 0, "\(p.id) cut off on the left at span \(latSpan)")
                XCTAssertLessThanOrEqual(x + width / 2, viewport.width, "\(p.id) cut off on the right at span \(latSpan)")
            }
        }
    }

    func testLowerPriorityNameIsDroppedWhenItWouldCoverAnotherPin() {
        let r = region()
        let items = [
            poi("ride", region: r, priority: 2),
            poi("neighbour", dy: 10, region: r, kind: .dining),   // sits right under the ride's label
        ].map { ParkMapItem.poi($0) }
        XCTAssertFalse(ParkPOILabeling.labelledIDs(items: items, space: space(r)).contains("ride"))
    }

    // MARK: Priority-1 names win collisions

    func testPriorityOneNameMayCoverALowerPriorityPin() {
        let r = region()
        let items = [
            poi("headliner", region: r, priority: 1),
            poi("neighbour", dy: 10, region: r, kind: .dining),   // directly under the name
            poi("sideRide", dx: 25, dy: 8, region: r, priority: 2),
        ].map { ParkMapItem.poi($0) }
        let ids = ParkPOILabeling.labelledIDs(items: items, space: space(r))
        XCTAssertTrue(ids.contains("headliner"), "a priority-1 name wins over lower-priority pins")
        XCTAssertFalse(ids.contains("sideRide"), "the covered pin loses its own name instead")
    }

    func testPriorityOneNameMayCoverACluster() {
        let r = region()
        let a = poi("a", dy: 12, region: r, kind: .dining), b = poi("b", dy: 20, region: r, kind: .dining)
        let cluster = ParkPOIClustering.cluster([a, b], region: r, viewport: viewport)
        XCTAssertEqual(cluster.count, 1)
        let items = [ParkMapItem.poi(poi("headliner", region: r, priority: 1))] + cluster
        XCTAssertTrue(ParkPOILabeling.labelledIDs(items: items, space: space(r)).contains("headliner"))
    }

    func testPriorityOneNameIsDroppedWhenItWouldCoverAnotherPriorityOnePin() {
        let r = region()
        // Two headliners 30 pt apart: each name would cover the other's pin.
        let items = [
            poi("a", dx: -15, region: r, priority: 1, name: "Space Mountain Express"),
            poi("b", dx: 15, dy: 8, region: r, priority: 1, name: "Seven Dwarfs Mine Train"),
        ].map { ParkMapItem.poi($0) }
        let ids = ParkPOILabeling.labelledIDs(items: items, space: space(r))
        XCTAssertLessThan(ids.count, 2, "both names can't show if each covers the other's pin")
    }

    func testPriorityOneNameIsDroppedWhenItWouldOverlapAnotherPriorityOneName() {
        let r = region()
        let items = [
            poi("first", dx: 0, region: r, priority: 1, name: "Space Mountain Express"),
            poi("second", dx: 60, region: r, priority: 1, name: "Seven Dwarfs Mine Train"),   // pins clear each other, names overlap
        ].map { ParkMapItem.poi($0) }
        XCTAssertEqual(ParkPOILabeling.labelledIDs(items: items, space: space(r)).count, 1)
    }

    func testPriorityOneNameYieldsToTheSelectedRide() {
        let r = region()
        let items = [
            poi("headliner", region: r, priority: 1),
            poi("picked", dy: 6, region: r, priority: 2),
        ].map { ParkMapItem.poi($0) }
        let ids = ParkPOILabeling.labelledIDs(items: items, space: space(r), selected: ["picked"])
        XCTAssertFalse(ids.contains("headliner"), "the selected ride's label pill is never covered")
    }

    func testLongNamesAreCappedToOneLineWidth() {
        XCTAssertEqual(ParkPOILabeling.labelWidth(for: "Seven Dwarfs Mine Train And Some More"), 96)
        XCTAssertLessThan(ParkPOILabeling.labelWidth(for: "Dumbo"), 96)
    }

    // MARK: - Area label

    func testAreaLabelHidesOnlyWhenAPinIsUnderIt() {
        let r = region()
        let rect = ParkAreaLabelPlacement.rect(text: "Fantasyland", viewportWidth: viewport.width, coveredTop: 150)
        let under = poi("under", dx: 0, dy: Double(rect.midY - viewport.height / 2), region: r)
        let away  = poi("away", dx: 0, dy: 400, region: r)

        XCTAssertTrue(ParkAreaLabelPlacement.collides(rect, items: [.poi(under)], space: space(r)))
        XCTAssertFalse(ParkAreaLabelPlacement.collides(rect, items: [.poi(away)], space: space(r)))
    }

    // MARK: - Camera framing keeps pins clear of the controls

    /// iPhone 17e-sized map: the bars/chips above, and tab bar + sheet + filter
    /// bar + legend below, as RealMapScreen reports them.
    private let coverage = ParkMapCoverage(width: 390, height: 844, top: 136 + 44, bottom: 83 + 72 + 8 + 96 + 12)

    func testEveryParkKeepsItsPinsClearOfTheControls() {
        let parks = ["magic-kingdom", "epcot", "hollywood-studios", "animal-kingdom", "disneyland", "california-adventure"]
        for parkId in parks {
            let points = MapCoordinateService().annotations(for: parkId).map(\.coordinate)
            XCTAssertFalse(points.isEmpty, parkId)
            let framed = ParkMapFraming.region(
                points: points,
                baseCenter: MapViewModel.defaultCenter(for: parkId),
                baseSpan: MapViewModel.defaultSpan(for: parkId),
                coverage: coverage
            )
            let s = ParkScreenSpace(region: framed, viewport: CGSize(width: coverage.width, height: coverage.height))
            let clearTop = coverage.top, clearBottom = coverage.height - coverage.bottom
            for p in points.map(s.point) {
                XCTAssertGreaterThanOrEqual(p.y, clearTop, "\(parkId): a pin sits under the top controls")
                XCTAssertLessThanOrEqual(p.y, clearBottom, "\(parkId): a pin sits under the filter bar / legend / sheet")
                XCTAssertGreaterThanOrEqual(p.x, 0, parkId)
                XCTAssertLessThanOrEqual(p.x, coverage.width, parkId)
            }
            XCTAssertLessThanOrEqual(framed.span.longitudeDelta, MapViewModel.defaultSpan(for: parkId) + 1e-9,
                                     "\(parkId): never wider than the default zoom (that would hide pins)")
        }
    }

    func testFramingWithoutPinsFallsBackToTheBaseRegion() {
        let center = CLLocationCoordinate2D(latitude: 28.4, longitude: -81.5)
        let framed = ParkMapFraming.region(points: [], baseCenter: center, baseSpan: 0.013, coverage: coverage)
        XCTAssertEqual(framed.center.latitude, center.latitude, accuracy: 1e-9)
        XCTAssertEqual(framed.span.latitudeDelta, 0.013, accuracy: 1e-9)
    }

    // MARK: - Park outline data

    func testEveryParkHasAnOutlineAroundItsPins() {
        let service = ParkBoundaryService()
        for parkId in ["magic-kingdom", "epcot", "hollywood-studios", "animal-kingdom", "disneyland", "california-adventure"] {
            let rings = service.rings(for: parkId)
            XCTAssertFalse(rings.isEmpty, "\(parkId) has no boundary")
            XCTAssertTrue(rings.allSatisfy { $0.count >= 4 })
            let pins = MapCoordinateService().annotations(for: parkId)
            let inside = pins.filter { pin in rings.contains { Self.contains(pin.coordinate, in: $0) } }.count
            XCTAssertGreaterThanOrEqual(Double(inside) / Double(pins.count), 0.9, "\(parkId): outline should enclose its pins")
        }
    }

    private static func contains(_ c: CLLocationCoordinate2D, in ring: [CLLocationCoordinate2D]) -> Bool {
        var inside = false
        var j = ring.count - 1
        for i in 0..<ring.count {
            let a = ring[i], b = ring[j]
            if (a.longitude > c.longitude) != (b.longitude > c.longitude),
               c.latitude < (b.latitude - a.latitude) * (c.longitude - a.longitude) / (b.longitude - a.longitude) + a.latitude {
                inside.toggle()
            }
            j = i
        }
        return inside
    }
}
