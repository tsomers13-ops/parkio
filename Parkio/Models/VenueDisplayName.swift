// VenueDisplayName.swift — a display-only suffix for venues that serve Starbucks.
//
// Guests look for "Starbucks", not "Creature Comforts", so the four park
// venues that serve it show "(Starbucks)" after their name. This is text for
// the screen only: the venue's stored name and its stableID are untouched, so
// ratings, visit logs, wait-time lookups and every saved key still match.
//
// Keyed by stableID ("{Park.rawValue}|{land}|{name}"). Only add a venue that
// Disney publishes as a Starbucks location.

import Foundation

enum VenueDisplayName {

    /// stableIDs of the park venues that serve Starbucks.
    static let starbucksIDs: Set<String> = [
        "Magic Kingdom|Main Street, U.S.A.|Main Street Bakery",
        // Connections Café & Eatery is one location in World Celebration; the
        // map and the dining list carry it as "Connections Eatery".
        "EPCOT|World Celebration|Connections Eatery",
        "Hollywood Studios|Hollywood Boulevard|Trolley Car Café",
        "Animal Kingdom|Discovery Island|Creature Comforts",
    ]

    static let starbucksSuffix = "(Starbucks)"

    /// `name` as shown to guests: "Creature Comforts (Starbucks)" for a
    /// Starbucks venue, otherwise unchanged.
    static func text(_ name: String, id: String) -> String {
        starbucksIDs.contains(id) ? "\(name) \(starbucksSuffix)" : name
    }
}
