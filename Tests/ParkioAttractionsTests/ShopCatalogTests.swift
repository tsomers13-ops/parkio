// ShopCatalogTests.swift — Shopping has shops in every park, and they can go on My Day.

import XCTest
@testable import Parkio

@MainActor
final class ShopCatalogTests: XCTestCase {

    func testEveryParkHasItsShops() {
        let counts = Dictionary(uniqueKeysWithValues: Park.allCases.map { ($0, ShopMasterData.shops(for: $0).count) })
        XCTAssertEqual(counts, [.disneyland: 42, .californiaAdventure: 23, .magicKingdom: 26, .animalKingdom: 13,
                                .epcot: 27, .hollywoodStudios: 21])
        XCTAssertEqual(ShopMasterData.all.count, counts.values.reduce(0, +))
    }

    /// The list groups by the park's lands, so a shop in any other land would never show.
    func testEveryShopIsInALandOfItsPark() {
        for shop in ShopMasterData.all {
            XCTAssertTrue(shop.park.lands.contains(shop.land), shop.stableID)
        }
    }

    func testNoShopIsListedTwiceOrIsAlsoARideOrRestaurant() {
        let ids = ShopMasterData.all.map(\.stableID)
        XCTAssertEqual(Dictionary(grouping: ids, by: { $0 }).filter { $0.value.count > 1 }.keys.sorted(), [])
        XCTAssertEqual(Set(ids).intersection(RideMasterData.all.map(\.stableID)), [])
        // The same place under a different land would get past the check above.
        for park in Park.allCases {
            let places = Set(RideMasterData.all.filter { $0.park == park }.map { $0.name.lowercased() })
            let both = ShopMasterData.shops(for: park).filter { places.contains($0.name.lowercased()) }
            XCTAssertEqual(both.map(\.name), [], "\(park)")
        }
    }

    /// Two shops can share a name only in different lands, as The Mad Hatter does.
    func testBothMadHattersAreListed() {
        let hatters = ShopMasterData.shops(for: .disneyland).filter { $0.name == "The Mad Hatter" }
        XCTAssertEqual(hatters.map(\.land), ["Main Street, U.S.A.", "Fantasyland"])
    }

    func testAShopHasAPinExactlyWhenItSaysSo() {
        for shop in ShopMasterData.all {
            let pin = MapCoordinateService.shared.annotation(forRideId: shop.stableID, parkId: shop.parkId)
            XCTAssertEqual(pin != nil, shop.shouldAppearOnMap, shop.stableID)
            if let pin {
                XCTAssertEqual(pin.category, .shopping, shop.stableID)
                XCTAssertEqual(pin.rideName, shop.name)
            }
        }
    }

    func testAShopInAnyParkGoesOnTodayAndOnAPlannedDay() throws {
        let url = FileManager.default.temporaryDirectory.appending(path: "Shops-\(UUID().uuidString).json")
        let days = url.deletingLastPathComponent()
            .appending(path: url.deletingPathExtension().lastPathComponent + "-days.json")
        defer {
            try? FileManager.default.removeItem(at: url)
            try? FileManager.default.removeItem(at: days)
        }
        let trip = "\(Calendar(identifier: .gregorian).component(.year, from: Date()) + 1)-01-06"
        let store = MyDayStore(saveURL: url)
        for park in Park.allCases {
            let shop = try XCTUnwrap(ShopMasterData.shops(for: park).first, "\(park)")
            let target = PlanTarget(shop: shop)
            for day in [nil, trip] {
                XCTAssertTrue(store.add(target, on: day), "\(park)")
                XCTAssertFalse(store.add(target, on: day), "\(shop.name) was added twice")
                let item = try XCTUnwrap(store.items(on: day).last)
                XCTAssertEqual(item.title, shop.name)
                XCTAssertEqual(item.type, .shopping)
                XCTAssertEqual(item.land, shop.land)
                XCTAssertEqual(item.parkId, park.backendId)
            }
        }
        // Still there, and still shops, after the app is opened again.
        let reopened = MyDayStore(saveURL: url)
        XCTAssertEqual(reopened.items.map(\.type), Array(repeating: .shopping, count: Park.allCases.count))
        XCTAssertEqual(reopened.items(on: trip).count, Park.allCases.count)
    }

    // MARK: My Day's add page

    func testTheAddPageOffersEveryShopInEveryPark() throws {
        XCTAssertEqual(PlanCatalog.categories, [.rides, .dining, .shows, .characters, .shops])
        for park in Park.allCases {
            let choices = PlanCatalog.choices(.shops, park: park)
            XCTAssertEqual(choices.map(\.id).sorted(), ShopMasterData.shops(for: park).map(\.stableID).sorted(), "\(park)")
            for choice in choices {
                let item = PlanCatalog.item(choice, .shops, park: park)
                XCTAssertEqual(item.type, .shopping)
                XCTAssertEqual(item.land, choice.land)
                XCTAssertEqual(item.parkId, park.backendId)
                // The same item the shop's own page adds, so neither page offers it twice.
                XCTAssertEqual(item.rideId, choice.stableID)
                XCTAssertNotNil(PlanCatalog.existing(choice, .shops, in: [item]))
            }
            for kind in PlanCatalog.categories where kind != .shops {
                XCTAssertTrue(Set(PlanCatalog.choices(kind, park: park).map(\.id)).isDisjoint(with: choices.map(\.id)),
                              "a shop is under \(kind) in \(park)")
            }
        }
    }

    /// All Attractions is a list of rides, shows and restaurants, with no shops to show.
    func testAllAttractionsHasNoShopsChip() {
        XCTAssertEqual(Set(AttractionCategoryFilter.allCases).subtracting(AttractionCategoryFilter.listed), [.shops])
    }

    func testShopsAreFoundByNameLandOrKind() {
        let shops = PlanCatalog.choices(.shops, park: .disneyland)
        XCTAssertEqual(PlanCatalog.filter(shops, query: "star trader").map(\.name), ["The Star Trader"])
        XCTAssertTrue(PlanCatalog.filter(shops, query: "fantasyland").allSatisfy { $0.land == "Fantasyland" })
        XCTAssertTrue(PlanCatalog.filter(shops, query: "confectionery").map(\.name).contains("Candy Palace and Candy Kitchen"))
    }

    func testShoppingIsAShopAThingOrBoth() throws {
        let shop = try XCTUnwrap(PlanCatalog.choices(.shops, park: .disneyland).first { $0.name == "The Star Trader" })
        let place = try XCTUnwrap(PlanCatalog.item(" ", at: shop, .shops, location: "", park: .disneyland))
        XCTAssertEqual(place.title, "The Star Trader")
        XCTAssertEqual(place.land, "Tomorrowland")

        let both = try XCTUnwrap(PlanCatalog.item("Ears", at: shop, .shops, location: "", park: .disneyland))
        XCTAssertEqual(both.title, "Ears at The Star Trader")
        XCTAssertEqual(both.type, .shopping)
        XCTAssertEqual(both.rideId, shop.stableID)

        let thing = try XCTUnwrap(PlanCatalog.item("Ears", at: nil, .shops, location: "Main Street", park: .disneyland))
        XCTAssertEqual(thing.title, "Ears")
        XCTAssertEqual(thing.type, .shopping)
        XCTAssertEqual(thing.land, "Main Street")
        XCTAssertNil(thing.rideId)

        XCTAssertNil(PlanCatalog.item("", at: nil, .shops, location: "Main Street", park: .disneyland))
    }
}
