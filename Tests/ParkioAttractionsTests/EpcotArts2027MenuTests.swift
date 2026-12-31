import XCTest

@testable import Parkio

/// The 2027 Festival of the Arts menu against what Disney published on December 29, 2026.
final class EpcotArts2027MenuTests: XCTestCase {

    private let festival = Festival.epcotArts2027
    private var allItems: [FestivalItem] { festival.booths.flatMap(\.items) }

    private func booth(_ name: String) throws -> FestivalBooth {
        try XCTUnwrap(festival.booths.first { $0.name == name }, "missing booth \(name)")
    }

    private func item(_ name: String) throws -> FestivalItem {
        try XCTUnwrap(allItems.first { $0.name == name }, "missing item \(name)")
    }

    // MARK: Complete

    func testThereAre31BoothsAnd139Items() {
        XCTAssertEqual(festival.booths.count, 31)
        XCTAssertEqual(allItems.count, 139)
        XCTAssertTrue(festival.booths.allSatisfy { !$0.items.isEmpty })
    }

    func testEveryBoothIsInAnAreaTheListShows() {
        XCTAssertTrue(festival.booths.allSatisfy { festival.areas.contains($0.area) })
        XCTAssertEqual(festival.areas.flatMap { festival.booths(in: $0) }.count, festival.booths.count)
        XCTAssertEqual(festival.areas.map { festival.booths(in: $0).count }, [7, 1, 1, 21, 1])
    }

    func testNoBoothHasAMapNumberBecauseThereIsNoFestivalMapYet() {
        XCTAssertTrue(festival.booths.allSatisfy { $0.mapNumber == nil })
        XCTAssertFalse(festival.hasMap)
    }

    // MARK: Ids

    func testIdsAreUniqueStartWithTheFestivalsPrefixAndBelongToTheirBooth() {
        XCTAssertEqual(Set(allItems.map(\.id)).count, allItems.count)
        XCTAssertEqual(Set(festival.booths.map(\.id)).count, festival.booths.count)
        for booth in festival.booths {
            XCTAssertTrue(booth.id.hasPrefix("arts27-"), booth.id)
            for item in booth.items { XCTAssertTrue(item.id.hasPrefix(booth.id + "/"), item.id) }
        }
    }

    // MARK: Descriptions and countries

    func testTheDetailTablesMatchTheMenuExactly() {
        XCTAssertEqual(Set(EpcotArts2027.itemDescriptions.keys), Set(allItems.map(\.id)))
        XCTAssertTrue(Set(EpcotArts2027.boothCountries.keys).isSubset(of: Set(festival.booths.map(\.id))))
        for item in allItems {
            XCTAssertFalse((item.description ?? "").trimmingCharacters(in: .whitespaces).isEmpty, item.id)
        }
    }

    func testCountriesAreOnTheRightBooths() throws {
        XCTAssertEqual(try booth("Goshiki").country, "Japan")
        XCTAssertEqual(try booth("L'Art de la Cuisine Française").country, "France")
        XCTAssertEqual(try booth("Pastoral Palate").country, "Germany")
        XCTAssertNil(try booth("Fictional Victuals").country)
        XCTAssertNil(try booth("Deco Delights").country)
    }

    // MARK: Prices

    func testOnlyTheNorwayCartsBolleHasNoPriceAndItSaysSo() throws {
        let unpriced = allItems.filter { !$0.price.hasPrefix("$") }
        XCTAssertEqual(unpriced.map(\.name), ["Hazelnut Praline Bolle"])
        XCTAssertEqual(unpriced.first?.price, "Price not published yet")
        XCTAssertEqual(FestivalTracker.lowerPrice(of: try XCTUnwrap(unpriced.first?.price)), 0)
        // The budget card says the totals leave it out.
        let all = FestivalTracker.allItems(booths: festival.booths)
        XCTAssertEqual(FestivalTracker.summary(of: all, entries: [:]).unpriced, 1)
    }

    func testPricesAreAsDisneyListsThem() throws {
        XCTAssertEqual(try item("Enchanted Rose").price, "$6.99")
        XCTAssertEqual(try item("Deconstructed BLT").price, "$7.49")
        XCTAssertEqual(try item("Frozen Agua de Kiwi (non-alcoholic)").price, "$5.29")
        XCTAssertEqual(try item("Mexican Craft Beer").price, "$6.50/$11.75")
        XCTAssertEqual(try item("Honey Highball").price, "$19.00")
        XCTAssertEqual(try item("Wicked Weed Brewing Blank Canvas Wheat Ale").price, "$6.25/$9.75")
        XCTAssertEqual(FestivalTracker.lowerPrice(of: try item("Indigo Impression Latte").price), 7.49)
    }

    // MARK: Tags

    func testTheEightTrailItemsAndWhereTheTrailIsRedeemed() throws {
        XCTAssertEqual(Set(allItems.filter(\.onTrail).map(\.name)), [
            "Enchanted Rose", "Figment Inspiration Pop", "Popcorn, Popcorn Chicken and Waffles",
            "Fruity Strawberry Liquid Nitrogen Mousse", "Deconstructed Key Lime Pie",
            "Chorizo and Potato Empanada", "Citrus-braised Beet Tartare", "Sparkling Spectacle Gâteau",
        ])
        XCTAssertEqual(festival.trail?.redemptionBoothID, try booth("Deco Delights").id)
    }

    func testPlantBasedItemsAreExactlyTheOnesDisneyMarks() {
        XCTAssertEqual(Set(allItems.filter(\.plantBased).map(\.name)), [
            "Savannah Fries", "Shakshuka", "Ras el Hanout Cauliflower Bowl",
            "Wild Mushroom Risotto", "Citrus-braised Beet Tartare",
        ])
    }

    func testAlcoholIsOnlyOnDrinksAndTheTwoVersionsOfADrinkDiffer() throws {
        for item in allItems where !item.isDrink { XCTAssertEqual(item.alcohol, .none, item.name) }
        for item in allItems where item.name.contains("(non-alcoholic)") {
            XCTAssertTrue(item.isDrink, item.name)
            XCTAssertEqual(item.alcohol, .none, item.name)
        }
        for name in ["Deconstructed Breakfast Milkshake with whiskey", "Symphony of Joy", "Northern Lavender Mule",
                     "Silk River Hard Lemonade", "Beer Flight", "Yuzu-Pineapple Punch"] {
            XCTAssertTrue(try item(name).isTwentyOnePlus, name)
        }
        XCTAssertFalse(try item("Mango-Coco Bubble Milk Tea").isTwentyOnePlus)
    }

    func testJoffreysHasFourDrinksAtFourLocations() throws {
        let joffreys = try booth("Joffrey's Coffee & Tea Company")
        XCTAssertEqual(joffreys.items.count, 4)
        XCTAssertEqual(Set(joffreys.items.compactMap(\.servedAt)).count, 4)
        XCTAssertTrue(joffreys.items.allSatisfy { $0.alcohol == .optional })
    }

    func testEveryFilterFindsSomething() {
        XCTAssertEqual(festival.filters, FestivalFilter.allCases)
        XCTAssertEqual(FestivalFilter.trail.title(at: festival), "Cuisine Walk")
        XCTAssertEqual(FestivalFilter.trail.systemImage(at: festival), "paintpalette.fill")
        XCTAssertEqual(FestivalFilter.wished.systemImage(at: festival), "bookmark.fill")
        XCTAssertEqual(festival.contentsLabel, "Food & drink")
    }
}
