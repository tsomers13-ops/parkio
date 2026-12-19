import XCTest
import MapKit

@testable import Parkio

@MainActor
final class MapPlaceSearchTests: XCTestCase {

    private let ak = "animal-kingdom"
    private let creatureComfortsID = "Animal Kingdom|Discovery Island|Creature Comforts"

    private func akPlaces(
        pins: [MapRideAnnotation] = [],
        services: [MapRideAnnotation] = []
    ) -> [MapPlaceSearchResult] {
        MapPlaceSearch.places(parkId: ak, pins: pins, services: services)
    }

    // MARK: - The Dec 19 case: Starbucks at Animal Kingdom

    func testStarbucksFindsCreatureComfortsFirst() {
        let results = MapPlaceSearch.search("starbucks", in: akPlaces())
        XCTAssertEqual(results.first?.id, creatureComfortsID)
        XCTAssertEqual(results.first?.land, "Discovery Island")
    }

    func testTypingTheSignNameFindsIt() {
        let results = MapPlaceSearch.search("creature", in: akPlaces())
        XCTAssertEqual(results.first?.name, "Creature Comforts")
    }

    func testPlaceWithoutVerifiedCoordinateIsAreaOnly() {
        let place = akPlaces().first { $0.id == creatureComfortsID }
        XCTAssertEqual(place?.location, .areaOnly)
        XCTAssertEqual(place?.hasPin, false)
    }

    func testOnceItHasAPinItIsAPinAndListedOnce() {
        let pin = MapRideAnnotation.stub(
            id: creatureComfortsID, name: "Creature Comforts",
            lat: 28.3580, lon: -81.5900, parkId: ak, land: "Discovery Island", category: .dining
        )
        let places = akPlaces(pins: [pin])
        let matches = places.filter { $0.id == creatureComfortsID }
        XCTAssertEqual(matches.count, 1)
        XCTAssertEqual(matches.first?.hasPin, true)
        XCTAssertEqual(MapPlaceSearch.search("starbucks", in: places).first?.hasPin, true)
    }

    // MARK: - Forgiving matching

    func testApostrophesAndAccentsAreIgnored() {
        let places = akPlaces()
        XCTAssertTrue(MapPlaceSearch.search("navi", in: places).contains { $0.name == "Na'vi River Journey" })
        XCTAssertTrue(MapPlaceSearch.search("eight spoon cafe", in: places).contains { $0.name == "Eight Spoon Café" })
    }

    func testCaseIsIgnoredAndPartialWordsMatch() {
        let results = MapPlaceSearch.search("EXPED EVER", in: akPlaces())
        XCTAssertTrue(results.contains { $0.name.hasPrefix("Expedition Everest") })
    }

    func testAreaNameFindsPlacesInIt() {
        let results = MapPlaceSearch.search("discovery island", in: akPlaces())
        XCTAssertTrue(results.contains { $0.id == creatureComfortsID })
        XCTAssertTrue(results.allSatisfy { $0.land == "Discovery Island" })
    }

    func testFoodFindsDiningOnly() {
        let results = MapPlaceSearch.search("food", in: akPlaces())
        XCTAssertFalse(results.isEmpty)
        XCTAssertFalse(results.contains { $0.kindLabel == "Ride" })
    }

    func testEmptyQueryMatchesNothing() {
        XCTAssertTrue(MapPlaceSearch.search("   ", in: akPlaces()).isEmpty)
    }

    func testNoMatchReturnsEmpty() {
        XCTAssertTrue(MapPlaceSearch.search("zzzxq", in: akPlaces()).isEmpty)
    }

    // MARK: - Guest services

    func testRestroomPinIsFoundByEverydayWord() {
        let restroom = MapRideAnnotation.stub(
            id: "Animal Kingdom|Discovery Island|Restrooms near Pizzafari", name: "Restrooms near Pizzafari",
            lat: 28.3585, lon: -81.5905, parkId: ak, land: "Discovery Island", category: .restroom
        )
        let results = MapPlaceSearch.search("bathroom", in: akPlaces(services: [restroom]))
        XCTAssertEqual(results.first?.id, restroom.id)
        guard case .service(_, let category)? = results.first?.location else {
            return XCTFail("Expected a guest-service location")
        }
        XCTAssertEqual(category, .restroom)
    }

    // MARK: - Scope

    func testOnlyThisParksPlacesAreListed() {
        let otherPark = MapRideAnnotation.stub(id: "Magic Kingdom|Tomorrowland|Space Mountain",
                                               name: "Space Mountain", parkId: "magic-kingdom")
        let places = akPlaces(pins: [otherPark])
        XCTAssertFalse(places.contains { $0.id == otherPark.id })
        XCTAssertTrue(MapPlaceSearch.search("main street bakery", in: places).isEmpty)
    }

    func testComingSoonAndFestivalBoothsAreLeftOut() {
        let hidden = Set(RideMasterData.all
            .filter { $0.type == .future || $0.type == .festivalBooth }
            .map(\.stableID))
        for park in Park.allCases {
            let places = MapPlaceSearch.places(parkId: park.backendId, pins: [], services: [])
            XCTAssertTrue(places.allSatisfy { !hidden.contains($0.id) }, park.rawValue)
        }
    }

    func testEveryNicknameNamesARealPlace() {
        let ids = Set(RideMasterData.all.map(\.stableID))
        for id in MapPlaceNicknames.byID.keys {
            XCTAssertTrue(ids.contains(id), "No place with id \(id)")
        }
    }

    func testStarbucksFindsMainStreetBakeryAtMagicKingdom() {
        let places = MapPlaceSearch.places(parkId: "magic-kingdom", pins: [], services: [])
        XCTAssertEqual(MapPlaceSearch.search("starbucks", in: places).first?.name, "Main Street Bakery")
    }
}
