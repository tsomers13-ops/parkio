import XCTest

@testable import Parkio

/// The festivals the app ships, when each is offered, and what is left of one that is over.
@MainActor
final class FestivalRegistryTests: XCTestCase {

    private func orlando(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 12, _ min: Int = 0) -> Date {
        Festival.orlando.date(from: DateComponents(year: y, month: m, day: d, hour: h, minute: min))!
    }

    /// A festival with one made-up booth and nothing else, to test the rules on.
    private var artsWithABooth: Festival {
        var festival = Festival.epcotArts2027
        festival.shownFrom = nil
        festival.menuNote = nil
        festival.trail = nil
        festival.booths = [
            FestivalBooth(id: "arts27-test-studio", area: "World Showcase", name: "Test Studio", location: nil,
                          mapNumber: nil, note: nil, legacyName: nil, items: [
                              FestivalItem(id: "arts27-test-studio/test-dish", name: "Test Dish", price: "$1", isDrink: false),
                          ]),
        ]
        return festival
    }

    // MARK: The holidays are out

    /// The holidays are offered on no date; the Arts takes their place at EPCOT from the day
    /// its menus came out through its last day.
    func testOnlyTheArtsIsOfferedAndOnlyAtEpcotWhileItIsShown() {
        var day = orlando(2026, 11, 20)
        while day < orlando(2027, 4, 1) {
            let shown = day >= orlando(2026, 12, 29) && day < orlando(2027, 3, 2)
            for park in Park.allCases {
                XCTAssertEqual(Festivals.current(at: park, on: day, in: Festivals.shipped)?.id,
                               park == .epcot && shown ? "epcot-festival-of-the-arts-2027" : nil, "\(park) \(day)")
            }
            day = day.addingTimeInterval(24 * 60 * 60)
        }
    }

    func testTheHolidaysKeepOnlyTheirMenu() {
        let holidays = Festival.epcotHolidays2026
        XCTAssertTrue(holidays.isRetired)
        XCTAssertTrue(holidays.entertainment.isEmpty)
        XCTAssertTrue(holidays.showSpots.isEmpty)
        XCTAssertFalse(holidays.hasMap)
        XCTAssertEqual(holidays.booths.flatMap(\.items).count, 172)
        XCTAssertEqual(holidays.id, "epcot-festival-of-the-holidays-2026", "ratings are filed under this id")
    }

    // MARK: Festival of the Arts 2027

    func testArtsHasDisneysDatesItsFoodAndNothingInvented() {
        let arts = Festival.epcotArts2027
        XCTAssertEqual(arts.firstDay, FestivalDay(2027, 1, 15))
        XCTAssertEqual(arts.lastDay, FestivalDay(2027, 3, 1))
        XCTAssertTrue(arts.hasFood)
        XCTAssertFalse(arts.hasShows || arts.hasMap)
        XCTAssertEqual(arts.datesLabel(on: orlando(2026, 12, 29)), "starts Jan 15")
        XCTAssertFalse(arts.isRunning(on: orlando(2027, 1, 14, 23, 59)), "Add to My Day waits for the first day")
        XCTAssertTrue(arts.isRunning(on: orlando(2027, 1, 15, 0, 0)))
    }

    func testAFestivalAppearsByItselfOnItsFirstDayAndLeavesAfterItsLast() {
        let festivals = [Festival.epcotHolidays2026, artsWithABooth]
        func current(_ date: Date) -> String? { Festivals.current(at: .epcot, on: date, in: festivals)?.name }
        XCTAssertNil(current(orlando(2027, 1, 14, 23, 59)))
        XCTAssertEqual(current(orlando(2027, 1, 15, 0, 0)), "Festival of the Arts")
        XCTAssertEqual(current(orlando(2027, 3, 1, 23, 59)), "Festival of the Arts")
        XCTAssertNil(current(orlando(2027, 3, 2, 0, 0)))
        XCTAssertNil(Festivals.current(at: .magicKingdom, on: orlando(2027, 2, 1), in: festivals))
    }

    func testAFestivalCanBeShownAheadForPlanningButNothingGoesOnMyDayBeforeItOpens() {
        var arts = artsWithABooth
        arts.shownFrom = FestivalDay(2027, 1, 8)
        XCTAssertFalse(arts.isOffered(on: orlando(2027, 1, 7)))
        XCTAssertTrue(arts.isOffered(on: orlando(2027, 1, 8)))
        XCTAssertFalse(arts.isRunning(on: orlando(2027, 1, 8)), "Add to My Day and the map chip wait for the first day")
        XCTAssertEqual(arts.datesLabel(on: orlando(2027, 1, 8)), "starts Jan 15")
        XCTAssertEqual(arts.datesLabel(on: orlando(2027, 1, 15)), "through Mar 1")
    }

    func testOnlyWhatIsLoadedIsNamedAndFiltered() {
        let arts = artsWithABooth
        XCTAssertEqual(arts.contentsLabel, "Food & drink")
        XCTAssertEqual(arts.filters, [.wished, .tasted, .favorites], "no plant-based, trail or 21+ item to find")
        XCTAssertEqual(Festival.sample.contentsLabel, "Shows, food & drink")
        XCTAssertEqual(Festival.sample.filters, FestivalFilter.allCases)
        XCTAssertEqual(FestivalFilter.trail.title(at: .sample), "Cookie Stroll")
        XCTAssertEqual(FestivalFilter.trail.systemImage(at: .sample), "circle.dotted", "the palette is the Arts trail's")

        var showsOnly = Festival.epcotArts2027
        showsOnly.booths = []
        showsOnly.entertainment = [FestivalShowSection(title: "Concerts", intro: "Nightly at 5:15 p.m.",
                                                       rowsHeading: nil, rows: [], note: nil)]
        XCTAssertEqual(showsOnly.contentsLabel, "Shows")
        XCTAssertTrue(showsOnly.isOffered(on: orlando(2027, 1, 20)), "shows can go up before the menus do")
        XCTAssertFalse(showsOnly.hasFood)
    }

    // MARK: Ids

    /// Saved wishes, notes and photos are keyed by item id alone, so an id used again would
    /// put last year's note on a new dish.
    func testNoIDIsUsedByTwoFestivals() {
        XCTAssertEqual(Set(Festivals.shipped.map(\.id)).count, Festivals.shipped.count)
        let items = Festivals.shipped.flatMap { $0.booths.flatMap { $0.items.map(\.id) } }
        XCTAssertEqual(Set(items).count, items.count)
        let booths = Festivals.shipped.flatMap { $0.booths.map(\.id) }
        XCTAssertEqual(Set(booths).count, booths.count)
    }

    // MARK: The sample

    func testTheSampleRunsTodayWhateverTheDate() {
        for date in [orlando(2027, 1, 5), orlando(2027, 7, 4, 23)] {
            let sample = Festival.sample.running(around: date)
            XCTAssertTrue(sample.isRunning(on: date))
            XCTAssertTrue(sample.isOffered(on: date))
        }
    }

    // MARK: Past festivals

    private let latte = "joffreys-coffee-and-tea-company/mallow-drop-latte@the-american-adventure"
    private let puri = "diwali-holiday-kitchen/pani-puri"

    func testEverythingSavedAtTheHolidaysIsInPastFestivals() throws {
        // One item for each kind of thing a guest can save, one rated only, one emptied.
        let items = Festival.epcotHolidays2026.booths.flatMap(\.items).map(\.id)
        let entries: [String: FestivalItemJournalEntry] = [
            items[0]: FestivalItemJournalEntry(wished: true),
            items[20]: FestivalItemJournalEntry(tasted: true),
            items[40]: FestivalItemJournalEntry(favorite: true),
            items[60]: FestivalItemJournalEntry(notes: "Worth the line."),
            items[80]: FestivalItemJournalEntry(photoFiles: ["a.jpg"]),
            items[100]: FestivalItemJournalEntry(rating: 4.5),
            items[120]: FestivalItemJournalEntry(),
        ]
        let ratings = [EpcotHolidays2026.festivalID: [items[140]: 5.0]]
        let past = PastFestivalNotes.all(on: orlando(2027, 1, 5), in: Festivals.shipped, entries: entries, ratings: ratings)
        XCTAssertEqual(past.map(\.festival.name), ["Festival of the Holidays"])
        let shown = try XCTUnwrap(past.first).booths.flatMap(\.items).map(\.id)
        XCTAssertEqual(shown, [0, 20, 40, 60, 80, 100, 140].map { items[$0] }, "menu order, nothing missing, nothing extra")
        XCTAssertEqual(past.first?.itemCount, 7)
    }

    func testEveryHolidayItemCanBeFoundAgain() {
        let entries = Dictionary(uniqueKeysWithValues: EpcotHolidays2026.itemIDs.map {
            ($0, FestivalItemJournalEntry(wished: true))
        })
        let past = PastFestivalNotes.all(on: orlando(2026, 12, 31), in: Festivals.shipped, entries: entries)
        XCTAssertEqual(past.first?.itemCount, 172)
        XCTAssertNotNil(Festival.epcotHolidays2026.item(latte))
        XCTAssertNotNil(Festival.epcotHolidays2026.item(puri))
    }

    func testNothingSavedMeansNoPastFestivals() {
        XCTAssertTrue(PastFestivalNotes.all(on: orlando(2027, 1, 5), in: Festivals.shipped, entries: [:]).isEmpty)
        // A leftover key from before the full menus that matches no dish doesn't make a row.
        let old = ["festival-2026|Yukon Holiday Kitchen|Regional Icewine": FestivalItemJournalEntry(wished: true)]
        XCTAssertTrue(PastFestivalNotes.all(on: orlando(2027, 1, 5), in: Festivals.shipped, entries: old).isEmpty)
    }

    func testAFestivalStillOnIsNotPastAndJoinsWhenItEnds() {
        let festivals = [Festival.epcotHolidays2026, artsWithABooth]
        let entries = ["arts27-test-studio/test-dish": FestivalItemJournalEntry(tasted: true),
                       puri: FestivalItemJournalEntry(tasted: true)]
        func names(_ date: Date) -> [String] {
            PastFestivalNotes.all(on: date, in: festivals, entries: entries).map(\.festival.name)
        }
        XCTAssertEqual(names(orlando(2027, 2, 1)), ["Festival of the Holidays"])
        XCTAssertEqual(names(orlando(2027, 3, 2)), ["Festival of the Arts", "Festival of the Holidays"], "latest first")
    }

    /// Updating from the App Store version moves nothing and loses nothing.
    func testAJournalSavedByVersion109ReadsBackWhole() throws {
        let base = FileManager.default.temporaryDirectory.appending(path: "Journal-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: base, withIntermediateDirectories: true)
        let save = base.appending(path: "journal.json")
        let json = #"{"\#(puri)":{"wished":true,"tasted":true,"favorite":false,"notes":"Crispy.","photoFiles":["p.jpg"]}}"#
        try Data(json.utf8).write(to: save)
        let name = "FestivalRegistryTests-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        defaults.set(true, forKey: FestivalItemJournalStore.migratedFlagKey)

        let store = FestivalItemJournalStore(saveURL: save, photosDirectory: base, defaults: defaults)
        XCTAssertEqual(store.entry(for: puri).notes, "Crispy.")
        XCTAssertEqual(store.entry(for: puri).photoFiles, ["p.jpg"])
        let past = PastFestivalNotes.all(on: orlando(2027, 1, 5), in: Festivals.shipped, entries: store.entries)
        XCTAssertEqual(past.first?.booths.first?.country, "India")
        XCTAssertEqual(past.first?.booths.first?.items.first?.name, "Pani Puri")
    }
}
