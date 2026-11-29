import XCTest
import MapKit

@testable import Parkio

@MainActor
final class ParkPOIClusteringTests: XCTestCase {

    private let viewport = CGSize(width: 390, height: 844)

    /// A region where 1 pt ≈ 0.00001° of latitude (span 0.00844° over 844 pt).
    private func region(latSpan: Double = 0.013) -> MKCoordinateRegion {
        MKCoordinateRegion(
            center: CLLocationCoordinate2D(latitude: 28.4195, longitude: -81.5812),
            span: MKCoordinateSpan(latitudeDelta: latSpan, longitudeDelta: latSpan * 390 / 844)
        )
    }

    private func poi(_ id: String, latOffsetPts: Double, region: MKCoordinateRegion) -> ParkPOI {
        let degPerPt = region.span.latitudeDelta / Double(viewport.height)
        return ParkPOI(
            id: id, name: id,
            coordinate: CLLocationCoordinate2D(
                latitude: region.center.latitude - latOffsetPts * degPerPt,
                longitude: region.center.longitude
            ),
            kind: .dining
        )
    }

    private func clusters(_ items: [ParkMapItem]) -> [ParkPOICluster] {
        items.compactMap { if case .cluster(let c) = $0 { return c } else { return nil } }
    }

    func testPinsCloserThanATapTargetMergeIntoOneCluster() {
        let r = region()
        let items = ParkPOIClustering.cluster(
            [poi("a", latOffsetPts: 0, region: r), poi("b", latOffsetPts: 9, region: r)],
            region: r, viewport: viewport
        )
        XCTAssertEqual(items.count, 1)
        XCTAssertEqual(clusters(items).first?.count, 2)
    }

    func testPinsFartherThanATapTargetStaySeparate() {
        let r = region()
        let items = ParkPOIClustering.cluster(
            [poi("a", latOffsetPts: 0, region: r), poi("b", latOffsetPts: 120, region: r)],
            region: r, viewport: viewport
        )
        XCTAssertEqual(items.count, 2)
        XCTAssertTrue(clusters(items).isEmpty)
    }

    func testKeptPinIsNeverAbsorbed() {
        let r = region()
        let items = ParkPOIClustering.cluster(
            [poi("a", latOffsetPts: 0, region: r), poi("selected", latOffsetPts: 5, region: r)],
            region: r, viewport: viewport, keeping: ["selected"]
        )
        XCTAssertTrue(clusters(items).isEmpty)
        XCTAssertEqual(items.count, 2)
    }

    func testTightZoomDoesNotCluster() {
        let r = region(latSpan: 0.0008)
        let items = ParkPOIClustering.cluster(
            [poi("a", latOffsetPts: 0, region: r), poi("b", latOffsetPts: 2, region: r)],
            region: r, viewport: viewport
        )
        XCTAssertTrue(clusters(items).isEmpty)
    }

    func testClusterIdentityIsStableForTheSameMembers() {
        let r = region()
        let pins = [poi("a", latOffsetPts: 0, region: r), poi("b", latOffsetPts: 9, region: r)]
        let first = clusters(ParkPOIClustering.cluster(pins, region: r, viewport: viewport))
        let second = clusters(ParkPOIClustering.cluster(pins.reversed(), region: r, viewport: viewport))
        XCTAssertEqual(first.first?.id, second.first?.id)
    }

    func testTappingAClusterZoomsInEnoughToSeparateIt() {
        let r = region()
        let pins = [poi("a", latOffsetPts: 0, region: r), poi("b", latOffsetPts: 9, region: r)]
        let cluster = try! XCTUnwrap(clusters(ParkPOIClustering.cluster(pins, region: r, viewport: viewport)).first)
        let zoomed = ParkPOIClustering.zoomRegion(for: cluster, from: r)

        XCTAssertEqual(zoomed.span.latitudeDelta, r.span.latitudeDelta / 4, accuracy: 1e-9)
        XCTAssertLessThan(
            ParkPOIClustering.zoomRegion(for: cluster, from: region(latSpan: 0.002)).span.latitudeDelta,
            ParkPOIClustering.tightZoomSpan,
            "repeated taps must reach the zoom where clustering stops"
        )
    }

    /// The reported bug: at Magic Kingdom's default zoom, Main Street
    /// Confectionery and Tony's Town Square are ~9 pt apart, so tapping one
    /// opened the other. They must now be merged into a cluster.
    func testMainStreetConfectioneryAndTonysAreClusteredAtDefaultZoom() throws {
        let annotations = MapCoordinateService().annotations(for: "magic-kingdom")
        let confectionery = try XCTUnwrap(annotations.first { $0.rideName == "Main Street Confectionery" })
        let tonys = try XCTUnwrap(annotations.first { $0.rideName == "Tony's Town Square Restaurant" })

        let r = MKCoordinateRegion(
            center: MapViewModel.defaultCenter(for: "magic-kingdom"),
            span: MKCoordinateSpan(
                latitudeDelta: MapViewModel.defaultSpan(for: "magic-kingdom"),
                longitudeDelta: MapViewModel.defaultSpan(for: "magic-kingdom") * 390 / 844
            )
        )
        let pois = [confectionery, tonys].map {
            ParkPOI(id: $0.id, name: $0.rideName, coordinate: $0.coordinate, kind: .dining)
        }
        let items = ParkPOIClustering.cluster(pois, region: r, viewport: viewport)

        XCTAssertEqual(clusters(items).count, 1, "overlapping pins must merge so a tap can't hit the wrong one")
        XCTAssertEqual(clusters(items).first?.count, 2)
    }

    func testAlwaysShownPinIsNeverMergedAndDrawsOnTop() {
        let r = region()
        var headliner = poi("headliner", latOffsetPts: 5, region: r)
        headliner.alwaysShown = true
        let items = ParkPOIClustering.cluster(
            [poi("a", latOffsetPts: 0, region: r), headliner, poi("b", latOffsetPts: 9, region: r)],
            region: r, viewport: viewport
        )
        // a and b still merge; the headliner stays a plain pin, drawn last.
        XCTAssertEqual(clusters(items).count, 1)
        XCTAssertEqual(clusters(items).first?.members.map(\.id).sorted(), ["a", "b"])
        guard case .poi(let last) = items.last else { return XCTFail("headliner should be drawn last as a pin") }
        XCTAssertEqual(last.id, "headliner")
    }

    func testPriorityOneRidesStayPinsInRealMagicKingdomData() throws {
        let annotations = MapCoordinateService().annotations(for: "magic-kingdom")
        let headliners = Set(annotations.filter {
            RideCoordinateTable.priority(for: $0.rideName, parkId: "magic-kingdom") == 1
        }.map(\.id))
        XCTAssertFalse(headliners.isEmpty)

        let r = MKCoordinateRegion(
            center: MapViewModel.defaultCenter(for: "magic-kingdom"),
            span: MKCoordinateSpan(
                latitudeDelta: MapViewModel.defaultSpan(for: "magic-kingdom"),
                longitudeDelta: MapViewModel.defaultSpan(for: "magic-kingdom") * 390 / 844
            )
        )
        let pois = annotations.map {
            ParkPOI(id: $0.id, name: $0.rideName, coordinate: $0.coordinate, kind: ParkPOIKind($0.category),
                    alwaysShown: headliners.contains($0.id))
        }
        let items = ParkPOIClustering.cluster(pois, region: r, viewport: viewport)
        let pinIDs = Set(items.compactMap { item -> String? in
            if case .poi(let poi) = item { return poi.id } else { return nil }
        })
        XCTAssertTrue(headliners.isSubset(of: pinIDs), "every priority-1 ride keeps its own pin")
        for cluster in clusters(items) {
            XCTAssertTrue(headliners.isDisjoint(with: cluster.members.map(\.id)))
        }
    }
}
