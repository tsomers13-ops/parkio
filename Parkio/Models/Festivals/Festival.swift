// Festival.swift — one EPCOT festival as data, and the list of festivals the app knows.
//
// Every festival screen (the EPCOT Home card, the dining link, the booth list, the wish
// list, shared ratings, showtimes, the map's Festival chip and its pins) reads a
// `Festival` value and nothing else, so the next festival is a new data file and one line
// in `Festivals.shipped`.
//
// Adding a festival:
//   1. Give it the id parkio.info files its ratings under, its dates and its name.
//   2. Load what has been published. Anything left empty is left out on screen: no booths
//      means no food list, wish list or budget; no shows means no Entertainment heading;
//      no placements means no Festival chip on the map. With neither booths nor shows the
//      festival is not offered at all, so nobody opens an empty screen.
//   3. Booth and item ids must not repeat an id of any other festival, because a guest's
//      saved wishes, notes and photos live under them for good (FestivalRegistryTests
//      checks this). Start a new festival's booth ids with a short prefix ("arts27-…").
//   4. Put a booth on the map only from a place in MapCoordinates.json (FestivalPlacement).
//
// When a festival ends it stops being offered by itself, at midnight in Orlando. What a
// guest saved stays, under Profile ▸ Past festivals (PastFestivals.swift).

import Foundation

// MARK: - Days

/// A calendar day at EPCOT, compared by year, month and day. Everything about a festival
/// is decided on the Orlando calendar day, whatever time zone the phone is in.
struct FestivalDay: Comparable, Hashable, Sendable {
    let year: Int
    let month: Int
    let day: Int

    init(_ year: Int, _ month: Int, _ day: Int) {
        self.year = year
        self.month = month
        self.day = day
    }

    /// The Orlando calendar day that `date` falls on.
    init(orlandoDayOf date: Date) {
        let parts = Festival.orlando.dateComponents([.year, .month, .day], from: date)
        self.init(parts.year ?? 0, parts.month ?? 1, parts.day ?? 1)
    }

    static func < (lhs: FestivalDay, rhs: FestivalDay) -> Bool {
        (lhs.year, lhs.month, lhs.day) < (rhs.year, rhs.month, rhs.day)
    }

    private static let months = ["Jan", "Feb", "Mar", "Apr", "May", "Jun",
                                 "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]

    /// "Dec 30"
    var shortLabel: String {
        let name = (1...12).contains(month) ? Self.months[month - 1] : ""
        return "\(name) \(day)"
    }
}

// MARK: - Extras

/// A collect-them-all food trail, such as the Holiday Cookie Stroll.
struct FestivalTrail: Hashable, Sendable {
    /// Filter chip title: "Cookie Stroll".
    let name: String
    /// The mark beside each item on the trail: "🍪".
    let mark: String
    /// What VoiceOver reads for the mark.
    let spokenMark: String
    /// SF Symbol on the filter chip.
    var symbol = "circle.dotted"
    /// How it works, in a line or two.
    let summary: String
    /// Id of the booth where it is redeemed; that booth's card repeats the summary.
    var redemptionBoothID: String? = nil
}

// MARK: - Festival

struct Festival: Identifiable, Sendable {
    /// The id parkio.info files this festival's shared ratings under.
    let id: String
    /// "Festival of the Holidays"
    let name: String
    /// SF Symbol on the Home card and the dining link.
    let symbol: String
    var park: Park = .epcot

    var firstDay: FestivalDay
    var lastDay: FestivalDay
    /// First day the app offers it, for guests planning ahead; nil for the first day.
    var shownFrom: FestivalDay? = nil
    /// Taken out of the app: never offered, whatever the date. Its menu is only kept so
    /// that what guests saved still has the name of the dish.
    var isRetired = false

    // Food and drink
    var areas: [String] = []
    var booths: [FestivalBooth] = []
    /// Where the menus and prices come from, shown above the list.
    var menuNote: String? = nil
    var trail: FestivalTrail? = nil

    // Shows
    var entertainment: [FestivalShowSection] = []

    // Map
    var showSpots: [FestivalShowSpot] = []
    /// Booth id → where its pin goes. A booth without one has no pin.
    var boothPlacements: [String: FestivalPlacement] = [:]
    /// Show spot letter → where its pin goes.
    var showPlacements: [String: FestivalPlacement] = [:]

    static let orlando: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/New_York") ?? .current
        return calendar
    }()

    /// EPCOT's neighborhoods, in the order festival menus list them.
    static let epcotAreas = [
        "World Celebration", "World Discovery", "World Nature",
        "World Showcase", "Throughout the Park",
    ]

    // MARK: What is loaded

    var hasFood: Bool { !booths.isEmpty }
    var hasShows: Bool { !entertainment.isEmpty }
    var hasMap: Bool { !boothPlacements.isEmpty || !showPlacements.isEmpty }

    // MARK: Dates (Orlando)

    /// True from midnight after the last day.
    func isOver(on date: Date = Date()) -> Bool {
        FestivalDay(orlandoDayOf: date) > lastDay
    }

    /// True from the first day through the end of the last day.
    func isRunning(on date: Date = Date()) -> Bool {
        (firstDay...lastDay).contains(FestivalDay(orlandoDayOf: date))
    }

    /// Whether the app offers this festival now: something is loaded, it is not over, and
    /// its first day (or the day it is shown from) has come.
    func isOffered(on date: Date = Date()) -> Bool {
        guard !isRetired, hasFood || hasShows, !isOver(on: date) else { return false }
        return FestivalDay(orlandoDayOf: date) >= (shownFrom ?? firstDay)
    }

    // MARK: Text

    /// "Shows, food & drink", or only the part that is loaded.
    var contentsLabel: String {
        switch (hasShows, hasFood) {
        case (true, true):  return "Shows, food & drink"
        case (true, false): return "Shows"
        default:            return "Food & drink"
        }
    }

    /// "through Dec 30", or "starts Jan 15" before the first day.
    func datesLabel(on date: Date = Date()) -> String {
        FestivalDay(orlandoDayOf: date) < firstDay
            ? "starts \(firstDay.shortLabel)"
            : "through \(lastDay.shortLabel)"
    }

    // MARK: Lookups

    func booths(in area: String) -> [FestivalBooth] {
        booths.filter { $0.area == area }
    }

    /// The booth and item saved under `itemID`.
    func item(_ itemID: String) -> (booth: FestivalBooth, item: FestivalItem)? {
        for booth in booths {
            if let item = booth.items.first(where: { $0.id == itemID }) { return (booth, item) }
        }
        return nil
    }

    /// The filters that can match something on this festival's menu.
    var filters: [FestivalFilter] {
        let items = booths.flatMap(\.items)
        return FestivalFilter.allCases.filter { filter in
            switch filter {
            case .wished, .tasted, .favorites: return true
            case .plantBased:    return items.contains(where: \.plantBased)
            case .trail:         return trail != nil && items.contains(where: \.onTrail)
            case .twentyOnePlus: return items.contains(where: \.isTwentyOnePlus)
            }
        }
    }

    /// Who is on tonight in a section with a lineup by date, while the festival is on.
    func tonight(in section: FestivalShowSection, on date: Date = Date()) -> FestivalShowRow? {
        guard isRunning(on: date), section.lineup != nil else { return nil }
        return section.rows.first { $0.status(on: date) == .today }
    }

    /// The first section with a lineup and who is on tonight, for the Home card.
    func headliner(on date: Date = Date()) -> (lineup: FestivalLineup, row: FestivalShowRow)? {
        for section in entertainment {
            if let lineup = section.lineup, let row = tonight(in: section, on: date) { return (lineup, row) }
        }
        return nil
    }
}

// MARK: - The festivals the app knows

enum Festivals {

    /// Every festival in the app, oldest first.
    static let shipped: [Festival] = [.epcotHolidays2026, .epcotArts2027]

    /// `shipped`, except in a DEBUG run started with `-parkio-sample-festival`, where a
    /// complete sample festival is on today (SampleFestival.swift).
    static let all: [Festival] = {
        #if DEBUG
        if UITestConfiguration.runsSampleFestival {
            let sample = Festival.sample.running(around: Date())
            return shipped.map { $0.id == sample.id ? sample : $0 }
        }
        #endif
        return shipped
    }()

    /// The festival to offer at a park: the one that is on, else one shown ahead of time.
    static func current(at park: Park, on date: Date = Date(), in festivals: [Festival] = all) -> Festival? {
        let offered = festivals.filter { $0.park == park && $0.isOffered(on: date) }
        return offered.first { $0.isRunning(on: date) } ?? offered.first
    }

    /// Festivals that are over (or taken out) and had a menu, latest first.
    static func past(on date: Date = Date(), in festivals: [Festival] = all) -> [Festival] {
        festivals.filter { ($0.isRetired || $0.isOver(on: date)) && $0.hasFood }
            .sorted { $0.lastDay > $1.lastDay }
    }

    static func festival(id: String, in festivals: [Festival] = all) -> Festival? {
        festivals.first { $0.id == id }
    }
}
