// LightningLane.swift — static, per-ride Lightning Lane tier.
//
// The tier answers one question: does this ride take part in Lightning Lane at
// all? It is editorial data, set from the ThemeParks.wiki live feed on
// Dec 1 2026, and it never changes at runtime. It deliberately says nothing
// about today's availability, return times, prices or sold-out state — a ride
// listed as Multi Pass is labelled Multi Pass whether or not a slot exists.
//
// Matching: each list below is checked against its park's attractions by name
// or alias, ignoring case, punctuation, dash style and a leading "The", because
// the feed's names differ slightly from ours (hyphen vs en dash, "The" prefix).
// `unmatchedNames` must be empty — a test fails if a listed name matches nothing.

import Foundation

enum LightningLaneTier: String, Sendable {
    case none
    case multiPass
    case singlePass

    /// Short label for a list row. nil for `.none`.
    var rowLabel: String? {
        switch self {
        case .none:       return nil
        case .multiPass:  return "Multi Pass"
        case .singlePass: return "Single Pass"
        }
    }

    /// The line shown on the detail screen. nil for `.none`.
    var detailLine: String? {
        switch self {
        case .none:       return nil
        case .multiPass:  return "Lightning Lane Multi Pass offered. It may be sold out or unavailable today."
        case .singlePass: return "Lightning Lane Single Pass offered. It may be sold out or unavailable today."
        }
    }
}

enum LightningLaneTable {

    struct Entry: Sendable {
        let park: Park
        let tier: LightningLaneTier
        let names: [String]
    }

    static let entries: [Entry] = [

        // ── Magic Kingdom ─────────────────────────────────────────────────────
        Entry(park: .magicKingdom, tier: .singlePass, names: [
            "Seven Dwarfs Mine Train",
            "TRON Lightcycle / Run",
        ]),
        Entry(park: .magicKingdom, tier: .multiPass, names: [
            "Buzz Lightyear's Space Ranger Spin", "Jungle Cruise", "Peter Pan's Flight",
            "it's a small world", "Pirates of the Caribbean", "Space Mountain",
            "Big Thunder Mountain Railroad", "Mad Tea Party", "Mickey's PhilharMagic",
            "Monsters, Inc. Laugh Floor", "The Magic Carpets of Aladdin", "Tomorrowland Speedway",
            "Dumbo the Flying Elephant", "The Barnstormer",
            "Under the Sea - Journey of The Little Mermaid", "Haunted Mansion",
            "The Many Adventures of Winnie the Pooh", "Tiana's Bayou Adventure",
        ]),

        // ── EPCOT ─────────────────────────────────────────────────────────────
        Entry(park: .epcot, tier: .singlePass, names: [
            "Guardians of the Galaxy: Cosmic Rewind",
        ]),
        Entry(park: .epcot, tier: .multiPass, names: [
            "Remy's Ratatouille Adventure", "Soarin' Across America", "Living with the Land",
            "Mission: SPACE", "Turtle Talk With Crush", "Spaceship Earth",
            "Journey Into Imagination With Figment", "The Seas with Nemo & Friends",
            "Disney and Pixar Short Film Festival", "Frozen Ever After", "Test Track",
        ]),

        // ── Hollywood Studios ─────────────────────────────────────────────────
        Entry(park: .hollywoodStudios, tier: .singlePass, names: [
            "Star Wars: Rise of the Resistance",
        ]),
        Entry(park: .hollywoodStudios, tier: .multiPass, names: [
            "Mickey & Minnie's Runaway Railway", "Toy Story Mania!",
            "Rock 'n' Roller Coaster Starring The Muppets", "Slinky Dog Dash",
            "The Twilight Zone Tower of Terror", "Alien Swirling Saucers",
            "Millennium Falcon: Smugglers Run", "Star Tours - The Adventures Continue",
        ]),

        // ── Animal Kingdom ────────────────────────────────────────────────────
        Entry(park: .animalKingdom, tier: .singlePass, names: [
            "Avatar Flight of Passage",
        ]),
        Entry(park: .animalKingdom, tier: .multiPass, names: [
            "Na'vi River Journey", "Zootopia: Better Zoogether!", "Expedition Everest",
            "Kali River Rapids", "Kilimanjaro Safaris",
        ]),

        // ── Disneyland ────────────────────────────────────────────────────────
        Entry(park: .disneyland, tier: .singlePass, names: [
            "Star Wars: Rise of the Resistance",
        ]),
        Entry(park: .disneyland, tier: .multiPass, names: [
            "Indiana Jones Adventure", "Roger Rabbit's Car Toon Spin", "Space Mountain",
            "Haunted Mansion", "Buzz Lightyear Astro Blasters", "Mickey & Minnie's Runaway Railway",
            "Millennium Falcon: Smugglers Run", "Star Tours - The Adventures Continue",
            "it's a small world", "Autopia", "Big Thunder Mountain Railroad",
            "Matterhorn Bobsleds", "Tiana's Bayou Adventure",
        ]),

        // ── Disney California Adventure ───────────────────────────────────────
        Entry(park: .californiaAdventure, tier: .singlePass, names: [
            "Radiator Springs Racers",
        ]),
        Entry(park: .californiaAdventure, tier: .multiPass, names: [
            "Toy Story Midway Mania!", "Monsters, Inc. Mike & Sulley to the Rescue!",
            "WEB SLINGERS: A Spider-Man Adventure", "Guardians of the Galaxy - Mission: BREAKOUT!",
            "Soarin'", "Grizzly River Run", "The Little Mermaid - Ariel's Undersea Adventure",
            "Incredicoaster",
        ]),
    ]

    // MARK: - Matching

    /// Case, punctuation, dash style, curly quotes and a leading "The" do not matter.
    /// (Self-contained: WaitTimeViewModel's normalizer is main-actor isolated and
    /// this runs while the static master list is being built.)
    static func normalize(_ name: String) -> String {
        var s = name.lowercased()
        for (from, to) in [("\u{2019}", "'"), ("\u{2018}", "'"), ("\u{02BC}", "'"),
                           ("™", ""), ("®", ""), ("!", ""), ("~", ""), (":", ""),
                           ("\u{2013}", " "), ("\u{2014}", " "), ("-", " "), ("/", " ")] {
            s = s.replacingOccurrences(of: from, with: to)
        }
        s = s.components(separatedBy: .whitespaces).filter { !$0.isEmpty }.joined(separator: " ")
        if s.hasPrefix("the ") { s.removeFirst(4) }
        return s
    }

    private static func keys(for attraction: MasterAttraction) -> Set<String> {
        Set(([attraction.name] + attraction.aliases).map(normalize))
    }

    /// The tier for an attraction. Dining venues are never in the table.
    static func tier(for attraction: MasterAttraction) -> LightningLaneTier {
        guard !attraction.type.isDining else { return .none }
        let mine = keys(for: attraction)
        for entry in entries where entry.park == attraction.park {
            if entry.names.contains(where: { mine.contains(normalize($0)) }) {
                return entry.tier
            }
        }
        return .none
    }

    /// Listed names that match no attraction in their park. Always empty when
    /// the table and the master list agree.
    static func unmatchedNames(in attractions: [MasterAttraction]) -> [String] {
        var missing: [String] = []
        for entry in entries {
            let parkKeys = attractions
                .filter { $0.park == entry.park && !$0.type.isDining }
                .reduce(into: Set<String>()) { $0.formUnion(keys(for: $1)) }
            for name in entry.names where !parkKeys.contains(normalize(name)) {
                missing.append("\(entry.park.rawValue): \(name)")
            }
        }
        return missing
    }
}
