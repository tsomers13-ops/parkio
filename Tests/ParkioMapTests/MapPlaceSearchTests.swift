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

    // MARK: - Starbucks venues: one per park, "(Starbucks)" shown after the name

    private let starbucksVenues: [(park: String, id: String, name: String)] = [
        ("magic-kingdom",     "Magic Kingdom|Main Street, U.S.A.|Main Street Bakery",   "Main Street Bakery"),
        ("epcot",             "EPCOT|World Celebration|Connections Eatery",             "Connections Eatery"),
        ("hollywood-studios", "Hollywood Studios|Hollywood Boulevard|Trolley Car Café", "Trolley Car Café"),
        ("animal-kingdom",    "Animal Kingdom|Discovery Island|Creature Comforts",      "Creature Comforts"),
    ]

    func testSearchingStarbucksFindsTheVenueInEachPark() {
        for venue in starbucksVenues {
            let places = MapPlaceSearch.places(parkId: venue.park, pins: [], services: [])
            let results = MapPlaceSearch.search("starbucks", in: places)
            XCTAssertEqual(results.first?.id, venue.id, "starbucks in \(venue.park)")
            XCTAssertEqual(results.first?.name, venue.name, venue.park)
        }
    }

    func testStarbucksVenuesShowTheSuffixButKeepTheirNameAndID() {
        for venue in starbucksVenues {
            let places = MapPlaceSearch.places(parkId: venue.park, pins: [], services: [])
            let place = places.first { $0.id == venue.id }
            XCTAssertEqual(place?.displayName, "\(venue.name) (Starbucks)", venue.park)
            XCTAssertEqual(place?.name, venue.name, "the stored name must not change")
            XCTAssertEqual(VenueDisplayName.text(venue.name, id: venue.id), "\(venue.name) (Starbucks)")
        }
    }

    func testOtherVenuesAreNotRenamed() {
        XCTAssertEqual(VenueDisplayName.text("Backlot Express", id: "Hollywood Studios|Echo Lake|Backlot Express"),
                       "Backlot Express")
        // Same name at another park is a different id: no suffix.
        XCTAssertEqual(VenueDisplayName.text("Creature Comforts", id: "Magic Kingdom|Main Street, U.S.A.|Creature Comforts"),
                       "Creature Comforts")
    }

    func testEveryStarbucksVenueIsARealPlaceWithAStarbucksNickname() {
        let ids = Set(RideMasterData.all.map(\.stableID))
        for id in VenueDisplayName.starbucksIDs {
            XCTAssertTrue(ids.contains(id), "No place with id \(id)")
            XCTAssertTrue(MapPlaceNicknames.nicknames(for: id).contains("Starbucks"), "\(id) has no Starbucks nickname")
        }
        XCTAssertEqual(VenueDisplayName.starbucksIDs.count, 4)
    }

    // MARK: - Pins from ThemeParks.wiki: Main Street Bakery and Trolley Car Café

    private let mainStreetBakeryID = "Magic Kingdom|Main Street, U.S.A.|Main Street Bakery"
    private let trolleyCarCafeID   = "Hollywood Studios|Hollywood Boulevard|Trolley Car Café"

    private func pins(_ parkId: String) -> [MapRideAnnotation] {
        MapCoordinateService().annotations(for: parkId)
    }

    func testMainStreetBakeryHasAPinAtTheWikiCoordinate() throws {
        let pin = try XCTUnwrap(pins("magic-kingdom").first { $0.id == mainStreetBakeryID })
        XCTAssertEqual(pin.latitude, 28.4177866, accuracy: 1e-7)
        XCTAssertEqual(pin.longitude, -81.5811299, accuracy: 1e-7)
        XCTAssertEqual(pin.category, .dining)
        XCTAssertTrue(pin.coordinate.isValid)
        XCTAssertEqual(pin.entityId, "f4701c11-ba71-4437-a047-759a7935ab49")
        let master = RideMasterData.all.first { $0.stableID == mainStreetBakeryID }
        XCTAssertEqual(master?.themeparksEntityId, "f4701c11-ba71-4437-a047-759a7935ab49")
    }

    func testTrolleyCarCafeHasAPinAndTheWikiEntityID() throws {
        let pin = try XCTUnwrap(pins("hollywood-studios").first { $0.id == trolleyCarCafeID })
        XCTAssertEqual(pin.latitude, 28.357767, accuracy: 1e-7)
        XCTAssertEqual(pin.longitude, -81.559604, accuracy: 1e-7)
        XCTAssertEqual(pin.category, .dining)
        XCTAssertEqual(pin.entityId, "f27c4d19-bfb4-42c6-a73b-ac474676a806")
        let master = RideMasterData.all.first { $0.stableID == trolleyCarCafeID }
        XCTAssertEqual(master?.themeparksEntityId, "f27c4d19-bfb4-42c6-a73b-ac474676a806")
        XCTAssertEqual(master?.land, "Hollywood Boulevard")
    }

    func testStarbucksSearchSelectsThePinnedPlaceAtMagicKingdomAndHollywoodStudios() {
        for (park, id) in [("magic-kingdom", mainStreetBakeryID), ("hollywood-studios", trolleyCarCafeID)] {
            let places = MapPlaceSearch.places(parkId: park, pins: pins(park), services: [])
            let first = MapPlaceSearch.search("starbucks", in: places).first
            XCTAssertEqual(first?.id, id, park)
            XCTAssertEqual(first?.hasPin, true, "\(park): the result must be the pinned place")
            XCTAssertEqual(places.filter { $0.id == id }.count, 1, "\(park): listed once")
            if case .pin = first?.location {} else { XCTFail("\(park): expected a .pin location") }
        }
    }

    func testCreatureComfortsStillHasNoPin() {
        // ThemeParks.wiki doesn't list it; no coordinate is invented.
        XCTAssertNil(pins("animal-kingdom").first { $0.id == creatureComfortsID })
        let places = MapPlaceSearch.places(parkId: ak, pins: pins(ak), services: [])
        XCTAssertEqual(places.first { $0.id == creatureComfortsID }?.location, .areaOnly)
    }

    func testStarbucksVenuesWithNoPinSuppliedAreListedByArea() {
        // With no pins passed in, every venue falls back to its area; nothing is invented.
        for venue in starbucksVenues {
            let places = MapPlaceSearch.places(parkId: venue.park, pins: [], services: [])
            XCTAssertEqual(places.first { $0.id == venue.id }?.location, .areaOnly, venue.park)
        }
    }

    func testDisneylandAndCaliforniaAdventureStarbucksStillWork() {
        for (park, name) in [("disneyland", "Market House"),
                             ("california-adventure", "Fiddler, Fifer & Practical Cafe")] {
            let places = MapPlaceSearch.places(parkId: park, pins: [], services: [])
            XCTAssertEqual(MapPlaceSearch.search("starbucks", in: places).first?.name, name, park)
        }
    }
}
