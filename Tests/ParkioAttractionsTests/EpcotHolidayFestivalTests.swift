import XCTest

@testable import Parkio

final class EpcotHolidayFestivalTests: XCTestCase {

    private func item(_ name: String) throws -> HolidayFestivalItem {
        try XCTUnwrap(
            EpcotHolidayFestival.booths.flatMap(\.items).first { $0.name == name },
            "missing item \(name)"
        )
    }

    private func booth(_ name: String) throws -> HolidayFestivalBooth {
        try XCTUnwrap(EpcotHolidayFestival.booths.first { $0.name == name }, "missing booth \(name)")
    }

    private func orlando(_ y: Int, _ m: Int, _ d: Int, _ h: Int, _ min: Int = 0) -> Date {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/New_York")!
        return calendar.date(from: DateComponents(year: y, month: m, day: d, hour: h, minute: min))!
    }

    // MARK: Booths

    func testThereAre29BoothsAndEveryOneHasItems() {
        // 30 in the guide, less UK Beer Cart and La Poutinerie, plus Joffrey's.
        XCTAssertEqual(EpcotHolidayFestival.booths.count, 29)
        XCTAssertTrue(EpcotHolidayFestival.booths.allSatisfy { !$0.items.isEmpty })
    }

    func testBoothsWithNoHolidayItemsAreLeftOut() {
        let names = EpcotHolidayFestival.booths.map(\.name)
        XCTAssertFalse(names.contains("UK Beer Cart"))
        XCTAssertFalse(names.contains("La Poutinerie Hosted by Air Canada"))
    }

    func testEveryBoothIsInOneOfTheFiveAreas() {
        XCTAssertTrue(EpcotHolidayFestival.booths.allSatisfy { EpcotHolidayFestival.areas.contains($0.area) })
        XCTAssertEqual(
            EpcotHolidayFestival.areas.flatMap { EpcotHolidayFestival.booths(in: $0) }.count,
            EpcotHolidayFestival.booths.count
        )
    }

    func testJoffreysIsOneBoothWithThreeLocations() throws {
        let joffreys = try booth("Joffrey's Coffee & Tea Company")
        XCTAssertEqual(joffreys.area, "Throughout the Park")
        XCTAssertEqual(joffreys.items.map(\.name),
                       ["Mallow Drop Latte", "Sugar Sleigh Bells Latte", "Candy Cane Latte"])
        XCTAssertEqual(joffreys.items.compactMap(\.servedAt),
                       ["The American Adventure", "World Discovery", "Near Disney Traders"])
        XCTAssertTrue(joffreys.items.allSatisfy {
            $0.price == "$7.49 non-alcoholic or $15.99 with Baileys, hot or iced"
        })
    }

    // MARK: Prices are copied as written

    func testSinglePricesAreExact() throws {
        XCTAssertEqual(try item("Prototype Cookie").price, "$4.99")
        XCTAssertEqual(try item("Mistletoe Margarita").price, "$17")
        XCTAssertEqual(try item("Pork Schnitzel").price, "$6.99")
    }

    func testTwoPricesAreKeptAsWritten() throws {
        XCTAssertEqual(try item("Possmann Pure Hard Cider").price, "$6.29/$9.75")
        XCTAssertEqual(try item("Frozen Joffrey's Coffee").price,
                       "$5.29 (non-alcoholic) or $14.75 (with maple whiskey)")
        XCTAssertEqual(try item("Chocolate-Peppermint Shake").price,
                       "$12.50 (with whipped cream vodka) or $5.29 (non-alcoholic)")
    }

    func testOddPricesAreKeptAsWritten() throws {
        XCTAssertEqual(
            try item("Hot Cocoa with Baileys, Buffalo Trace Bourbon Cream, or Skrewball").price,
            "$12.25 to $15.50"
        )
        XCTAssertEqual(try item("Beer Flight").price, "$13.50")
        XCTAssertEqual(try item("Raspberry Sleigh sundae for Annual Passholders").price, "$7.99")
    }

    func testEveryItemHasAPrice() {
        for item in EpcotHolidayFestival.booths.flatMap(\.items) {
            XCTAssertTrue(item.price.hasPrefix("$"), "\(item.name) has no price")
        }
    }

    // MARK: Tags

    func testOnlyTheCranberryCookieIsPlantBased() {
        let plant = EpcotHolidayFestival.booths.flatMap(\.items).filter(\.plantBased)
        XCTAssertEqual(plant.map(\.name), ["Cranberry-Oatmeal Cookie"])
    }

    func testItemsNamedByTheOwnerAreTwentyOnePlus() throws {
        for name in ["Yuletide Float", "Lambrusco Cloud", "Sparkling Holiday Fig Cocktail",
                     "Dubai-style Chocolate Liqueur Float"] {
            XCTAssertTrue(try item(name).isTwentyOnePlus, name)
        }
    }

    func testItemsWhoseNameSaysAlcoholAreTwentyOnePlus() throws {
        for name in ["Mistletoe Margarita", "Lychee Martini", "Possmann Pure Hard Cider",
                     "Glühwein", "Chocolate Nigori Sake", "Beer Flight", "Regional Icewine",
                     "Frozen Merry Punch with Ole Smoky Blackberry Moonshine"] {
            XCTAssertTrue(try item(name).isTwentyOnePlus, name)
        }
    }

    func testItemsThatDoNotSayAlcoholAreNotMarked() throws {
        for name in ["Peach of Longevity", "Phoenix Lantern", "Melon Breeze",
                     "Hot Cocoa (non-alcoholic)", "Frozen Merry Punch (non-alcoholic)",
                     "Festive Flight (three non-alcoholic hot cocoas)"] {
            XCTAssertEqual(try item(name).alcohol, .none, name)
        }
    }

    func testSpiritedOptionIsMarkedAsAnOptionNotAsTwentyOnePlus() throws {
        let coffee = try item("Frozen Joffrey's Coffee")
        XCTAssertEqual(coffee.alcohol, .optional)
        XCTAssertFalse(coffee.isTwentyOnePlus)
    }

    func testFoodIsNeverTwentyOnePlus() {
        XCTAssertTrue(EpcotHolidayFestival.booths.flatMap(\.items)
            .filter { !$0.isDrink }.allSatisfy { $0.alcohol == .none })
    }

    // MARK: Dec 30 cut-off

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
