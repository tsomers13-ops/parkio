// HolidayFestivalTracker.swift — the logic behind the festival list's search,
// filters and budget summary. Pure: it takes the menu and the journal and
// returns values, so it is fully unit tested.

import Foundation

/// A festival item with the booth it is served at and the id it is saved under.
struct FestivalListItem: Identifiable, Hashable, Sendable {
    let booth: HolidayFestivalBooth
    let item: HolidayFestivalItem

    /// The journal key: the item's stable id from the menu data.
    var id: String { item.id }

    /// The lower price: the first number when the guide gives two ("$6.29/$9.75",
    /// "$12.25 to $15.50", "$5.29 (non-alcoholic) or $14.75 (with …)").
    var lowerPrice: Double { HolidayFestivalTracker.lowerPrice(of: item.price) }
}

enum HolidayFestivalFilter: String, CaseIterable, Identifiable, Sendable {
    case wished, tasted, favorites, plantBased, cookieStroll, twentyOnePlus

    var id: String { rawValue }

    var title: String {
        switch self {
        case .wished:        return "Wished"
        case .tasted:        return "Tasted"
        case .favorites:     return "Favorites"
        case .plantBased:    return "Plant-based"
        case .cookieStroll:  return "Cookie Stroll"
        case .twentyOnePlus: return "21+"
        }
    }

    var systemImage: String {
        switch self {
        case .wished:        return "bookmark.fill"
        case .tasted:        return "checkmark.circle.fill"
        case .favorites:     return "heart.fill"
        case .plantBased:    return "leaf.fill"
        case .cookieStroll:  return "circle.dotted"
        case .twentyOnePlus: return "wineglass.fill"
        }
    }

    /// Wished, Tasted and Favorites describe the guest's own list.
    var isJournalState: Bool { self == .wished || self == .tasted || self == .favorites }
}

struct FestivalBudgetLine: Equatable, Sendable {
    let count: Int
    let total: Double
}

struct FestivalBudgetSummary: Equatable, Sendable {
    let wished: FestivalBudgetLine
    let tasted: FestivalBudgetLine
    let favorites: FestivalBudgetLine
    /// Wished but not yet tasted.
    let wishesRemaining: FestivalBudgetLine
    let all: FestivalBudgetLine
}

enum HolidayFestivalTracker {

    // MARK: Items

    /// Every item on the menu, in menu order.
    static func allItems(booths: [HolidayFestivalBooth] = EpcotHolidayFestival.booths) -> [FestivalListItem] {
        booths.flatMap { booth in booth.items.map { FestivalListItem(booth: booth, item: $0) } }
    }

    // MARK: Price

    private static let dollars = try! NSRegularExpression(pattern: #"\$(\d+(?:\.\d+)?)"#)

    /// The lowest dollar amount in a price string; 0 when there is none.
    static func lowerPrice(of text: String) -> Double {
        let range = NSRange(text.startIndex..., in: text)
        let values = dollars.matches(in: text, range: range).compactMap { match -> Double? in
            Range(match.range(at: 1), in: text).flatMap { Double(text[$0]) }
        }
        return values.min() ?? 0
    }

    // MARK: Search and filters

    private static func normalized(_ text: String) -> String {
        text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: .current)
    }

    /// Items matching the search text (item name, booth name or the booth's country) and filters.
    /// Journal-state filters (Wished / Tasted / Favorites) are alternatives —
    /// an item passes if it is in any selected one — while Plant-based and 21+
    /// each narrow the result further.
    static func filter(
        _ items: [FestivalListItem],
        search: String,
        filters: Set<HolidayFestivalFilter>,
        entries: [String: FestivalItemJournalEntry]
    ) -> [FestivalListItem] {
        let query = normalized(search.trimmingCharacters(in: .whitespacesAndNewlines))
        let states = filters.filter(\.isJournalState)

        return items.filter { listItem in
            if !query.isEmpty,
               !normalized(listItem.item.name).contains(query),
               !normalized(listItem.booth.name).contains(query),
               !normalized(listItem.booth.country ?? "").contains(query) {
                return false
            }
            if !states.isEmpty {
                let entry = entries[listItem.id] ?? FestivalItemJournalEntry()
                let inAny = states.contains {
                    switch $0 {
                    case .wished:    return entry.wished
                    case .tasted:    return entry.tasted
                    case .favorites: return entry.favorite
                    default:         return false
                    }
                }
                if !inAny { return false }
            }
            if filters.contains(.plantBased), !listItem.item.plantBased { return false }
            if filters.contains(.cookieStroll), !listItem.item.cookieStroll { return false }
            if filters.contains(.twentyOnePlus), !listItem.item.isTwentyOnePlus { return false }
            return true
        }
    }

    /// The booths with only their matching items, in menu order; booths with
    /// no match are left out.
    static func booths(
        _ booths: [HolidayFestivalBooth],
        keeping matches: [FestivalListItem]
    ) -> [HolidayFestivalBooth] {
        let keep = Set(matches.map(\.id))
        return booths.compactMap { booth in
            let items = booth.items.filter { keep.contains(booth.itemID(for: $0)) }
            guard !items.isEmpty else { return nil }
            return booth.with(items: items)
        }
    }

    // MARK: Wish list

    /// The wished items, grouped by booth in the festival's area and booth order.
    /// With `hideTasted`, items already tasted are left out; booths with nothing
    /// left are dropped.
    static func wishList(
        booths: [HolidayFestivalBooth] = EpcotHolidayFestival.booths,
        entries: [String: FestivalItemJournalEntry],
        hideTasted: Bool = false
    ) -> [HolidayFestivalBooth] {
        let areaOrder = Dictionary(uniqueKeysWithValues: EpcotHolidayFestival.areas.enumerated().map { ($1, $0) })
        let ordered = booths.enumerated().sorted {
            let a = areaOrder[$0.element.area] ?? .max, b = areaOrder[$1.element.area] ?? .max
            return (a, $0.offset) < (b, $1.offset)
        }.map(\.element)
        return ordered.compactMap { booth in
            let kept = booth.items.filter { item in
                let entry = entries[item.id] ?? FestivalItemJournalEntry()
                return entry.wished && !(hideTasted && entry.tasted)
            }
            return kept.isEmpty ? nil : booth.with(items: kept)
        }
    }

    /// "6 wished · 2 tasted · $38.50 to go": how many items are wished, how many
    /// of those are tasted, and what the ones not yet tasted cost (lower prices).
    static func wishSummary(
        booths: [HolidayFestivalBooth] = EpcotHolidayFestival.booths,
        entries: [String: FestivalItemJournalEntry]
    ) -> (wished: Int, tasted: Int, toGo: Double) {
        let s = summary(of: allItems(booths: booths), entries: entries)
        return (s.wished.count, s.wished.count - s.wishesRemaining.count, s.wishesRemaining.total)
    }

    // MARK: Budget

    static func summary(
        of items: [FestivalListItem],
        entries: [String: FestivalItemJournalEntry]
    ) -> FestivalBudgetSummary {
        func line(_ include: (FestivalItemJournalEntry) -> Bool) -> FestivalBudgetLine {
            let picked = items.filter { include(entries[$0.id] ?? FestivalItemJournalEntry()) }
            return FestivalBudgetLine(count: picked.count, total: picked.reduce(0) { $0 + $1.lowerPrice })
        }
        return FestivalBudgetSummary(
            wished: line { $0.wished },
            tasted: line { $0.tasted },
            favorites: line { $0.favorite },
            wishesRemaining: line { $0.wished && !$0.tasted },
            all: line { _ in true }
        )
    }

    static func formatted(_ amount: Double) -> String {
        amount.formatted(.currency(code: "USD").precision(.fractionLength(2)))
    }
}
