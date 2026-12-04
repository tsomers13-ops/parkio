import XCTest

@testable import Parkio

final class EpcotHolidayFestivalTests: XCTestCase {

    private var allItems: [HolidayFestivalItem] { EpcotHolidayFestival.booths.flatMap(\.items) }

    private func item(_ name: String, in booth: String? = nil) throws -> HolidayFestivalItem {
        let booths = EpcotHolidayFestival.booths.filter { booth == nil || $0.name == booth }
        return try XCTUnwrap(booths.flatMap(\.items).first { $0.name == name }, "missing item \(name)")
    }

    private func booth(_ name: String) throws -> HolidayFestivalBooth {
        try XCTUnwrap(EpcotHolidayFestival.booths.first { $0.name == name }, "missing booth \(name)")
    }

    private func orlando(_ y: Int, _ m: Int, _ d: Int, _ h: Int, _ min: Int = 0) -> Date {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/New_York")!
        return calendar.date(from: DateComponents(year: y, month: m, day: d, hour: h, minute: min))!
    }

    // MARK: Countries and descriptions

    func testEveryItemHasANonEmptyDescription() {
        for item in allItems {
            XCTAssertFalse((item.description ?? "").trimmingCharacters(in: .whitespaces).isEmpty, item.id)
        }
    }

    func testTheDetailTablesMatchTheMenuExactly() {
        XCTAssertEqual(Set(EpcotHolidayFestival.itemDescriptions.keys), Set(allItems.map(\.id)))
        XCTAssertEqual(EpcotHolidayFestival.itemDescriptions.count, 172)
        XCTAssertTrue(Set(EpcotHolidayFestival.boothCountries.keys).isSubset(of: Set(EpcotHolidayFestival.booths.map(\.id))))
    }

    func testTheSalmonBurgerDescription() throws {
        let burger = try XCTUnwrap(allItems.first { $0.id == "le-marche-de-noel-holiday-kitchen/burger-de-saumon" })
        XCTAssertTrue(burger.description?.contains("salmon burger") == true)
    }

    func testCountriesFollowTheDataAndOnlyTwentyOneBoothsHaveOne() throws {
        XCTAssertEqual(try booth("Shi Wasu Holiday Kitchen").country, "Japan")
        XCTAssertEqual(try booth("Le Marché de Noël Holiday Kitchen").country, "France")
        XCTAssertNil(try booth("Holiday Hearth Desserts").country)
        XCTAssertNil(try booth("Joffrey's Coffee & Tea Company").country)
        XCTAssertEqual(EpcotHolidayFestival.booths.filter { $0.country != nil }.count, 21)
    }

    func testTheHeadlineIsTheCountryAndTheSpokenNameHasBoth() throws {
        let france = try booth("Le Marché de Noël Holiday Kitchen")
        XCTAssertEqual(france.headline, "France")
        XCTAssertEqual(france.spokenName, "France, Le Marché de Noël Holiday Kitchen")
        let desserts = try booth("Holiday Hearth Desserts")
        XCTAssertEqual(desserts.headline, "Holiday Hearth Desserts")
        XCTAssertEqual(desserts.spokenName, "Holiday Hearth Desserts")
    }

    func testALocationThatRepeatsTheCountryIsDropped() {
        let repeats = HolidayFestivalBooth(id: "x", area: "World Showcase", name: "Las Posadas", location: "Mexico",
                                           mapNumber: nil, note: nil, legacyName: nil, items: [], country: "Mexico")
        XCTAssertNil(repeats.locationBelowHeadline)
        let other = HolidayFestivalBooth(id: "y", area: "World Showcase", name: "Yukon", location: "Canada Pavilion",
                                         mapNumber: nil, note: nil, legacyName: nil, items: [], country: "Canada")
        XCTAssertEqual(other.locationBelowHeadline, "Canada Pavilion")
        let none = HolidayFestivalBooth(id: "z", area: "World Showcase", name: "Z", location: "Mexico",
                                        mapNumber: nil, note: nil, legacyName: nil, items: [])
        XCTAssertEqual(none.locationBelowHeadline, "Mexico")
    }

    func testIdsNamesAndPricesAreUnchangedByTheNewFields() throws {
        let burger = try XCTUnwrap(allItems.first { $0.id == "le-marche-de-noel-holiday-kitchen/burger-de-saumon" })
        XCTAssertEqual(burger.name, "Burger de Saumon")
        let shiWasu = try booth("Shi Wasu Holiday Kitchen")
        XCTAssertEqual(shiWasu.id, "shi-wasu-holiday-kitchen")
        XCTAssertEqual(shiWasu.with(items: Array(shiWasu.items.prefix(1))).country, "Japan", "with(items:) carries the country")
    }

    // MARK: Booths

    func testThereAre32BoothsAnd172Items() {
        XCTAssertEqual(EpcotHolidayFestival.booths.count, 32)
        XCTAssertEqual(allItems.count, 172)
        XCTAssertTrue(EpcotHolidayFestival.booths.allSatisfy { !$0.items.isEmpty })
    }

    func testBoothsThatHadNoItemsBeforeAreNowIncluded() throws {
        let names = EpcotHolidayFestival.booths.map(\.name)
        XCTAssertTrue(names.contains("UK Beer Cart"))
        XCTAssertTrue(names.contains("La Poutinerie Hosted by Air Canada"))
        XCTAssertTrue(names.contains("Sommerfest"))
        XCTAssertFalse(try booth("UK Beer Cart").items.isEmpty)
    }

    func testEveryBoothIsInOneOfTheFiveAreasInOrder() {
        XCTAssertEqual(EpcotHolidayFestival.areas,
                       ["World Celebration", "World Discovery", "World Nature", "World Showcase", "Throughout the Park"])
        XCTAssertTrue(EpcotHolidayFestival.booths.allSatisfy { EpcotHolidayFestival.areas.contains($0.area) })
        XCTAssertEqual(
            EpcotHolidayFestival.areas.flatMap { EpcotHolidayFestival.booths(in: $0) }.count,
            EpcotHolidayFestival.booths.count
        )
    }

    func testBoothsKeepTheMenuDataOrder() {
        XCTAssertEqual(EpcotHolidayFestival.booths.first?.id, "experimental-prototype-cookies-of-tomorrow")
        XCTAssertEqual(EpcotHolidayFestival.booths.last?.name, "Joffrey's Coffee & Tea Company")
    }

    func testJoffreysHasFourLattesAtFourLocations() throws {
        let joffreys = try booth("Joffrey's Coffee & Tea Company")
        XCTAssertEqual(joffreys.area, "Throughout the Park")
        XCTAssertEqual(joffreys.items.count, 4)
        XCTAssertEqual(Set(joffreys.items.compactMap(\.servedAt)).count, 4)
        XCTAssertTrue(joffreys.items.allSatisfy { $0.alcohol == .optional && $0.name.hasSuffix("Latte") })
        XCTAssertTrue(try XCTUnwrap(joffreys.note).contains("four Joffrey's locations"))
        XCTAssertEqual(try item("Sugar Sleigh Bells Latte").servedAt, "Near Guardians of the Galaxy: Cosmic Rewind")
    }

    func testHolidayHearthDessertsKeepsItsPopcornBucketNote() throws {
        let note = try XCTUnwrap(try booth("Holiday Hearth Desserts").note)
        XCTAssertTrue(note.contains("Figment Holiday Sweater popcorn bucket"))
    }

    func testSeasonsEatingsHasTenItemsWithBoardPrices() throws {
        let seasons = try booth("Season's Eatings")
        XCTAssertEqual(seasons.items.count, 10)
        XCTAssertEqual(try item("Holly Jolly Bánh Mì", in: "Season's Eatings").price, "$6.29")
        XCTAssertEqual(try item("Seasonal Red Wine", in: "Season's Eatings").price, "$6.50")
    }

    func testRenamedBoothsKeepTheirOldNameForTheMigration() throws {
        XCTAssertEqual(try booth("Bavaria Holiday Kitchen").legacyName, "Bavaria")
        XCTAssertEqual(try booth("Block & Hans").legacyName, "Block and Hans")
    }

    func testBoothMapNumbersAreTheBoardsOneToTwentyTwoAndUniqueOrNil() {
        let numbers = EpcotHolidayFestival.booths.compactMap(\.mapNumber)
        XCTAssertEqual(numbers.sorted(), Array(1...22))
        XCTAssertEqual(EpcotHolidayFestival.booths.filter { $0.mapNumber == nil }.count, 10)
    }

    func testFourteenLetteredShowSpotsAToN() {
        XCTAssertEqual(EpcotHolidayFestival.showSpots.map(\.letter), "ABCDEFGHIJKLMN".map(String.init))
        XCTAssertEqual(EpcotHolidayFestival.showSpots.first { $0.letter == "G" }?.name, "Candlelight Processional")
    }

    // MARK: Ids

    func testEveryItemIdAndBoothIdIsUnique() {
        XCTAssertEqual(Set(allItems.map(\.id)).count, allItems.count)
        XCTAssertEqual(Set(EpcotHolidayFestival.booths.map(\.id)).count, EpcotHolidayFestival.booths.count)
    }

    func testTheSameItemNameInTwoBoothsGetsTwoIds() {
        let cocoa = EpcotHolidayFestival.booths.flatMap { b in
            b.items.filter { $0.name == "Hot Cocoa (non-alcoholic)" }
        }
        XCTAssertGreaterThanOrEqual(cocoa.count, 3)
        XCTAssertEqual(Set(cocoa.map(\.id)).count, cocoa.count)
        let flights = allItems.filter { $0.name == "Beer Flight" || $0.name == "Hard Cider Flight" }
        XCTAssertGreaterThan(flights.count, 2)
        XCTAssertEqual(Set(flights.map(\.id)).count, flights.count)
    }

    // MARK: Prices

    func testEveryItemHasAPriceStartingWithADollarSign() {
        for item in allItems { XCTAssertTrue(item.price.hasPrefix("$"), "\(item.name) has no price") }
    }

    func testPricesAreCopiedAsWritten() throws {
        XCTAssertEqual(try item("Prototype Cookie").price, "$4.99")
        XCTAssertEqual(try item("Possmann Pure Hard Cider").price, "$6.25/$9.75")
        XCTAssertEqual(try item("Mistletoe Margarita").price, "$17")
        XCTAssertEqual(try item("Frozen Joffrey's Coffee").price,
                       "$5.29 (non-alcoholic) or $14.75 (with maple whiskey)")
    }

    // MARK: Tags

    func testPlantBasedItemsAreExactlyTheOnesTheMenuDataMarks() {
        XCTAssertEqual(Set(allItems.filter(\.plantBased).map(\.name)), [
            "Cranberry-Oatmeal Cookie", "Fire-roasted Chestnuts", "Cinnamon-glazed Cashews",
            "Cinnamon-glazed Pecans", "DOLE Whip Raspberry in a Waffle Cone", "Ras el Hanout Cauliflower Bowl",
            "Potato Latkes", "Pani Puri", "Mango Mousse Cup",
        ])
    }

    func testCookieStrollItemsAreExactlyTheNineTheMenuDataMarks() {
        XCTAssertEqual(Set(allItems.filter(\.cookieStroll).map(\.name)), [
            "Ginger-Molasses Cookie", "Cranberry-Oatmeal Cookie", "Christmas Sugar Cookie",
            "Hazelnut Linzer Cookie", "Chocolate Cookie", "Mickey-shaped Almond Black and White Cookie",
            "Raspberry-Walnut Rugelach", "Maple Leaf Shortbread Cookie", "Coffee-Mocha Cookie",
        ])
        XCTAssertEqual(allItems.filter(\.cookieStroll).count, 9)
    }

    func testDrinksThePassportMarksAsAlcoholicAreNowTwentyOnePlus() throws {
        for name in ["Japanese Punch", "Phoenix Lantern", "Peach of Longevity", "Melon Breeze"] {
            XCTAssertTrue(try item(name).isTwentyOnePlus, name)
        }
        for name in ["Yuletide Float", "Lambrusco Cloud", "Sparkling Holiday Fig Cocktail",
                     "Dubai-style Chocolate Liqueur Float", "Mistletoe Margarita", "Beer Flight"] {
            XCTAssertTrue(try item(name).isTwentyOnePlus, name)
        }
    }

    func testBlockAndHansHasOnlyTheNonAlcoholicPunch() throws {
        let block = try booth("Block & Hans")
        XCTAssertEqual(block.items.map(\.name), ["Frozen Merry Punch (non-alcoholic)"])
        XCTAssertFalse(allItems.contains { $0.name.contains("Moonshine") })
    }

    func testTwentyOnePlusOnlyWhereAlcoholIsAlwaysAndFoodIsNever() {
        for item in allItems {
            XCTAssertEqual(item.isTwentyOnePlus, item.alcohol == .always, item.name)
            if !item.isDrink { XCTAssertNotEqual(item.alcohol, .always, item.name) }
        }
    }

    func testSpiritedOptionIsNotTwentyOnePlusItself() throws {
        let coffee = try item("Frozen Joffrey's Coffee")
        XCTAssertEqual(coffee.alcohol, .optional)
        XCTAssertFalse(coffee.isTwentyOnePlus)
    }

    func testTheFourItemsDroppedFromTheMenuAreGone() {
        let names = Set(allItems.map(\.name))
        for gone in ["Regional Icewine", "Regional Red Wine", "Raspberry Sleigh sundae for Annual Passholders",
                     "Frozen Merry Punch with Ole Smoky Blackberry Moonshine"] {
            XCTAssertFalse(names.contains(gone), gone)
        }
    }

    // MARK: Dec 30 cut-off (unchanged)

    func testShownThroughTheEndOfDecember30() {
        XCTAssertTrue(EpcotHolidayFestival.isActive(on: orlando(2026, 11, 29, 12)))
        XCTAssertTrue(EpcotHolidayFestival.isActive(on: orlando(2026, 12, 30, 0, 1)))
        XCTAssertTrue(EpcotHolidayFestival.isActive(on: orlando(2026, 12, 30, 23, 59)))
    }

    func testHiddenFromDecember31() {
        XCTAssertFalse(EpcotHolidayFestival.isActive(on: orlando(2026, 12, 31, 0, 0)))
        XCTAssertFalse(EpcotHolidayFestival.isActive(on: orlando(2027, 1, 15, 12)))
    }
}
