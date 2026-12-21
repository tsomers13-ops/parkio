// MapPlaceSearch.swift — Find a place on the park map by name.
//
// Guests look for places by the name they know, which is not always the name
// on the sign: "Starbucks" is "Creature Comforts" at Animal Kingdom. This
// builds one list per park from:
//   • the map's own pins (rides, shows, dining, shops),
//   • guest-service pins (restrooms, first aid, …), and
//   • places Parkio knows about but has no verified map coordinate for yet,
//     so a search still says where they are ("Discovery Island") instead of
//     coming back empty.
//
// Matching is forgiving: case, accents and punctuation are ignored
// ("cafe" finds "Café", "navi" finds "Na'vi"), and every word typed has to
// start a word in the name, a nickname, the area, or the kind of place
// ("restroom", "coffee").
//
// Pure and deterministic, so it is unit tested without a map.

import Foundation
import MapKit

// MARK: - Result

struct MapPlaceSearchResult: Identifiable, Equatable {

    enum Location: Equatable {
        /// A pin in the ride / dining / shopping pipeline (select it).
        case pin(CLLocationCoordinate2D)
        /// A guest-service pin (turn its category on, then show it).
        case service(CLLocationCoordinate2D, GuestServiceCategory)
        /// Known place with no verified coordinate yet; only its area is known.
        case areaOnly

        static func == (lhs: Location, rhs: Location) -> Bool {
            switch (lhs, rhs) {
            case let (.pin(a), .pin(b)):
                return a.latitude == b.latitude && a.longitude == b.longitude
            case let (.service(a, ca), .service(b, cb)):
                return a.latitude == b.latitude && a.longitude == b.longitude && ca == cb
            case (.areaOnly, .areaOnly):
                return true
            default:
                return false
            }
        }
    }

    /// Same stable id as the map pin ("Animal Kingdom|Discovery Island|Creature Comforts").
    let id: String
    let name: String
    /// Area of the park, e.g. "Discovery Island".
    let land: String
    /// Kind of place, e.g. "Quick service", "Ride", "Restroom".
    let kindLabel: String
    let location: Location
    /// Other names guests use, e.g. ["Starbucks"].
    let nicknames: [String]

    /// The name as shown on screen: "Creature Comforts (Starbucks)". `name`
    /// and `id` stay the stored values.
    var displayName: String { VenueDisplayName.text(name, id: id) }

    var hasPin: Bool { location != .areaOnly }
}

// MARK: - Nicknames

/// Names guests search for that differ from the place's own name. Keyed by
/// stable id. Only add a nickname that is published for that exact place.
enum MapPlaceNicknames {

    static let byID: [String: [String]] = [
        // Starbucks locations, as published by Disney and WDW Magazine. The same
        // four ids get a "(Starbucks)" display suffix (see VenueDisplayName).
        "Magic Kingdom|Main Street, U.S.A.|Main Street Bakery":          ["Starbucks", "coffee"],
        "EPCOT|World Celebration|Connections Eatery":                     ["Starbucks", "coffee"],
        "Hollywood Studios|Hollywood Boulevard|Trolley Car Café":         ["Starbucks", "coffee"],
        "Animal Kingdom|Discovery Island|Creature Comforts":               ["Starbucks", "coffee"],
        "Disneyland|Main Street, U.S.A.|Market House":                    ["Starbucks", "coffee"],
        "Disney California Adventure|Buena Vista Street|Fiddler, Fifer & Practical Cafe":
                                                                          ["Starbucks", "coffee"],
        "Magic Kingdom|Tomorrowland|Joffrey's Coffee & Tea Company":      ["coffee"],
    ]

    static func nicknames(for id: String) -> [String] { byID[id] ?? [] }
}

// MARK: - Search

enum MapPlaceSearch {

    /// Every searchable place in one park, sorted by name.
    static func places(
        parkId: String,
        pins: [MapRideAnnotation],
        services: [MapRideAnnotation],
        master: [MasterAttraction] = RideMasterData.all
    ) -> [MapPlaceSearchResult] {
        let masterByID = Dictionary(
            master.map { ($0.stableID, $0) },
            uniquingKeysWith: { first, _ in first }
        )
        var seen = Set<String>()
        var results: [MapPlaceSearchResult] = []

        for pin in pins where pin.parkId == parkId && pin.coordinate.isValid {
            guard seen.insert(pin.id).inserted else { continue }
            let entry = masterByID[pin.id]
            results.append(MapPlaceSearchResult(
                id: pin.id,
                name: pin.rideName,
                land: pin.land,
                kindLabel: entry.map { kindLabel(for: $0.type) } ?? kindLabel(for: pin.category),
                location: .pin(pin.coordinate),
                nicknames: MapPlaceNicknames.nicknames(for: pin.id) + (entry?.aliases ?? [])
            ))
        }

        for service in services where service.parkId == parkId && service.coordinate.isValid {
            guard seen.insert(service.id).inserted,
                  let category = GuestServiceCategory.allCases.first(where: {
                      $0.rideCategoryRawValue == service.category.rawValue
                  })
            else { continue }
            results.append(MapPlaceSearchResult(
                id: service.id,
                name: service.rideName,
                land: service.land,
                kindLabel: category.label,
                location: .service(service.coordinate, category),
                nicknames: MapPlaceNicknames.nicknames(for: service.id)
            ))
        }

        // Places Parkio lists but cannot pin yet. Future attractions are left
        // out (not open), and so are festival booths (they have their own map).
        for entry in master where entry.parkId == parkId
            && entry.type != .future
            && entry.type != .festivalBooth {
            guard seen.insert(entry.stableID).inserted else { continue }
            results.append(MapPlaceSearchResult(
                id: entry.stableID,
                name: entry.name,
                land: entry.land,
                kindLabel: kindLabel(for: entry.type),
                location: .areaOnly,
                nicknames: MapPlaceNicknames.nicknames(for: entry.stableID) + entry.aliases
            ))
        }

        return results.sorted {
            $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending
        }
    }

    /// Places matching `query`, best match first. An empty query matches
    /// nothing (the sheet shows the full list grouped by area instead).
    static func search(_ query: String, in places: [MapPlaceSearchResult]) -> [MapPlaceSearchResult] {
        let words = normalizedWords(query)
        guard !words.isEmpty else { return [] }
        let phrase = words.joined(separator: " ")

        let scored: [(MapPlaceSearchResult, Int)] = places.compactMap { place in
            guard let score = score(place, words: words, phrase: phrase) else { return nil }
            return (place, score)
        }
        return scored
            .sorted { lhs, rhs in
                if lhs.1 != rhs.1 { return lhs.1 < rhs.1 }
                // Pinned places before area-only ones, then by name.
                if lhs.0.hasPin != rhs.0.hasPin { return lhs.0.hasPin }
                return lhs.0.name.localizedCaseInsensitiveCompare(rhs.0.name) == .orderedAscending
            }
            .map(\.0)
    }

    // MARK: Scoring (lower is better; nil = no match)

    private static func score(_ place: MapPlaceSearchResult, words: [String], phrase: String) -> Int? {
        let name = normalizedWords(place.name)
        let nameJoined = name.joined(separator: " ")
        let nicknames = place.nicknames.map(normalizedWords)
        let land = normalizedWords(place.land)
        let kind = normalizedWords(place.kindLabel) + kindKeywords(place.kindLabel)

        if nameJoined.hasPrefix(phrase) { return 0 }
        if allWords(words, startWordsIn: name) { return 1 }
        if nicknames.contains(where: { $0.joined(separator: " ").hasPrefix(phrase) }) { return 2 }
        if nicknames.contains(where: { allWords(words, startWordsIn: $0) }) { return 3 }
        // Typed without spaces, e.g. "navi" for "Na'vi", or a run-together name.
        if nameJoined.replacingOccurrences(of: " ", with: "")
            .contains(phrase.replacingOccurrences(of: " ", with: "")) { return 4 }
        if allWords(words, startWordsIn: name + nicknames.flatMap { $0 } + land + kind) { return 5 }
        return nil
    }

    private static func allWords(_ words: [String], startWordsIn haystack: [String]) -> Bool {
        words.allSatisfy { word in haystack.contains { $0.hasPrefix(word) } }
    }

    /// Lower-cased, accent-free words with punctuation removed
    /// ("Na'vi River Journey" → ["navi", "river", "journey"]).
    static func normalizedWords(_ text: String) -> [String] {
        let folded = text
            .folding(options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive],
                     locale: Locale(identifier: "en_US"))
            .lowercased()
            .replacingOccurrences(of: "'", with: "")
            .replacingOccurrences(of: "\u{2019}", with: "")
            .replacingOccurrences(of: "&", with: " and ")
        return folded
            .components(separatedBy: CharacterSet.alphanumerics.inverted)
            .filter { !$0.isEmpty }
    }

    // MARK: Kind labels

    static func kindLabel(for type: AttractionType) -> String {
        switch type {
        case .ride:           return "Ride"
        case .show:           return "Show"
        case .characterMeet:  return "Character meet"
        case .walkthrough:    return "Walkthrough"
        case .transport:      return "Transportation"
        case .future:         return "Coming soon"
        case .quickService:   return "Quick service"
        case .snackStand:     return "Snack"
        case .tableService:   return "Table service"
        case .lounge:         return "Lounge"
        case .festivalBooth:  return "Festival booth"
        }
    }

    static func kindLabel(for category: RideCategory) -> String {
        switch category {
        case .dining:          return "Dining"
        case .shopping:        return "Shop"
        case .show:            return "Show"
        case .characterMeet:   return "Character meet"
        case .transport:       return "Transportation"
        case .restroom:        return "Restroom"
        case .firstAid:        return "First Aid"
        case .guestRelations:  return "Guest Relations"
        case .babyCare:        return "Baby Care"
        case .lockers:         return "Lockers"
        case .atm:             return "ATM"
        case .accessibilityService: return "Accessibility Services"
        default:               return "Ride"
        }
    }

    /// Extra words a guest might type for a kind of place.
    private static func kindKeywords(_ kindLabel: String) -> [String] {
        switch kindLabel {
        case "Quick service", "Snack", "Table service", "Lounge", "Dining":
            return ["food", "eat", "dining", "restaurant"]
        case "Restrooms", "Restroom":
            return ["restroom", "bathroom", "toilet"]
        case "Shop":
            return ["shop", "shopping", "store"]
        default:
            return []
        }
    }
}
