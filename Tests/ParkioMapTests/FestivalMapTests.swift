import XCTest
import SwiftData
import CoreLocation

@testable import Parkio

@MainActor
final class FestivalMapTests: XCTestCase {

    private let pins = FestivalMap.pins(for: .sample)

    private var boothPins: [FestivalMapPin] {
        pins.filter { if case .booth = $0.kind { return true } else { return false } }
    }
    private var showPins: [FestivalMapPin] {
        pins.filter { if case .show = $0.kind { return true } else { return false } }
    }

    private func orlando(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 12, _ min: Int = 0) -> Date {
        Festival.orlando.date(from: DateComponents(year: y, month: m, day: d, hour: h, minute: min))!
    }

    private func mapVM(parkId: String) throws -> MapViewModel {
        let schema = Schema([Ride.self, RideLog.self, WaitTimeCache.self])
        let container = try ModelContainer(
            for: schema, configurations: ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        )
        return MapViewModel(parkId: parkId, waitTimeVM: WaitTimeViewModel(container: container))
    }

    private func meters(_ a: CLLocationCoordinate2D, _ b: CLLocationCoordinate2D) -> Double {
        CLLocation(latitude: a.latitude, longitude: a.longitude)
            .distance(from: CLLocation(latitude: b.latitude, longitude: b.longitude))
    }

    // MARK: Pins

    func testEveryBoothAndShowSpotHasAPin() {
        XCTAssertEqual(boothPins.count, 32)
        XCTAssertEqual(showPins.count, 14)
        XCTAssertEqual(Set(pins.map(\.id)).count, pins.count, "pin ids must be unique")
    }

    func testTwentyTwoBoothPinsCarryTheBoardsNumbersAndTenAreUnnumbered() {
        let numbers = boothPins.compactMap(\.label).compactMap(Int.init)
        XCTAssertEqual(numbers.sorted(), Array(1...22))
        XCTAssertEqual(boothPins.filter { $0.label == nil }.count, 10)
        let unnumbered = Set(boothPins.filter { $0.label == nil }.map(\.name))
        for name in ["Connections Café", "Connections Eatery", "Sunshine Seasons", "Norway Cart", "Sommerfest",
                     "Regal Eagle Smokehouse", "Block & Hans", "UK Beer Cart", "Joffrey's Coffee & Tea Company"] {
            XCTAssertTrue(unnumbered.contains(name), name)
        }
    }

    func testBoothNumbersMatchTheBoard() throws {
        func number(_ name: String) throws -> String? {
            try XCTUnwrap(boothPins.first { $0.name == name }, name).label
        }
        XCTAssertEqual(try number("Refreshment Station Hosted by Coca-Cola"), "1")
        XCTAssertEqual(try number("Holiday Hearth Desserts"), "2")
        XCTAssertEqual(try number("Mele Kalikimaka Holiday Kitchen"), "17")
        XCTAssertEqual(try number("Season's Eatings"), "21")
        XCTAssertEqual(try number("Experimental Prototype Cookies of Tomorrow"), "22")
    }

    func testShowPinsAreLetteredAToN() {
        XCTAssertEqual(showPins.compactMap(\.label), "ABCDEFGHIJKLMN".map(String.init))
    }

    func testAllPinsSitInsideEpcot() {
        for pin in pins {
            XCTAssertTrue((28.366...28.376).contains(pin.coordinate.latitude), "\(pin.name) lat \(pin.coordinate.latitude)")
            XCTAssertTrue((-81.556 ... -81.545).contains(pin.coordinate.longitude), "\(pin.name) lon \(pin.coordinate.longitude)")
        }
    }

    /// At the default zoom one point is about 1.6 m, so pins 27 m apart are
    /// about 16 pt apart: closer than a 28 pt pin is wide, but far enough that
    /// every pin's centre (and its number) stays visible and tappable.
    func testNoTwoPinsAreCloserThan27Metres() {
        for (index, a) in pins.enumerated() {
            for b in pins[(index + 1)...] {
                XCTAssertGreaterThanOrEqual(meters(a.coordinate, b.coordinate), 27,
                                            "\(a.name) and \(b.name) are too close to tap apart")
            }
        }
    }

    func testTheWorldShowcaseBoothsRunClockwiseFromMexicoToCanada() throws {
        // On a north-up map Mexico (4) is in the north-east and Canada (15) in
        // the north-west; the pins in between (5…14) cross the east and south
        // before climbing the west side.
        func pin(_ number: String) throws -> CLLocationCoordinate2D {
            try XCTUnwrap(boothPins.first { $0.label == number }).coordinate
        }
        XCTAssertGreaterThan(try pin("4").longitude, try pin("15").longitude, "Mexico is east of Canada")
        XCTAssertGreaterThan(try pin("4").latitude, try pin("9").latitude, "Mexico is north of The American Adventure")
        XCTAssertLessThan(try pin("9").latitude, try pin("5").latitude, "the south is below China")
        XCTAssertLessThan(try pin("12").longitude, try pin("9").longitude, "Morocco is west of The American Adventure")
        // Booth 10 is toward Japan from booth 9.
        XCTAssertLessThan(try pin("10").longitude, try pin("9").longitude)
    }

    func testCandlelightIsAtAmericaGardensTheatreAndJoyfulAtCommuniCore() throws {
        let venues = FestivalMap.venueCoordinates()
        let g = try XCTUnwrap(showPins.first { $0.label == "G" })
        XCTAssertLessThan(meters(g.coordinate, try XCTUnwrap(venues["The American Adventure"])), 60)
        let m = try XCTUnwrap(showPins.first { $0.label == "M" })
        XCTAssertLessThan(meters(m.coordinate, try XCTUnwrap(venues["Guest Relations — World Celebration"])), 60)
    }

    func testPinsAnchoredOnTheirOwnVenueAreExactAndTheRestAreListedAsEstimates() {
        let exact = Set(pins.filter(\.exact).map(\.name))
        XCTAssertTrue(exact.contains("Sommerfest"))
        XCTAssertTrue(exact.contains("Block & Hans"))
        XCTAssertFalse(exact.contains("Season's Eatings"))
        let estimated = FestivalMap.estimatedPinNames(for: .sample)
        XCTAssertEqual(estimated.count, pins.count - exact.count)
        XCTAssertTrue(estimated.contains("Season's Eatings"))
        XCTAssertTrue(estimated.contains("G · Candlelight Processional"))
    }

    func testEveryShowSpotLinksToItsEntertainmentEntry() throws {
        for spot in Festival.sample.showSpots {
            XCTAssertNotNil(Festival.sample.showEntry(for: spot), "no entry for \(spot.letter) \(spot.name)")
        }
        let candlelight = try XCTUnwrap(Festival.sample.showEntry(for: try XCTUnwrap(Festival.sample.showSpots.first { $0.letter == "G" })))
        XCTAssertNotNil(candlelight.section?.queueNote)
        let goofy = try XCTUnwrap(Festival.sample.showEntry(for: try XCTUnwrap(Festival.sample.showSpots.first { $0.letter == "A" })))
        XCTAssertTrue(goofy.title.hasPrefix("Goofy as Santa"))
    }

    func testFestivalPinIdsAreRecognised() throws {
        XCTAssertTrue(pins.allSatisfy { FestivalMap.isFestivalPinID($0.id) })
        XCTAssertFalse(FestivalMap.isFestivalPinID("EPCOT|World Showcase|Spice Road Table"))
    }

    // MARK: The Festival chip: where and when it appears

    func testChipIsOfferedOnlyAtEpcotAndOnlyDuringTheFestival() throws {
        let epcot = try mapVM(parkId: "epcot")
        epcot.festivals = [.sample]
        XCTAssertTrue(epcot.isFestivalAvailable(on: orlando(2026, 11, 29)))
        XCTAssertTrue(epcot.isFestivalAvailable(on: orlando(2026, 11, 27, 0, 0)))
        XCTAssertTrue(epcot.isFestivalAvailable(on: orlando(2026, 12, 30, 23, 59)))
        XCTAssertFalse(epcot.isFestivalAvailable(on: orlando(2026, 11, 26, 23, 59)), "before the festival")
        XCTAssertFalse(epcot.isFestivalAvailable(on: orlando(2026, 12, 31, 0, 0)), "after Dec 30, Orlando time")

        let magicKingdom = try mapVM(parkId: "magic-kingdom")
        magicKingdom.festivals = [.sample]
        XCTAssertFalse(magicKingdom.isFestivalAvailable(on: orlando(2026, 11, 29)))
    }

    func testPinsAreShownOnlyWhileTheChipIsOnAndAvailable() throws {
        let epcot = try mapVM(parkId: "epcot")
        epcot.festivals = [Festival.sample.running(around: Date())]
        XCTAssertFalse(epcot.showsFestivalPins, "off by default")
        epcot.filters.festival = true
        XCTAssertTrue(epcot.showsFestivalPins)
        XCTAssertEqual(epcot.festivalPins.count, 46)
        epcot.parkId = "magic-kingdom"
        XCTAssertFalse(epcot.showsFestivalPins, "a leftover Festival flag does nothing outside EPCOT")
    }

    /// What this version ships: no festival with a map, so no chip on any date, and a
    /// Festival filter left on does nothing.
    func testBetweenFestivalsThereIsNoChipAndNoPins() throws {
        let epcot = try mapVM(parkId: "epcot")
        epcot.festivals = Festivals.shipped
        for date in [orlando(2026, 12, 29), orlando(2026, 12, 31), orlando(2027, 1, 20)] {
            XCTAssertFalse(epcot.isFestivalAvailable(on: date))
        }
        epcot.filters.festival = true
        XCTAssertFalse(epcot.showsFestivalPins)
        XCTAssertTrue(epcot.festivalPins.isEmpty)
    }

    /// A festival with a menu but no placements has no chip; a booth without a placement,
    /// or on a place the coordinate file doesn't have, has no pin.
    func testNoPlacementMeansNoPin() throws {
        var festival = Festival.sample
        festival.boothPlacements = [
            "sommerfest": FestivalPlacement(anchors: ["Sommerfest"], exact: true),
            "uk-beer-cart": FestivalPlacement(anchors: ["No Such Place"]),
        ]
        festival.showPlacements = [:]
        XCTAssertEqual(FestivalMap.pins(for: festival).map(\.name), ["Sommerfest"])

        festival.boothPlacements = [:]
        XCTAssertFalse(festival.hasMap)
        let epcot = try mapVM(parkId: "epcot")
        epcot.festivals = [festival]
        XCTAssertFalse(epcot.isFestivalAvailable(on: orlando(2026, 12, 10)))
    }

    func testTurningTheChipOffRestoresTheDefaultFilters() throws {
        let epcot = try mapVM(parkId: "epcot")
        XCTAssertTrue(epcot.filters.isDefault)
        epcot.filters.festival = true
        XCTAssertFalse(epcot.filters.isDefault)
        epcot.filters.festival = false
        XCTAssertTrue(epcot.filters.isDefault)
    }

    // MARK: Sheet rule: rides log, venues don't

    func testOnlyRideLikeCategoriesHaveALogRideButtonAndLiveWait() {
        for category in [RideCategory.thrill, .family, .kiddie, .darkRide, .waterRide, .show, .characterMeet, .transport] {
            XCTAssertTrue(category.isRideLike, category.rawValue)
        }
        for category in [RideCategory.dining, .shopping, .restroom, .firstAid, .guestRelations, .babyCare,
                         .lockers, .atm, .accessibilityService, .unknown] {
            XCTAssertFalse(category.isRideLike, category.rawValue)
        }
    }

    func testVenueTypeLabels() {
        XCTAssertEqual(RideCategory.dining.venueTypeLabel, "Dining")
        XCTAssertEqual(RideCategory.shopping.venueTypeLabel, "Shop")
    }

    func testEveryEpcotDiningPinIsANonRideSoItsSheetHasNoLogRide() {
        let dining = MapCoordinateService().annotations(for: "epcot").filter { $0.category == .dining }
        XCTAssertFalse(dining.isEmpty)
        XCTAssertTrue(dining.contains { $0.rideName == "L'Artisan des Glaces" })
        XCTAssertTrue(dining.allSatisfy { !$0.category.isRideLike })
    }

    // MARK: - Fit all pins, count bubbles

    private let phone = ParkMapCoverage(width: 390, height: 844, top: 120, bottom: 200)

    func testFitRegionContainsEveryFestivalPinInTheClearArea() throws {
        let region = try XCTUnwrap(ParkMapFraming.fit(points: pins.map(\.coordinate), coverage: phone))
        let space = ParkScreenSpace(region: region, viewport: CGSize(width: phone.width, height: phone.height))
        for pin in pins {
            let point = space.point(pin.coordinate)
            XCTAssertTrue(point.x > 0 && point.x < phone.width, "\(pin.name) is off the sides")
            XCTAssertTrue(point.y > phone.top && point.y < phone.height - phone.bottom,
                          "\(pin.name) is under the controls")
        }
    }

    func testFestivalPinsFormBubblesAtTheFitZoomAndNeverMixWithRides() throws {
        let region = try XCTUnwrap(ParkMapFraming.fit(points: pins.map(\.coordinate), coverage: phone))
        let pois = pins.map { ParkPOI(id: $0.id, name: $0.name, coordinate: $0.coordinate,
                                      kind: .festivalBooth, priority: 3) }
        let items = ParkPOIClustering.cluster(pois, region: region, viewport: CGSize(width: phone.width, height: phone.height))
        XCTAssertTrue(items.contains { if case .cluster = $0 { return true } else { return false } },
                      "some festival pins should merge at the fit zoom")
    }

    func testTappingAFestivalBubbleZoomsUntilItsPinsSeparate() throws {
        let viewport = CGSize(width: phone.width, height: phone.height)
        let region = try XCTUnwrap(ParkMapFraming.fit(points: pins.map(\.coordinate), coverage: phone))
        let pois = pins.map { ParkPOI(id: $0.id, name: $0.name, coordinate: $0.coordinate,
                                      kind: .festivalBooth, priority: 3) }
        let clusters = ParkPOIClustering.cluster(pois, region: region, viewport: viewport).compactMap { item -> ParkPOICluster? in
            if case .cluster(let c) = item { return c } else { return nil }
        }
        XCTAssertFalse(clusters.isEmpty)
        for cluster in clusters {
            // A bubble splits within a few taps, and every pin stays on screen.
            var current = region
            var members = [cluster]
            for _ in 0..<4 where !members.isEmpty {
                current = ParkPOIClustering.zoomRegion(for: members[0], from: current, viewport: viewport)
                let space = ParkScreenSpace(region: current, viewport: viewport)
                for pin in members[0].members {
                    let p = space.point(pin.coordinate)
                    XCTAssertTrue(p.x > 0 && p.x < viewport.width && p.y > 0 && p.y < viewport.height,
                                  "\(pin.name) fell off screen")
                }
                members = ParkPOIClustering.cluster(members[0].members, region: current, viewport: viewport)
                    .compactMap { item -> ParkPOICluster? in
                        if case .cluster(let c) = item { return c } else { return nil }
                    }
            }
            XCTAssertTrue(members.isEmpty, "bubble \(cluster.members.map(\.name)) did not split in four taps")
        }
    }

    /// Tapping a bubble always zooms in: even when the map is already at the
    /// readable zoom and the bubble is still showing, the next tap goes further.
    func testEveryTapOnAFestivalBubbleZoomsFurtherIn() throws {
        let viewport = CGSize(width: phone.width, height: phone.height)
        let region = try XCTUnwrap(ParkMapFraming.fit(points: pins.map(\.coordinate), coverage: phone))
        let pois = pins.map { ParkPOI(id: $0.id, name: $0.name, coordinate: $0.coordinate,
                                      kind: .festivalBooth, priority: 3) }
        let bubble = try XCTUnwrap(ParkPOIClustering.cluster(pois, region: region, viewport: viewport)
            .compactMap { item -> ParkPOICluster? in
                if case .cluster(let c) = item, c.members.contains(where: { $0.id.hasSuffix("mele-kalikimaka-holiday-kitchen") }) { return c }
                return nil
            }.first, "booth 17 should start inside a bubble at the fit zoom")

        var current = region
        var previousSpan = current.span.latitudeDelta
        for tap in 1...4 {
            current = ParkPOIClustering.zoomRegion(for: bubble, from: current, viewport: viewport)
            XCTAssertLessThan(current.span.latitudeDelta, previousSpan, "tap \(tap) did not zoom in")
            previousSpan = current.span.latitudeDelta
        }
        // And booth 17 is on its own by then.
        let after = ParkPOIClustering.cluster(bubble.members, region: current, viewport: viewport)
        XCTAssertEqual(after.count, bubble.members.count, "the bubble holding booth 17 should have split")
    }
}
