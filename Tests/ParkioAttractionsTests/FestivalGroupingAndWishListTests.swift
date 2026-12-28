import XCTest

@testable import Parkio

/// Food / Drinks / Drinks with alcohol grouping, and the wish list built on the
/// same journal the item screen uses.
@MainActor
final class FestivalGroupingAndWishListTests: XCTestCase {

    private let booths = Festival.sample.booths

    private func booth(_ name: String) throws -> FestivalBooth {
        try XCTUnwrap(booths.first { $0.name == name }, "missing booth \(name)")
    }

    private func store() -> FestivalItemJournalStore {
        let base = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString, directoryHint: .isDirectory)
        try? FileManager.default.createDirectory(at: base, withIntermediateDirectories: true)
        return FestivalItemJournalStore(saveURL: base.appending(path: "journal.json"),
                                        photosDirectory: base.appending(path: "photos", directoryHint: .isDirectory),
                                        defaults: UserDefaults(suiteName: UUID().uuidString)!)
    }

    // MARK: Grouping

    func testEveryItemLandsInExactlyOneGroupAndCountsAddUp() {
        for booth in booths {
            let groups = booth.itemsByType
            XCTAssertEqual(groups.reduce(0) { $0 + $1.items.count }, booth.items.count, booth.name)
            let ids = groups.flatMap { $0.items.map(\.id) }
            XCTAssertEqual(Set(ids), Set(booth.items.map(\.id)), booth.name)
            XCTAssertEqual(ids.count, Set(ids).count, "an item is in two groups at \(booth.name)")
            XCTAssertTrue(groups.allSatisfy { !$0.items.isEmpty }, "empty group at \(booth.name)")
        }
    }

    func testGroupsAreInOrderAndKeepTheMenuOrderInside() {
        for booth in booths {
            let types = booth.itemsByType.map(\.type)
            XCTAssertEqual(types, FestivalItemType.allCases.filter(types.contains), booth.name)
            for group in booth.itemsByType {
                let menuOrder = booth.items.filter { $0.type == group.type }.map(\.id)
                XCTAssertEqual(group.items.map(\.id), menuOrder, "\(booth.name) \(group.type.title)")
            }
        }
    }

    func testTheRuleForEachKindOfItem() {
        for booth in booths {
            for item in booth.items {
                switch (item.isDrink, item.alcohol) {
                case (false, _):       XCTAssertEqual(item.type, .food, item.id)
                case (true, .none):    XCTAssertEqual(item.type, .drinks, item.id)
                case (true, .optional):XCTAssertEqual(item.type, .drinks, "\(item.id): optional alcohol stays in Drinks")
                case (true, .always):  XCTAssertEqual(item.type, .alcohol, item.id)
                }
            }
        }
        // Optional-alcohol drinks exist and keep their "21+ option" meaning.
        XCTAssertTrue(booths.flatMap(\.items).contains { $0.alcohol == .optional && $0.type == .drinks })
    }

    func testYukonShowsAllThreeGroupsWithFrozenJoffreysCoffeeUnderDrinks() throws {
        let yukon = try booth("Yukon Holiday Kitchen")
        XCTAssertEqual(yukon.itemsByType.map(\.type), [.food, .drinks, .alcohol])
        let drinks = try XCTUnwrap(yukon.itemsByType.first { $0.type == .drinks })
        XCTAssertTrue(drinks.items.contains { $0.name.contains("Frozen Joffrey") })
    }

    func testAFilteredBoothStaysGroupedAndEmptyGroupsDisappear() throws {
        let items = FestivalTracker.allItems(booths: Festival.sample.booths)
        let matches = FestivalTracker.filter(items, search: "yukon", filters: [], entries: [:])
        let shown = FestivalTracker.booths(booths, keeping: matches)
        XCTAssertEqual(shown.count, 1)
        XCTAssertEqual(shown[0].itemsByType.map(\.type), [.food, .drinks, .alcohol])

        // A 21+ filter hides the Food and Drinks groups entirely.
        let only21 = FestivalTracker.filter(items, search: "yukon", filters: [.twentyOnePlus], entries: [:])
        let narrowed = FestivalTracker.booths(booths, keeping: only21)
        XCTAssertEqual(narrowed.first?.itemsByType.map(\.type), [.alcohol])
    }

    // MARK: Wish list

    func testWishListGroupsByBoothInAreaAndBoothOrder() throws {
        let journal = store()
        let all = booths.flatMap { b in b.items.map { (b, $0) } }
        // Wish the last and the first item of the menu, plus one in the middle.
        let picks = [all.last!, all.first!, all[all.count / 2]]
        for (_, item) in picks { journal.setWished(true, for: item.id) }

        let list = FestivalTracker.wishList(in: .sample, entries: journal.entries)
        XCTAssertEqual(list.flatMap(\.items).count, 3)

        // Booths come out in area order, then menu order within an area.
        let areaOrder = Festival.sample.areas
        let keys = list.map { areaOrder.firstIndex(of: $0.area) ?? .max }
        XCTAssertEqual(keys, keys.sorted())
        for area in areaOrder {
            let inArea = list.filter { $0.area == area }.map(\.id)
            let menuOrder = booths.filter { $0.area == area }.map(\.id).filter(inArea.contains)
            XCTAssertEqual(inArea, menuOrder, area)
        }
    }

    func testHideTastedDropsTastedItemsAndEmptyBooths() throws {
        let journal = store()
        let item = booths[0].items[0]
        journal.setWished(true, for: item.id)
        journal.setTasted(true, for: item.id)
        XCTAssertEqual(FestivalTracker.wishList(in: .sample, entries: journal.entries).count, 1)
        XCTAssertTrue(FestivalTracker.wishList(in: .sample, entries: journal.entries, hideTasted: true).isEmpty)
    }

    func testSummaryCountsAndTheToGoTotalUseTheLowerPriceOfUntastedWishes() throws {
        let journal = store()
        let cookies = try booth("Experimental Prototype Cookies of Tomorrow")
        let one = cookies.items[0], two = cookies.items[1], three = cookies.items[2]
        for item in [one, two, three] { journal.setWished(true, for: item.id) }
        journal.setTasted(true, for: one.id)
        journal.setTasted(true, for: booths[1].items[0].id)   // tasted but never wished: not counted

        let summary = FestivalTracker.wishSummary(in: .sample, entries: journal.entries)
        XCTAssertEqual(summary.wished, 3)
        XCTAssertEqual(summary.tasted, 1)
        let expected = FestivalTracker.lowerPrice(of: two.price) + FestivalTracker.lowerPrice(of: three.price)
        XCTAssertEqual(summary.toGo, expected, accuracy: 0.001)
    }

    func testTastedFromTheWishListWritesTheEntryTheItemViewReads() throws {
        let journal = store()
        let item = booths[0].items[0]
        journal.setWished(true, for: item.id)

        journal.toggleTasted(item.id)                   // what the wish list's check button calls
        XCTAssertTrue(journal.entry(for: item.id).tasted)
        XCTAssertTrue(journal.entry(for: item.id).wished, "tasting must not unwish")
        XCTAssertEqual(journal.entries[item.id], journal.entry(for: item.id))

        journal.toggleTasted(item.id)
        XCTAssertFalse(journal.entry(for: item.id).tasted)

        // Swipe to remove: wished goes false and the item leaves the list.
        journal.setWished(false, for: item.id)
        XCTAssertTrue(FestivalTracker.wishList(in: .sample, entries: journal.entries).isEmpty)
    }
}
