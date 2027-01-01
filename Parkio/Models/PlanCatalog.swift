// PlanCatalog.swift — what can be put on My Day, by kind and park.
//
// Rides, restaurants, shows and characters come from RideMasterData, each kind on its
// own: the old ride picker listed every row in the store, restaurants included.
// Shops come from ShopMasterData.
// Shows and characters also include the names on the park's live list, because most
// parades, fireworks and bands are not in the master data. Only their names (and
// today's times, labelled as today's) are used, never as times for another day.

import Foundation

/// One row in a picker.
struct PlanChoice: Identifiable, Equatable {
    let id: String
    let name: String
    /// Section header: a land, or `PlanCatalog.liveSection`.
    let section: String
    let land: String?
    /// nil for a name that only the live list has, or that the guest typed.
    let stableID: String?
    /// Second line, e.g. "Today: 9:00 PM · 10:30 PM".
    var detail: String? = nil
    /// Extra words the search looks at (a restaurant's signature dishes, what a shop sells).
    var keywords: [String] = []
}

enum PlanCatalog {

    static let liveSection = "Listed at the park today"

    /// The kinds offered when planning, in order.
    static let categories: [AttractionCategoryFilter] = [.rides, .dining, .shows, .characters, .shops]

    static func choices(
        _ category: AttractionCategoryFilter,
        park: Park,
        events: [LiveEvent] = [],
        now: Date = Date()
    ) -> [PlanChoice] {
        if category == .shops {
            return ShopMasterData.shops(for: park).map {
                PlanChoice(id: $0.stableID, name: $0.name, section: $0.land, land: $0.land,
                           stableID: $0.stableID, detail: $0.category.label,
                           keywords: [$0.category.label] + ($0.editorial?.merchandiseFocus ?? []))
            }
        }
        guard let types = category.allowedTypes else { return [] }
        let isLiveKind = category == .shows || category == .characters

        var live: [(name: String, times: String?)] = []
        if isLiveKind {
            let zone = LiveShowtimes.timeZone(for: park)
            var seen = Set<String>()
            for event in events where event.isMeet == (category == .characters) {
                let name = ShowtimeMyDay.cleanTitle(LiveShowtimes.cleanName(event.name), park: park)
                guard seen.insert(LightningLaneTable.normalize(name)).inserted else { continue }
                let times = LiveShowtimes.remainingTimes(of: event, now: now, zone: zone)
                live.append((name, times.isEmpty ? nil
                             : "Today: " + times.map { LiveShowtimes.label($0, in: zone) }.joined(separator: " · ")))
            }
        }

        // Rides and restaurants must be rows in the store, so checking one off can log it.
        let master = RideMasterData.all.filter {
            $0.park == park && types.contains($0.type) && (isLiveKind || $0.shouldSeed)
        }
        var matched = Set<String>()
        var result: [PlanChoice] = master.map { a in
            let names = Set(([a.name] + a.aliases).map(LightningLaneTable.normalize))
            let today = live.first { names.contains(LightningLaneTable.normalize($0.name)) }
            if let today { matched.insert(today.name) }
            return PlanChoice(id: a.stableID, name: a.name, section: a.land, land: a.land,
                              stableID: a.stableID, detail: today?.times,
                              keywords: a.dining?.signatureItems ?? [])
        }
        result += live.filter { !matched.contains($0.name) }.map {
            PlanChoice(id: "live:\($0.name)", name: $0.name, section: liveSection, land: nil,
                       stableID: nil, detail: $0.times)
        }
        return result
    }

    static func filter(_ choices: [PlanChoice], query: String) -> [PlanChoice] {
        let q = query.trimmingCharacters(in: .whitespaces)
        guard !q.isEmpty else { return choices }
        return choices.filter { choice in
            ([choice.name, choice.land ?? ""] + choice.keywords)
                .contains { $0.localizedCaseInsensitiveContains(q) }
        }
    }

    /// Grouped by section, A to Z, with the live section last.
    static func sections(_ choices: [PlanChoice]) -> [(title: String, choices: [PlanChoice])] {
        Dictionary(grouping: choices, by: \.section)
            .map { (title: $0.key,
                    choices: $0.value.sorted { $0.name.localizedCompare($1.name) == .orderedAscending }) }
            .sorted {
                if ($0.title == liveSection) != ($1.title == liveSection) { return $1.title == liveSection }
                return $0.title.localizedCompare($1.title) == .orderedAscending
            }
    }

    /// A name the guest typed that is not in the list.
    static func typed(_ name: String) -> PlanChoice {
        let name = name.trimmingCharacters(in: .whitespaces)
        return PlanChoice(id: "typed:\(name)", name: name, section: "", land: nil, stableID: nil)
    }

    static func item(_ choice: PlanChoice, _ category: AttractionCategoryFilter, park: Park) -> MyDayItem {
        var item = MyDayItem(title: choice.name, type: category.myDayType, land: choice.land, parkId: park.backendId)
        item.rideId = choice.stableID
        return item
    }

    /// The item on a list that this choice already is, if any.
    static func existing(_ choice: PlanChoice, _ category: AttractionCategoryFilter, in items: [MyDayItem]) -> MyDayItem? {
        items.first {
            if let id = choice.stableID { return $0.rideId == id }
            return $0.type == category.myDayType && $0.title.caseInsensitiveCompare(choice.name) == .orderedSame
        }
    }

    /// Food or shopping on My Day: a place, a thing to get, or "Dole Whip at Tropical Hideaway".
    static func item(_ thing: String, at place: PlanChoice?, _ category: AttractionCategoryFilter,
                     location: String, park: Park) -> MyDayItem? {
        let thing    = thing.trimmingCharacters(in: .whitespaces)
        let location = location.trimmingCharacters(in: .whitespaces)
        if let place {
            var item = Self.item(place, category, park: park)
            if !thing.isEmpty { item.title = "\(thing) at \(place.name)" }
            return item
        }
        guard !thing.isEmpty else { return nil }
        return MyDayItem(title: thing, type: category.myDayType, land: location.isEmpty ? nil : location,
                         parkId: park.backendId)
    }
}

extension AttractionCategoryFilter {
    var myDayType: MyDayItemType {
        switch self {
        case .dining:      return .food
        case .shows:       return .show
        case .characters:  return .character
        case .shops:       return .shopping
        case .rides, .all: return .ride
        }
    }

    /// "ride", "restaurant", … for "Select a restaurant…".
    var singular: String {
        switch self {
        case .dining:      return "restaurant"
        case .shows:       return "show"
        case .characters:  return "character"
        case .shops:       return "shop"
        case .rides, .all: return "ride"
        }
    }

    /// Title in the planning pickers.
    var planTitle: String {
        switch self {
        case .dining: return "Restaurants"
        default:      return rawValue
        }
    }
}
