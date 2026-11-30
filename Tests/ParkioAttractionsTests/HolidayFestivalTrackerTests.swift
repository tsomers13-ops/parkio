import XCTest
import UIKit

@testable import Parkio

@MainActor
final class HolidayFestivalTrackerTests: XCTestCase {

    private let all = HolidayFestivalTracker.allItems()

    private func listItem(_ booth: String, _ name: String) throws -> FestivalListItem {
        try XCTUnwrap(all.first { $0.booth.name == booth && $0.item.name == name }, "\(booth) / \(name)")
    }

    private func entries(wished: [FestivalListItem] = [], tasted: [FestivalListItem] = [],
                         favorite: [FestivalListItem] = []) -> [String: FestivalItemJournalEntry] {
        var result: [String: FestivalItemJournalEntry] = [:]
        for item in wished   { result[item.id, default: .init()].wished = true }
        for item in tasted   { result[item.id, default: .init()].tasted = true }
        for item in favorite { result[item.id, default: .init()].favorite = true }
        return result
    }

    private func names(_ items: [FestivalListItem]) -> [String] { items.map(\.item.name) }

    // MARK: Item ids (the key saved state is stored under)

    func testEveryItemHasAUniqueStableID() {
        XCTAssertEqual(Set(all.map(\.id)).count, all.count, "two items share an id")
        XCTAssertEqual(all.count, 116)
    }

    func testIDIsBuiltFromBoothAndItemNamesOnly() throws {
        let item = try listItem("Bavaria", "Glühwein")
        XCTAssertEqual(item.id, "festival-2026|Bavaria|Glühwein")
        XCTAssertEqual(FestivalItemID.make(booth: "Bavaria", item: "Glühwein"), item.id)
    }

    func testTheSameItemNameAtTwoBoothsGetsTwoIDs() throws {
        let a = try listItem("Experimental Prototype Cookies of Tomorrow", "Hot Cocoa (non-alcoholic)")
        let b = try listItem("Holiday Hearth Desserts", "Hot Cocoa (non-alcoholic)")
        XCTAssertNotEqual(a.id, b.id)
    }

    func testAnItemServedAtSeveralLocationsIncludesTheLocationInItsID() throws {
        let latte = try listItem("Joffrey's Coffee & Tea Company", "Candy Cane Latte")
        XCTAssertEqual(latte.id, "festival-2026|Joffrey's Coffee & Tea Company|Candy Cane Latte|Near Disney Traders")
    }

    // MARK: Lower price

    func testLowerPriceUsesTheFirstOfTwoPrices() {
        XCTAssertEqual(HolidayFestivalTracker.lowerPrice(of: "$4.99"), 4.99)
        XCTAssertEqual(HolidayFestivalTracker.lowerPrice(of: "$17"), 17)
        XCTAssertEqual(HolidayFestivalTracker.lowerPrice(of: "$6.29/$9.75"), 6.29)
        XCTAssertEqual(HolidayFestivalTracker.lowerPrice(of: "$12.25 to $15.50"), 12.25)
        XCTAssertEqual(HolidayFestivalTracker.lowerPrice(of: "$5.29 (non-alcoholic) or $14.75 (with maple whiskey)"), 5.29)
        XCTAssertEqual(HolidayFestivalTracker.lowerPrice(of: "$12.50 (with whipped cream vodka) or $5.29 (non-alcoholic)"), 5.29)
        XCTAssertEqual(HolidayFestivalTracker.lowerPrice(of: "$7.49 non-alcoholic or $15.99 with Baileys, hot or iced"), 7.49)
        XCTAssertEqual(HolidayFestivalTracker.lowerPrice(of: "no price"), 0)
    }

    func testEveryItemHasANonZeroLowerPrice() {
        for item in all { XCTAssertGreaterThan(item.lowerPrice, 0, item.id) }
    }

    // MARK: Search

    func testSearchByItemName() {
        let result = HolidayFestivalTracker.filter(all, search: "schnitzel", filters: [], entries: [:])
        XCTAssertEqual(names(result), ["Pork Schnitzel"])
    }

    func testSearchByBoothNameReturnsThatBoothsItems() throws {
        let result = HolidayFestivalTracker.filter(all, search: "bavaria", filters: [], entries: [:])
        let bavaria = try XCTUnwrap(EpcotHolidayFestival.booths.first { $0.name == "Bavaria" })
        XCTAssertEqual(result.count, bavaria.items.count)
        XCTAssertTrue(result.allSatisfy { $0.booth.name == "Bavaria" })
    }

    func testSearchIgnoresCaseAndAccents() {
        XCTAssertEqual(names(HolidayFestivalTracker.filter(all, search: "GLUHWEIN", filters: [], entries: [:])), ["Glühwein"])
        XCTAssertFalse(HolidayFestivalTracker.filter(all, search: "marche de noel", filters: [], entries: [:]).isEmpty)
    }

    func testBlankSearchKeepsEverything() {
        XCTAssertEqual(HolidayFestivalTracker.filter(all, search: "  ", filters: [], entries: [:]).count, all.count)
    }

    func testSearchWithNoMatchIsEmpty() {
        XCTAssertTrue(HolidayFestivalTracker.filter(all, search: "zzzz", filters: [], entries: [:]).isEmpty)
    }

    // MARK: Filters

    func testWishedTastedAndFavoriteFilters() throws {
        let cookie = try listItem("Experimental Prototype Cookies of Tomorrow", "Prototype Cookie")
        let schnitzel = try listItem("Bavaria", "Pork Schnitzel")
        let fondue = try listItem("Bavaria", "Cheese Fondue")
        let journal = entries(wished: [cookie, schnitzel], tasted: [schnitzel], favorite: [fondue])

        func run(_ filters: Set<HolidayFestivalFilter>) -> [String] {
            names(HolidayFestivalTracker.filter(all, search: "", filters: filters, entries: journal))
        }
        XCTAssertEqual(run([.wished]), ["Prototype Cookie", "Pork Schnitzel"])
        XCTAssertEqual(run([.tasted]), ["Pork Schnitzel"])
        XCTAssertEqual(run([.favorites]), ["Cheese Fondue"])
    }

    func testJournalFiltersAreAlternativesSoWishedAndTastedShowEither() throws {
        let cookie = try listItem("Experimental Prototype Cookies of Tomorrow", "Prototype Cookie")
        let schnitzel = try listItem("Bavaria", "Pork Schnitzel")
        let journal = entries(wished: [cookie], tasted: [schnitzel])
        let result = HolidayFestivalTracker.filter(all, search: "", filters: [.wished, .tasted], entries: journal)
        XCTAssertEqual(Set(names(result)), ["Prototype Cookie", "Pork Schnitzel"])
    }

    func testPlantBasedFilter() {
        let result = HolidayFestivalTracker.filter(all, search: "", filters: [.plantBased], entries: [:])
        XCTAssertEqual(names(result), ["Cranberry-Oatmeal Cookie"])
    }

    func testTwentyOnePlusFilterKeepsOnlyAlcoholicItems() {
        let result = HolidayFestivalTracker.filter(all, search: "", filters: [.twentyOnePlus], entries: [:])
        XCTAssertEqual(result.count, 30)
        XCTAssertTrue(result.allSatisfy { $0.item.isTwentyOnePlus })
        XCTAssertFalse(names(result).contains("Frozen Joffrey's Coffee"), "a 21+ option is not 21+ itself")
    }

    func testFiltersNarrowTogetherWithSearch() throws {
        let glühwein = try listItem("Bavaria", "Glühwein")
        let riesling = try listItem("Bavaria", "Regional Riesling")
        let journal = entries(wished: [glühwein, riesling])
        let result = HolidayFestivalTracker.filter(all, search: "glüh", filters: [.wished, .twentyOnePlus], entries: journal)
        XCTAssertEqual(names(result), ["Glühwein"])
    }

    func testFilterWithNothingSavedIsEmpty() {
        XCTAssertTrue(HolidayFestivalTracker.filter(all, search: "", filters: [.wished], entries: [:]).isEmpty)
    }

    func testBoothsKeepOnlyMatchingItemsInMenuOrderAndDropEmptyBooths() throws {
        let matches = HolidayFestivalTracker.filter(all, search: "bavaria", filters: [], entries: [:])
        let booths = HolidayFestivalTracker.booths(EpcotHolidayFestival.booths, keeping: matches)
        XCTAssertEqual(booths.map(\.name), ["Bavaria"])
        let partial = HolidayFestivalTracker.filter(all, search: "schnitzel", filters: [], entries: [:])
        XCTAssertEqual(HolidayFestivalTracker.booths(EpcotHolidayFestival.booths, keeping: partial)
                        .flatMap(\.items).map(\.name), ["Pork Schnitzel"])
    }

    // MARK: Budget summary

    func testBudgetSummaryTotalsUseTheLowerPrice() throws {
        let cider = try listItem("Bavaria", "Possmann Pure Hard Cider")                        // $6.29/$9.75
        let cocoa = try listItem("Holiday Sweets & Treats",
                                 "Hot Cocoa with Baileys, Buffalo Trace Bourbon Cream, or Skrewball")   // $12.25 to $15.50
        let cookie = try listItem("Experimental Prototype Cookies of Tomorrow", "Prototype Cookie")      // $4.99
        let journal = entries(wished: [cider, cocoa, cookie], tasted: [cider], favorite: [cookie])

        let summary = HolidayFestivalTracker.summary(of: all, entries: journal)
        XCTAssertEqual(summary.wished.count, 3)
        XCTAssertEqual(summary.wished.total, 6.29 + 12.25 + 4.99, accuracy: 0.001)
        XCTAssertEqual(summary.tasted, FestivalBudgetLine(count: 1, total: 6.29))
        XCTAssertEqual(summary.favorites.count, 1)
        XCTAssertEqual(summary.favorites.total, 4.99, accuracy: 0.001)
        // Wished but not tasted: the cocoa and the cookie.
        XCTAssertEqual(summary.wishesRemaining.count, 2)
        XCTAssertEqual(summary.wishesRemaining.total, 12.25 + 4.99, accuracy: 0.001)
    }

    func testAllItemsLineCoversTheWholeMenu() {
        let summary = HolidayFestivalTracker.summary(of: all, entries: [:])
        XCTAssertEqual(summary.all.count, 116)
        XCTAssertEqual(summary.all.total, all.reduce(0) { $0 + $1.lowerPrice }, accuracy: 0.001)
        XCTAssertEqual(summary.wished, FestivalBudgetLine(count: 0, total: 0))
    }

    func testTastingAWishedItemRemovesItFromWishesRemaining() throws {
        let cookie = try listItem("Experimental Prototype Cookies of Tomorrow", "Prototype Cookie")
        let before = HolidayFestivalTracker.summary(of: all, entries: entries(wished: [cookie]))
        XCTAssertEqual(before.wishesRemaining.count, 1)
        let after = HolidayFestivalTracker.summary(of: all, entries: entries(wished: [cookie], tasted: [cookie]))
        XCTAssertEqual(after.wishesRemaining, FestivalBudgetLine(count: 0, total: 0))
        XCTAssertEqual(after.wished.count, 1)
    }

    func testCurrencyFormatting() {
        XCTAssertEqual(HolidayFestivalTracker.formatted(12.25), "$12.25")
        XCTAssertEqual(HolidayFestivalTracker.formatted(0), "$0.00")
    }

    // MARK: Journal store

    private func tempStore() -> (FestivalItemJournalStore, URL, URL) {
        let base = FileManager.default.temporaryDirectory.appending(path: "FestivalJournalTests-\(UUID().uuidString)")
        let save = base.appending(path: "journal.json")
        let photos = base.appending(path: "photos", directoryHint: .isDirectory)
        try? FileManager.default.createDirectory(at: base, withIntermediateDirectories: true)
        return (FestivalItemJournalStore(saveURL: save, photosDirectory: photos), save, photos)
    }

    private func pngData(size: CGSize = CGSize(width: 40, height: 30)) -> Data {
        UIGraphicsImageRenderer(size: size).pngData { ctx in
            UIColor.red.setFill()
            ctx.fill(CGRect(origin: .zero, size: size))
        }
    }

    func testTogglesRatingAndNotesPersistAcrossAReload() throws {
        let (store, save, photos) = tempStore()
        let id = try listItem("Bavaria", "Glühwein").id
        store.toggleWished(id)
        store.toggleTasted(id)
        store.toggleFavorite(id)
        store.setRating(4, for: id)
        store.setNotes("Warm and spicy", for: id)

        let reloaded = FestivalItemJournalStore(saveURL: save, photosDirectory: photos).entry(for: id)
        XCTAssertEqual(reloaded, FestivalItemJournalEntry(wished: true, tasted: true, favorite: true,
                                                          rating: 4, notes: "Warm and spicy", photoFiles: []))
    }

    func testTogglingTwiceTurnsItBackOffAndAnEmptyEntryIsNotKept() throws {
        let (store, _, _) = tempStore()
        let id = try listItem("Bavaria", "Glühwein").id
        store.toggleWished(id)
        XCTAssertTrue(store.entry(for: id).wished)
        store.toggleWished(id)
        XCTAssertTrue(store.entries.isEmpty)
    }

    func testRatingRulesTappingTheSameStarClearsAndBadValuesAreIgnored() throws {
        let (store, _, _) = tempStore()
        let id = try listItem("Bavaria", "Glühwein").id
        store.setRating(3, for: id)
        XCTAssertEqual(store.entry(for: id).rating, 3)
        store.setRating(5, for: id)
        XCTAssertEqual(store.entry(for: id).rating, 5)
        store.setRating(5, for: id)
        XCTAssertNil(store.entry(for: id).rating)
        store.setRating(9, for: id)
        store.setRating(0, for: id)
        XCTAssertNil(store.entry(for: id).rating)
    }

    func testEntriesAreKeptSeparatePerItem() throws {
        let (store, _, _) = tempStore()
        let a = try listItem("Experimental Prototype Cookies of Tomorrow", "Hot Cocoa (non-alcoholic)").id
        let b = try listItem("Holiday Hearth Desserts", "Hot Cocoa (non-alcoholic)").id
        store.toggleFavorite(a)
        XCTAssertTrue(store.entry(for: a).favorite)
        XCTAssertFalse(store.entry(for: b).favorite)
    }

    func testPhotosAreSavedOnThePhoneAndRemoved() throws {
        let (store, save, photos) = tempStore()
        let id = try listItem("Bavaria", "Glühwein").id
        XCTAssertTrue(store.addPhoto(pngData(), for: id))
        let file = try XCTUnwrap(store.entry(for: id).photoFiles.first)
        XCTAssertTrue(FileManager.default.fileExists(atPath: store.photoURL(file).path))
        XCTAssertNotNil(UIImage(contentsOfFile: store.photoURL(file).path))

        // Survives a reload.
        let reloaded = FestivalItemJournalStore(saveURL: save, photosDirectory: photos)
        XCTAssertEqual(reloaded.entry(for: id).photoFiles, [file])

        store.removePhoto(file, for: id)
        XCTAssertFalse(FileManager.default.fileExists(atPath: store.photoURL(file).path))
        XCTAssertTrue(store.entries.isEmpty)
    }

    func testLargePhotosAreDownscaled() throws {
        let (store, _, _) = tempStore()
        let id = try listItem("Bavaria", "Glühwein").id
        XCTAssertTrue(store.addPhoto(pngData(size: CGSize(width: 3200, height: 2400)), for: id))
        let file = try XCTUnwrap(store.entry(for: id).photoFiles.first)
        let image = try XCTUnwrap(UIImage(contentsOfFile: store.photoURL(file).path))
        XCTAssertLessThanOrEqual(max(image.size.width, image.size.height) * image.scale, 1600.5)
    }

    func testDataThatIsNotAnImageIsRejected() throws {
        let (store, _, _) = tempStore()
        let id = try listItem("Bavaria", "Glühwein").id
        XCTAssertFalse(store.addPhoto(Data("not an image".utf8), for: id))
        XCTAssertTrue(store.entries.isEmpty)
    }
}
