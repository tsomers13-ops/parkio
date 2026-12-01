// RideMasterData.swift — Canonical single source of truth for all park attractions.
//
// Architecture
// ────────────
// AttractionType  — high-level classification (ride / show / walkthrough / transport / future).
// MasterAttraction— one struct per attraction; owns every attribute needed by any feature.
// RideMasterData  — namespace with the full static list + computed bridges for:
//                     • RideSeeder    (seedableAttractions)
//                     • RideEnvironmentTable (outdoorStableIDs)
//                     • WaitTimeViewModel / MapViewModel (matchingAliases)
//
// Stable ID contract
// ──────────────────
// stableID = "\(park.rawValue)|\(land)|\(name)"
// This MUST match what RideSeeder.Seed.stableID produces and the `id` field in
// MapCoordinates.json. Never rename `name` or `land` without also updating the
// seeder's migration logic (byParkName lookup) so existing user ride logs survive.
//
// Alias system
// ────────────
// `aliases` holds alternative names the live-data API (ThemeParks.wiki / QueueTimes)
// may return for the same physical attraction. Aliases are normalised and checked in
// WaitTimeViewModel.fastLiveState and MapViewModel.liveMatchKeys so a rename at the
// park (e.g. Aerosmith → The Muppets) doesn't silently break wait-time display.
//
// Data issues fixed vs. scattered per-file approach
// ─────────────────────────────────────────────────
//   • Rock 'n' Roller Coaster: API may still return "Starring Aerosmith" after the
//     2025 rebrand to "Starring The Muppets" — alias ensures matching never breaks.
//   • Journey Into Imagination With Figment: was completely missing from RideSeeder
//     and MapCoordinates.json despite being a live-wait ride at EPCOT.
//   • Gran Fiesta Tour / Expedition Everest / PeopleMover / Barnstormer: display names
//     in MapCoordinates.json differ from seeder names; aliases provide O(1) exact
//     lookup instead of relying solely on the O(M) substring fallback.
//   • Indiana Jones Adventure (Disneyland): API sometimes appends the full subtitle;
//     alias ensures the match doesn't fall through to a false positive.
//   • Animal Kingdom trails + Wildlife Express Train: included as non-seeded
//     entries so future map pins need no per-file additions.
//   • Outdoor/indoor classification is now in one place instead of duplicated
//     between RideEnvironmentTable and scattered comments.

import Foundation

// MARK: - AttractionType

enum AttractionType: String, CaseIterable, Sendable {
    /// Traditional ride with a live wait time — tracked in SwiftData and shown in Best Next Ride.
    case ride
    /// Scheduled theatrical show — no personal wait time (may have general queue / seating).
    case show
    /// Character meet-and-greet experience — no queue; shows scheduled times ("Times vary").
    case characterMeet
    /// Self-paced walkthrough experience — no queue, not tracked.
    case walkthrough
    /// Park transportation (railroad, monorail, riverboat).
    case transport
    /// Announced or under construction — not currently operating.
    case future

    // ── Dining types ──────────────────────────────────────────────────────────
    /// Counter-service restaurant; typically supports mobile order.
    case quickService
    /// Standalone snack kiosk or outdoor cart (no full seating required).
    case snackStand
    /// Seated, waiter-service restaurant; reservations typically recommended.
    case tableService
    /// Bar, lounge, or beverage-led venue with light food offerings.
    case lounge
    /// Seasonal festival booth (e.g. EPCOT Food & Wine, Festival of the Arts).
    case festivalBooth

    /// True for all dining venue types.
    var isDining: Bool {
        switch self {
        case .quickService, .snackStand, .tableService, .lounge, .festivalBooth:
            return true
        default:
            return false
        }
    }
}

// MARK: - EntertainmentTier

/// Presentation / prioritization signal for entertainment content.
///
/// This is display-only metadata. It does NOT affect:
///   • Best Next Ride eligibility (`shouldBeRecommended` is still `type == .ride`)
///   • Ride wait-time logic or `.ride` gating anywhere in the app
///   • Existing attraction filtering (AttractionsListView, MyDayView, etc.)
///   • ThemeParks.wiki live wait-time behavior
///   • Whether an attraction gets an artificial/simulated wait time (it never does)
///
/// It exists purely so discovery surfaces (map, home dashboard, and eventually
/// the Parkio website) can give higher-value entertainment stronger visual
/// weight without introducing a new `AttractionType` case or an ad-hoc boolean
/// flag. Every attraction defaults to `.standard`, so this field is fully
/// additive — no existing `MasterAttraction` call site needs to change.
enum EntertainmentTier: String, Sendable {
    /// Normal shows and entertainment — the default for all content.
    case standard
    /// Higher-value entertainment that deserves stronger discovery/presentation.
    case featured
    /// Entertainment guests organize a significant part of their day around
    /// (e.g. Fantasmic!, Luminous).
    case headliner
}

// MARK: - MasterAttraction

struct MasterAttraction: Sendable {
    /// Canonical display name — also the final component of stableID.
    let name: String
    let park: Park
    /// Canonical land name — must match an entry in `park.lands`.
    let land: String
    let type: AttractionType
    /// True when guests experience weather during the ride or its outdoor queue.
    let isOutdoor: Bool
    /// Map pin priority: 1 = always visible, 2 = default zoom, 3 = zoomed in, nil = no pin.
    let mapPriority: Int?
    /// True when this attraction is inserted into the SwiftData ride list.
    let shouldSeed: Bool
    /// Alternative names the live-data API may return (normalized at lookup time).
    let aliases: [String]
    /// ThemeParks.wiki attraction entity UUID, e.g. "fe75b6ef-07b3-4d4f-b3d0-3498e1b88a23".
    /// `nil` until confirmed via GET /entity/{park.themeparksEntityId}/live.
    /// When present, enables O(1) ID-first wait-time lookup instead of name matching.
    let themeparksEntityId: String?
    /// True when this attraction posts a live posted wait time via the ThemeParks.wiki API.
    ///
    /// Defaults to `true` for `.ride` and `false` for all other types. Override
    /// explicitly with `hasLiveWaitTime: true` for the rare non-ride that posts a live
    /// wait (e.g. Monsters, Inc. Laugh Floor, Zootopia: Better Zoogether!).
    let hasLiveWaitTime: Bool
    /// Parkio editorial dining metadata. Non-nil only when `type.isDining == true`.
    /// Sourced from RideMasterData+Dining.swift. Never user-generated.
    let dining: DiningMetadata?
    /// Presentation/prioritization signal for entertainment content. Display-only —
    /// see `EntertainmentTier` doc comment. Defaults to `.standard` for all content.
    let entertainmentTier: EntertainmentTier
    /// Static Lightning Lane participation (Multi Pass / Single Pass / none). Editorial
    /// data from `LightningLaneTable`; says nothing about today's availability.
    let lightningLane: LightningLaneTier

    // MARK: Designated init

    init(
        _ name: String,
        park: Park,
        land: String,
        type: AttractionType,
        outdoor: Bool            = false,
        map: Int?                = nil,
        seed: Bool,
        aliases: [String]        = [],
        entityId: String?        = nil,
        hasLiveWaitTime: Bool?   = nil,   // nil → infer: true for .ride, false otherwise
        dining: DiningMetadata?  = nil,   // non-nil only for dining venue types
        entertainmentTier: EntertainmentTier = .standard,  // display-only; see EntertainmentTier doc comment
        lightningLane: LightningLaneTier = .none           // assigned from LightningLaneTable in RideMasterData.all
    ) {
        self.name                = name
        self.park                = park
        self.land                = land
        self.type                = type
        self.isOutdoor           = outdoor
        self.mapPriority         = map
        self.shouldSeed          = seed
        self.aliases             = aliases
        self.themeparksEntityId  = entityId
        self.hasLiveWaitTime     = hasLiveWaitTime ?? (type == .ride)
        self.dining              = dining
        self.entertainmentTier   = entertainmentTier
        self.lightningLane       = lightningLane
    }

    /// Copy with the Lightning Lane tier set.
    func withLightningLane(_ tier: LightningLaneTier) -> MasterAttraction {
        MasterAttraction(
            name, park: park, land: land, type: type, outdoor: isOutdoor, map: mapPriority,
            seed: shouldSeed, aliases: aliases, entityId: themeparksEntityId,
            hasLiveWaitTime: hasLiveWaitTime, dining: dining,
            entertainmentTier: entertainmentTier, lightningLane: tier
        )
    }

    // MARK: Derived

    /// "{Park.rawValue}|{land}|{name}" — matches RideSeeder.Seed.stableID and MapCoordinates.json id.
    var stableID: String { "\(park.rawValue)|\(land)|\(name)" }

    /// Backend park identifier (e.g. "magic-kingdom").
    var parkId: String { park.backendId }

    /// Participates in live wait-time lookup and display.
    /// True for all `.ride` types; also true for the handful of non-ride attractions
    /// (shows, walkthroughs) that post a live standby wait via ThemeParks.wiki.
    var shouldUseLiveWaitTimes: Bool { hasLiveWaitTime }

    /// Eligible for Best Next Ride ranking in HomeView and MapView.
    /// Intentionally kept as `type == .ride` — shows with live wait times must NOT
    /// appear in ride recommendations; only traditional ride queues belong there.
    var shouldBeRecommended: Bool { type == .ride }

    /// Appears in My Day ride / attraction picker (excludes dining venues).
    var shouldAppearInRidePicker: Bool { shouldSeed && !type.isDining }

    /// Appears in the My Day dining picker (future feature — type must be a dining variant).
    var shouldAppearInDiningPicker: Bool { shouldSeed && type.isDining }

    /// Gets a map pin (coordinate entry in MapCoordinates.json required separately).
    var shouldAppearOnMap: Bool { mapPriority != nil }
}

// MARK: - RideMasterData

enum RideMasterData {

    // ── Master list ───────────────────────────────────────────────────────────

    static let all: [MasterAttraction] = (
        mkAttractions        + mkDining        +
        epcotAttractions     + epcotDining     +
        dhsAttractions       + dhsDining       +
        akAttractions        + akDining        +
        disneylandAttractions + disneylandDining +
        dcaAttractions       + dcaDining
    ).map { $0.withLightningLane(LightningLaneTable.tier(for: $0)) }

    // ── Seeder bridge ─────────────────────────────────────────────────────────

    /// Attractions that RideSeeder should insert into the SwiftData ride list.
    static var seedableAttractions: [MasterAttraction] {
        all.filter(\.shouldSeed)
    }

    // ── Environment table bridge ──────────────────────────────────────────────

    /// stableIDs of all outdoor attractions — drives RideEnvironmentTable.
    static var outdoorStableIDs: Set<String> {
        Set(all.filter(\.isOutdoor).map(\.stableID))
    }

    // ── Type lookup ───────────────────────────────────────────────────────────

    /// O(1) type lookup by stableID — used by AttractionsListView and map marker views
    /// to determine category-aware display without storing type in SwiftData.
    static let typeByStableID: [String: AttractionType] = {
        var map = [String: AttractionType](minimumCapacity: all.count)
        for a in all { map[a.stableID] = a.type }
        return map
    }()

    // ── Lightning Lane lookup ─────────────────────────────────────────────────

    /// O(1) static Lightning Lane tier by stableID. Absent / `.none` means no label.
    static let lightningLaneByStableID: [String: LightningLaneTier] = {
        var map = [String: LightningLaneTier]()
        for a in all where a.lightningLane != .none { map[a.stableID] = a.lightningLane }
        return map
    }()

    // ── Alias lookup ──────────────────────────────────────────────────────────

    /// Alternative API names for the attraction whose canonical `name` is given.
    /// Called by WaitTimeViewModel.fastLiveState and MapViewModel.liveMatchKeys.
    static func matchingAliases(forName name: String) -> [String] {
        aliasByName[name] ?? []
    }

    private static let aliasByName: [String: [String]] = {
        var map: [String: [String]] = [:]
        // Two parks can share a name (Haunted Mansion, it's a small world); merge so
        // neither park's aliases are dropped.
        for a in all where !a.aliases.isEmpty {
            for alias in a.aliases where !(map[a.name]?.contains(alias) ?? false) {
                map[a.name, default: []].append(alias)
            }
        }
        return map
    }()
}

// MARK: - Private type alias (data-entry convenience)

private typealias MA = MasterAttraction

// MARK: - Walt Disney World — Magic Kingdom

private extension RideMasterData {

    static let mkAttractions: [MasterAttraction] = [

        // ── Main Street, U.S.A. ───────────────────────────────────────────────
        // Map pin label is the shorter "WDW Railroad"; alias keeps custom-canvas
        // pin resolution (MapPinIdentityResolver) an exact match.
        MA("Walt Disney World Railroad",
           park: .magicKingdom, land: "Main Street, U.S.A.",
           type: .transport, outdoor: true, map: 3, seed: true,
           aliases: ["WDW Railroad"]),

        // ── Adventureland ─────────────────────────────────────────────────────
        MA("Pirates of the Caribbean",
           park: .magicKingdom, land: "Adventureland",
           type: .ride, outdoor: false, map: 2, seed: true),

        // Holiday overlay: ThemeParks.wiki lists it as "Jingle Cruise" in the season.
        MA("Jungle Cruise",
           park: .magicKingdom, land: "Adventureland",
           type: .ride, outdoor: true, map: 2, seed: true,
           aliases: ["Jingle Cruise"]),

        MA("Magic Carpets of Aladdin",
           park: .magicKingdom, land: "Adventureland",
           type: .ride, outdoor: true, map: 3, seed: true,
           aliases: ["The Magic Carpets of Aladdin"]),

        // Show — seeded so guests can log it; map: 3 so guests can locate the
        // theatre entrance. Posts a standby wait on ThemeParks.wiki.
        MA("Walt Disney's Enchanted Tiki Room",
           park: .magicKingdom, land: "Adventureland",
           type: .show, outdoor: false, map: 3, seed: true,
           entityId: "6fd1e225-53a0-4a80-a577-4bbc9a471075",
           hasLiveWaitTime: true),

        // Walkthrough — new in the Dec 1 2026 show audit. No map pin until
        // coordinates are added to MapCoordinates.json.
        MA("Swiss Family Treehouse",
           park: .magicKingdom, land: "Adventureland",
           type: .walkthrough, outdoor: true, map: nil, seed: true,
           entityId: "30fe3c64-af71-4c66-a54b-aa61fd7af177"),

        // ── Frontierland ──────────────────────────────────────────────────────
        MA("Big Thunder Mountain Railroad",
           park: .magicKingdom, land: "Frontierland",
           type: .ride, outdoor: true, map: 1, seed: true),

        MA("Tiana's Bayou Adventure",
           park: .magicKingdom, land: "Frontierland",
           type: .ride, outdoor: true, map: 2, seed: true),

        // ── Liberty Square ────────────────────────────────────────────────────
        MA("Haunted Mansion",
           park: .magicKingdom, land: "Liberty Square",
           type: .ride, outdoor: false, map: 1, seed: true,
           aliases: ["The Haunted Mansion"]),

        MA("Liberty Belle Riverboat",
           park: .magicKingdom, land: "Liberty Square",
           type: .transport, outdoor: true, map: 3, seed: true),

        // ── Fantasyland ───────────────────────────────────────────────────────
        MA("Seven Dwarfs Mine Train",
           park: .magicKingdom, land: "Fantasyland",
           type: .ride, outdoor: true, map: 1, seed: true),

        MA("Peter Pan's Flight",
           park: .magicKingdom, land: "Fantasyland",
           type: .ride, outdoor: false, map: 2, seed: true),

        MA("It's a Small World",
           park: .magicKingdom, land: "Fantasyland",
           type: .ride, outdoor: false, map: 2, seed: true,
           aliases: ["it's a small world"]),

        MA("The Many Adventures of Winnie the Pooh",
           park: .magicKingdom, land: "Fantasyland",
           type: .ride, outdoor: false, map: 2, seed: true),

        // En-dash U+2013 in the canonical name; some API responses use an ASCII hyphen.
        // normalizedForMatching() strips both separators to " " (normalizer fix applied),
        // but the alias is included for belt-and-suspenders exact-match speed.
        MA("Under the Sea \u{2013} Journey of The Little Mermaid",
           park: .magicKingdom, land: "Fantasyland",
           type: .ride, outdoor: false, map: 2, seed: true,
           aliases: ["Under the Sea - Journey of The Little Mermaid"]),

        MA("Prince Charming Regal Carrousel",
           park: .magicKingdom, land: "Fantasyland",
           type: .ride, outdoor: true, map: 3, seed: true),

        MA("Mad Tea Party",
           park: .magicKingdom, land: "Fantasyland",
           type: .ride, outdoor: true, map: 3, seed: true),

        MA("Dumbo the Flying Elephant",
           park: .magicKingdom, land: "Fantasyland",
           type: .ride, outdoor: true, map: 3, seed: true),

        // Seeder name is "Barnstormer" (stable ID component); official sign says
        // "The Barnstormer". Alias ensures the longer API name still matches.
        MA("Barnstormer",
           park: .magicKingdom, land: "Fantasyland",
           type: .ride, outdoor: true, map: 3, seed: true,
           aliases: ["The Barnstormer", "The Barnstormer Featuring The Great Goofini"]),

        // map: 3 — large theatre; guests benefit from a pin to locate the entrance.
        // Posts a live standby wait on ThemeParks.wiki.
        MA("Mickey's PhilharMagic",
           park: .magicKingdom, land: "Fantasyland",
           type: .show, outdoor: false, map: 3, seed: true,
           entityId: "7c5e1e02-3a44-4151-9005-44066d5ba1da",
           hasLiveWaitTime: true),

        // Enchanted Tales with Belle — walk-in storytelling show. New in the
        // Dec 1 2026 show audit. No map pin yet.
        MA("Enchanted Tales with Belle",
           park: .magicKingdom, land: "Fantasyland",
           type: .show, outdoor: false, map: nil, seed: true,
           entityId: "e76c93df-31af-49a5-8e2f-752c76c937c9"),

        // ── Tomorrowland ──────────────────────────────────────────────────────
        MA("Space Mountain",
           park: .magicKingdom, land: "Tomorrowland",
           type: .ride, outdoor: false, map: 1, seed: true),

        MA("Buzz Lightyear's Space Ranger Spin",
           park: .magicKingdom, land: "Tomorrowland",
           type: .ride, outdoor: false, map: 2, seed: true),

        MA("Tomorrowland Speedway",
           park: .magicKingdom, land: "Tomorrowland",
           type: .ride, outdoor: true, map: 3, seed: true),

        MA("Astro Orbiter",
           park: .magicKingdom, land: "Tomorrowland",
           type: .ride, outdoor: true, map: 3, seed: true),

        // Seeder name is the short-form "PeopleMover"; official sign and API use
        // the full name. Alias covers exact match before substring fallback fires.
        MA("PeopleMover",
           park: .magicKingdom, land: "Tomorrowland",
           type: .ride, outdoor: true, map: 3, seed: true,
           aliases: ["Tomorrowland Transit Authority PeopleMover"]),

        MA("Tron Lightcycle / Run",
           park: .magicKingdom, land: "Tomorrowland",
           type: .ride, outdoor: true, map: 1, seed: true,
           aliases: ["TRON Lightcycle / Run"]),

        // Monsters, Inc. Laugh Floor — a show-format attraction that posts a live
        // standby wait time via ThemeParks.wiki (hasLiveWaitTime: true).
        MA("Monsters, Inc. Laugh Floor",
           park: .magicKingdom, land: "Tomorrowland",
           type: .show, outdoor: false, map: 3, seed: true,
           hasLiveWaitTime: true),

        // Carousel of Progress — rotating theatre; posts a live wait time.
        // Seeded so guests can add it to their day and see current queue length.
        // A theatre show, not a ride (changed from .ride Dec 1 2026; stableID is
        // unchanged). Still posts a live standby wait, so live waits stay on.
        MA("Carousel of Progress",
           park: .magicKingdom, land: "Tomorrowland",
           type: .show, outdoor: false, map: 3, seed: true,
           aliases: ["Walt Disney's Carousel of Progress"],
           entityId: "8183f3f2-1b59-4b9c-b634-6a863bdf8d84",
           hasLiveWaitTime: true),

        // Hall of Presidents — large indoor theatre in Liberty Square; posts a
        // standby wait on ThemeParks.wiki (as "The Hall of Presidents"). map: 3
        // pin helps guests locate it between show starts.
        MA("Hall of Presidents",
           park: .magicKingdom, land: "Liberty Square",
           type: .show, outdoor: false, map: 3, seed: true,
           aliases: ["The Hall of Presidents"],
           entityId: "2ebfb38c-5cb5-4de1-86c0-f7af14188022",
           hasLiveWaitTime: true),

        // Country Bear Jamboree — Frontierland indoor show; seed: true so guests
        // can block it in My Day. ThemeParks.wiki lists it as
        // "Country Bear Musical Jamboree" and posts a standby wait.
        MA("Country Bear Jamboree",
           park: .magicKingdom, land: "Frontierland",
           type: .show, outdoor: false, map: 3, seed: true,
           aliases: ["Country Bear Musical Jamboree"],
           entityId: "0f57cecf-5502-4503-8bc3-ba84d3708ace",
           hasLiveWaitTime: true),

        // ── Main Street, U.S.A. shows (Dec 1 2026 show audit) ─────────────────
        // Parade and nighttime/daytime stage shows. Exact names and lands are the
        // keys the Parkio website uses for ride ratings — do not rename.
        // Ticketed party shows are intentionally not listed.
        MA("Festival of Fantasy Parade",
           park: .magicKingdom, land: "Main Street, U.S.A.",
           type: .show, outdoor: true, map: nil, seed: true),

        MA("Happily Ever After",
           park: .magicKingdom, land: "Main Street, U.S.A.",
           type: .show, outdoor: true, map: nil, seed: true),

        MA("Mickey's Magical Friendship Faire",
           park: .magicKingdom, land: "Main Street, U.S.A.",
           type: .show, outdoor: true, map: nil, seed: true),

        // ── Character Meet & Greets ───────────────────────────────────────────
        // map: nil until GPS coordinates are added to MapCoordinates.json.
        // shouldSeed: true so these appear in the All Attractions list.

        MA("Mickey Mouse at Town Square Theater",
           park: .magicKingdom, land: "Main Street, U.S.A.",
           type: .characterMeet, outdoor: false, map: nil, seed: true),

        MA("Princess Fairytale Hall",
           park: .magicKingdom, land: "Fantasyland",
           type: .characterMeet, outdoor: false, map: nil, seed: true,
           aliases: [
               "Princess Fairytale Hall Featuring Cinderella",
               "Princess Fairytale Hall Featuring Rapunzel",
               "Princess Fairytale Hall Featuring Tiana",
           ]),

        MA("Pete's Silly Sideshow",
           park: .magicKingdom, land: "Fantasyland",
           type: .characterMeet, outdoor: false, map: nil, seed: true),

        MA("Tinker Bell at Town Square Theater",
           park: .magicKingdom, land: "Main Street, U.S.A.",
           type: .characterMeet, outdoor: false, map: nil, seed: true),
    ]
}

// MARK: - Walt Disney World — EPCOT

private extension RideMasterData {

    static let epcotAttractions: [MasterAttraction] = [

        // ── World Celebration ─────────────────────────────────────────────────
        MA("Spaceship Earth",
           park: .epcot, land: "World Celebration",
           type: .ride, outdoor: false, map: 2, seed: true),

        // Previously missing from RideSeeder and MapCoordinates.json.
        // Journey Into Imagination With Figment has a live posted wait time
        // and is a guest-favourite EPCOT ride — it must be seeded.
        MA("Journey Into Imagination With Figment",
           park: .epcot, land: "World Celebration",
           type: .ride, outdoor: false, map: 2, seed: true,
           aliases: ["Journey Into Imagination with Figment", "Journey Into Imagination"]),

        // ── World Discovery ───────────────────────────────────────────────────
        MA("Guardians of the Galaxy: Cosmic Rewind",
           park: .epcot, land: "World Discovery",
           type: .ride, outdoor: false, map: 1, seed: true),

        MA("Mission: SPACE",
           park: .epcot, land: "World Discovery",
           type: .ride, outdoor: false, map: 2, seed: true),

        MA("Test Track",
           park: .epcot, land: "World Discovery",
           type: .ride, outdoor: false, map: 1, seed: true),

        // ── World Nature ──────────────────────────────────────────────────────
        // "Soarin' Across America" variant scheduled to replace "Soarin' Around the World"
        // from July 2, 2026; alias added ahead of the changeover so the wait time
        // continues to display correctly on both versions of the API name.
        MA("Soarin' Around the World",
           park: .epcot, land: "World Nature",
           type: .ride, outdoor: false, map: 1, seed: true,
           aliases: ["Soarin' Across America"]),

        MA("Living with the Land",
           park: .epcot, land: "World Nature",
           type: .ride, outdoor: false, map: 2, seed: true),

        MA("The Seas with Nemo & Friends",
           park: .epcot, land: "World Nature",
           type: .ride, outdoor: false, map: 2, seed: true),

        // Not seeded and no map pin: it has no ride-rating key and is not in the
        // guest-facing list. Listed so the Lightning Lane table (which names it)
        // matches a real attraction. ThemeParks.wiki entity id from the live feed.
        MA("Disney and Pixar Short Film Festival",
           park: .epcot, land: "World Celebration",
           type: .show, outdoor: false, map: nil, seed: false,
           entityId: "35ed719b-f7f0-488f-8346-4fbf8055d373",
           hasLiveWaitTime: true),

        // map: 3 — show theatre inside The Seas pavilion; pin helps guests locate entry.
        MA("Turtle Talk with Crush",
           park: .epcot, land: "World Nature",
           type: .show, outdoor: false, map: 3, seed: true),

        // Journey of Water, Inspired by Moana — self-guided outdoor walkthrough;
        // no queue, no posted wait time.
        MA("Journey of Water, Inspired by Moana",
           park: .epcot, land: "World Nature",
           type: .walkthrough, outdoor: true, map: nil, seed: true),

        // ── World Showcase ────────────────────────────────────────────────────
        MA("Frozen Ever After",
           park: .epcot, land: "World Showcase",
           type: .ride, outdoor: false, map: 1, seed: true),

        MA("Remy's Ratatouille Adventure",
           park: .epcot, land: "World Showcase",
           type: .ride, outdoor: false, map: 2, seed: true),

        // Seeder name is the short-form; JSON rideName is the full name.
        MA("Gran Fiesta Tour",
           park: .epcot, land: "World Showcase",
           type: .ride, outdoor: false, map: 3, seed: true,
           aliases: ["Gran Fiesta Tour Starring The Three Caballeros"]),

        // The American Adventure — Audio-Animatronics theatrical show inside the
        // American Adventure pavilion. One of EPCOT's marquee attractions; no
        // live posted wait time (continuous-run theater show).
        MA("The American Adventure",
           park: .epcot, land: "World Showcase",
           type: .show, outdoor: false, map: 2, seed: true,
           entityId: "1f542745-cda1-4786-a536-5fff373e5964"),

        // Luminous: The Symphony of Us — nighttime spectacular viewed from the
        // World Showcase promenade around the lagoon. Headliner tier: guests
        // organize a significant part of their EPCOT evening around this show.
        MA("Luminous The Symphony of Us",
           park: .epcot, land: "World Showcase",
           type: .show, outdoor: true, map: 1, seed: true,
           entityId: "3dbf1ff2-eee0-44a9-8cd9-22bf920e81e9",
           entertainmentTier: .headliner),

        // ── Character Meet & Greets ───────────────────────────────────────────
        MA("Disney Character Spot",
           park: .epcot, land: "World Celebration",
           type: .characterMeet, outdoor: false, map: nil, seed: true),

        // Figment at ImageWorks — character meet inside the Imagination pavilion.
        MA("Figment at ImageWorks",
           park: .epcot, land: "World Celebration",
           type: .characterMeet, outdoor: false, map: nil, seed: true),
    ]
}

// MARK: - Walt Disney World — Hollywood Studios

private extension RideMasterData {

    static let dhsAttractions: [MasterAttraction] = [

        // ── Hollywood Boulevard ───────────────────────────────────────────────
        MA("Mickey & Minnie's Runaway Railway",
           park: .hollywoodStudios, land: "Hollywood Boulevard",
           type: .ride, outdoor: false, map: 2, seed: true),

        // ── Echo Lake ─────────────────────────────────────────────────────────
        // En-dash U+2013 in name; API may return a colon variant.
        // WaitTimeViewModel.normalizedForMatching converts both separators to space,
        // so matching works without an alias — but include it for exact-match speed.
        MA("Star Tours \u{2013} The Adventures Continue",
           park: .hollywoodStudios, land: "Echo Lake",
           type: .ride, outdoor: false, map: 2, seed: true,
           aliases: ["Star Tours: The Adventures Continue"]),

        // map: 3 — large outdoor amphitheatre; guests time their route to catch shows.
        MA("Indiana Jones Epic Stunt Spectacular!",
           park: .hollywoodStudios, land: "Echo Lake",
           type: .show, outdoor: true, map: 3, seed: true),

        // For the First Time in Forever: A Frozen Sing-Along Celebration — Echo Lake
        // indoor theatre; seeded so guests can schedule the show in My Day.
        MA("For the First Time in Forever: A Frozen Sing-Along Celebration",
           park: .hollywoodStudios, land: "Echo Lake",
           type: .show, outdoor: false, map: 3, seed: true,
           aliases: ["Frozen Sing-Along Celebration"],
           entityId: "d91a0e9a-8652-4036-822f-e7b12b381273"),

        // ── Sunset Boulevard ──────────────────────────────────────────────────
        MA("The Twilight Zone Tower of Terror",
           park: .hollywoodStudios, land: "Sunset Boulevard",
           type: .ride, outdoor: false, map: 1, seed: true),

        // CRITICAL alias: ride was rebranded from Aerosmith to The Muppets (2025).
        // ThemeParks.wiki may still return the Aerosmith name. Without this alias,
        // the live wait time silently fails to match on the Home screen and map.
        MA("Rock 'n' Roller Coaster Starring The Muppets",
           park: .hollywoodStudios, land: "Sunset Boulevard",
           type: .ride, outdoor: false, map: 2, seed: true,
           aliases: [
               "Rock 'n' Roller Coaster Starring Aerosmith",
               "Rock 'n' Roller Coaster",
           ]),

        // Beauty and the Beast – Live on Stage — Sunset Boulevard outdoor amphitheatre.
        // seed: true so guests can plan the show. No live wait time.
        MA("Beauty and the Beast \u{2013} Live on Stage",
           park: .hollywoodStudios, land: "Sunset Boulevard",
           type: .show, outdoor: true, map: 3, seed: true,
           aliases: ["Beauty and the Beast: Live on Stage"],
           entityId: "375197ac-27ac-41f7-bd93-f4e9b9fc4d5d"),

        // Fantasmic! -- the park's marquee nighttime spectacular, staged at the
        // Hollywood Hills Amphitheater. Currently Sundays-only per the 2026 guide.
        // Headliner tier: guests organize a significant part of their evening
        // around this show.
        MA("Fantasmic!",
           park: .hollywoodStudios, land: "Sunset Boulevard",
           type: .show, outdoor: true, map: 1, seed: true,
           entityId: "42328c39-76ab-4f03-b862-4206c8d9f7bb",
           entertainmentTier: .headliner),

        // Disney Villains: Unfairly Ever After -- stage show inside the Sunset
        // Showcase theater. No live posted wait time.
        MA("Disney Villains: Unfairly Ever After",
           park: .hollywoodStudios, land: "Sunset Boulevard",
           type: .show, outdoor: false, map: 3, seed: true,
           entityId: "69cb35f2-c58e-4b44-88c9-ea0cc720e075"),

        // ── Toy Story Land ────────────────────────────────────────────────────
        MA("Slinky Dog Dash",
           park: .hollywoodStudios, land: "Toy Story Land",
           type: .ride, outdoor: true, map: 1, seed: true),

        MA("Alien Swirling Saucers",
           park: .hollywoodStudios, land: "Toy Story Land",
           type: .ride, outdoor: true, map: 3, seed: true),

        MA("Toy Story Mania!",
           park: .hollywoodStudios, land: "Toy Story Land",
           type: .ride, outdoor: false, map: 3, seed: true),

        // ── Star Wars: Galaxy's Edge ──────────────────────────────────────────
        MA("Star Wars: Rise of the Resistance",
           park: .hollywoodStudios, land: "Star Wars: Galaxy's Edge",
           type: .ride, outdoor: false, map: 1, seed: true),

        MA("Millennium Falcon: Smugglers Run",
           park: .hollywoodStudios, land: "Star Wars: Galaxy's Edge",
           type: .ride, outdoor: false, map: 1, seed: true),

        // Animation Courtyard section
        // Walt Disney Presents -- walk-through exhibit (Disney/Pixar movie
        // previews and a Walt Disney biography display) ending in a theater
        // presentation. Self-paced; no live posted wait time.
        MA("Walt Disney Presents",
           park: .hollywoodStudios, land: "Animation Courtyard",
           type: .walkthrough, outdoor: false, map: 3, seed: true,
           entityId: "d7669edc-eaa1-4af2-bbb5-6e98df564166"),

        // The Little Mermaid -- A Musical Adventure -- indoor stage musical.
        MA("The Little Mermaid \u{2013} A Musical Adventure",
           park: .hollywoodStudios, land: "Animation Courtyard",
           type: .show, outdoor: false, map: 3, seed: true,
           entityId: "a7763ca6-bca3-4e78-b75c-22886aa06bec"),

        // Disney Jr. Mickey Mouse Clubhouse Live! -- newly opened per the 2026
        // guide. Indoor stage show for young children.
        MA("Disney Jr. Mickey Mouse Clubhouse Live!",
           park: .hollywoodStudios, land: "Animation Courtyard",
           type: .show, outdoor: false, map: 3, seed: true,
           entityId: "1bbce25c-36eb-4d16-9216-4a1bbd46932b"),

        // ── Character Meet & Greets ───────────────────────────────────────────
        MA("Star Wars Character Experiences",
           park: .hollywoodStudios, land: "Star Wars: Galaxy's Edge",
           type: .characterMeet, outdoor: true, map: nil, seed: true),

        MA("Disney Characters at Launch Bay",
           park: .hollywoodStudios, land: "Hollywood Boulevard",
           type: .characterMeet, outdoor: false, map: nil, seed: true),
    ]
}

// MARK: - Walt Disney World — Animal Kingdom

private extension RideMasterData {

    static let akAttractions: [MasterAttraction] = [

        // ── Discovery Island ──────────────────────────────────────────────────
        // Zootopia: Better Zoogether! is a standby-queue show experience that
        // posts a live wait time — keep seeded and live-wait eligible.
        MA("Zootopia: Better Zoogether!",
           park: .animalKingdom, land: "Discovery Island",
           type: .show, outdoor: true, map: 3, seed: true,
           hasLiveWaitTime: true),

        // ── Africa ────────────────────────────────────────────────────────────
        MA("Kilimanjaro Safaris",
           park: .animalKingdom, land: "Africa",
           type: .ride, outdoor: true, map: 1, seed: true),

        MA("Gorilla Falls Exploration Trail",
           park: .animalKingdom, land: "Africa",
           type: .walkthrough, outdoor: true, map: nil, seed: true),

        // Wildlife Express Train connects Africa to Rafiki's Planet Watch.
        MA("Wildlife Express Train",
           park: .animalKingdom, land: "Africa",
           type: .transport, outdoor: true, map: nil, seed: true),

        // ── Asia ──────────────────────────────────────────────────────────────
        // Seeder name is the short-form; JSON rideName and API use the full subtitle.
        MA("Expedition Everest",
           park: .animalKingdom, land: "Asia",
           type: .ride, outdoor: true, map: 1, seed: true,
           aliases: [
               "Expedition Everest - Legend of the Forbidden Mountain",
               "Expedition Everest: Legend of the Forbidden Mountain",
           ]),

        MA("Kali River Rapids",
           park: .animalKingdom, land: "Asia",
           type: .ride, outdoor: true, map: 2, seed: true),

        MA("Maharajah Jungle Trek",
           park: .animalKingdom, land: "Asia",
           type: .walkthrough, outdoor: true, map: nil, seed: true),

        // ── Pandora – The World of Avatar ─────────────────────────────────────
        MA("Avatar Flight of Passage",
           park: .animalKingdom, land: "Pandora",
           type: .ride, outdoor: false, map: 1, seed: true),

        MA("Na'vi River Journey",
           park: .animalKingdom, land: "Pandora",
           type: .ride, outdoor: false, map: 2, seed: true),

        // ── Shows ─────────────────────────────────────────────────────────────
        // Festival of the Lion King — indoor, Africa theatre; map: 3 so guests can plan
        // their route to the Harambe Theatre. One of the most-attended Disney shows.
        MA("Festival of the Lion King",
           park: .animalKingdom, land: "Africa",
           type: .show, outdoor: false, map: 3, seed: true),

        // UP! A Great Bird Adventure — outdoor amphitheatre, Asia; map: 3.
        MA("UP! A Great Bird Adventure",
           park: .animalKingdom, land: "Asia",
           type: .show, outdoor: false, map: 3, seed: true),

        // Finding Nemo: The Big Blue...and Beyond! — formerly Theater in the Wild
        // (DinoLand U.S.A.); venue persists post-DinoLand transformation (April 2026).
        // map: 3 — large indoor theatre; land assignment may need updating once
        // the replacement area name is confirmed.
        MA("Finding Nemo: The Big Blue...and Beyond!",
           park: .animalKingdom, land: "Discovery Island",
           type: .show, outdoor: false, map: 3, seed: true),

        // ── Character Meet & Greets ───────────────────────────────────────────
        // Canonical stable ID uses the original seeder name.
        // "Adventurers Outpost" is the current ThemeParks.wiki entity name —
        // added as an alias so wait-time and map lookups match without a stableID rename.
        MA("Character Greetings at Discovery Island",
           park: .animalKingdom, land: "Discovery Island",
           type: .characterMeet, outdoor: true, map: nil, seed: true,
           aliases: ["Adventurers Outpost"]),
    ]
}

// MARK: - Disneyland

private extension RideMasterData {

    static let disneylandAttractions: [MasterAttraction] = [

        // ── Main Street, U.S.A. ───────────────────────────────────────────────
        MA("Disneyland Railroad",
           park: .disneyland, land: "Main Street, U.S.A.",
           type: .transport, outdoor: true, map: 3, seed: true),

        MA("Main Street Vehicles",
           park: .disneyland, land: "Main Street, U.S.A.",
           type: .transport, outdoor: true, map: 3, seed: true),

        // ── Adventureland ─────────────────────────────────────────────────────
        MA("Jungle Cruise",
           park: .disneyland, land: "Adventureland",
           type: .ride, outdoor: true, map: 2, seed: true),

        MA("Indiana Jones Adventure",
           park: .disneyland, land: "Adventureland",
           type: .ride, outdoor: false, map: 1, seed: true,
           aliases: ["Indiana Jones Adventure: Temple of the Forbidden Eye"]),

        MA("Enchanted Tiki Room",
           park: .disneyland, land: "Adventureland",
           type: .show, outdoor: false, map: 3, seed: true),

        // ── New Orleans Square ────────────────────────────────────────────────
        MA("Pirates of the Caribbean",
           park: .disneyland, land: "New Orleans Square",
           type: .ride, outdoor: false, map: 2, seed: true),

        // Holiday overlay: "Haunted Mansion Holiday" in the feed during the season.
        MA("Haunted Mansion",
           park: .disneyland, land: "New Orleans Square",
           type: .ride, outdoor: false, map: 1, seed: true,
           aliases: ["The Haunted Mansion", "Haunted Mansion Holiday"]),

        // ── Critter Country ───────────────────────────────────────────────────
        MA("The Many Adventures of Winnie the Pooh",
           park: .disneyland, land: "Bayou Country",
           type: .ride, outdoor: false, map: 2, seed: true),

        MA("Tiana's Bayou Adventure",
           park: .disneyland, land: "Bayou Country",
           type: .ride, outdoor: true, map: 2, seed: true),

        // ── Frontierland ──────────────────────────────────────────────────────
        MA("Big Thunder Mountain Railroad",
           park: .disneyland, land: "Frontierland",
           type: .ride, outdoor: true, map: 1, seed: true),

        MA("Sailing Ship Columbia",
           park: .disneyland, land: "Frontierland",
           type: .transport, outdoor: true, map: 3, seed: true),

        MA("Mark Twain Riverboat",
           park: .disneyland, land: "Frontierland",
           type: .transport, outdoor: true, map: 3, seed: true),

        MA("Pirate's Lair on Tom Sawyer Island",
           park: .disneyland, land: "Frontierland",
           type: .walkthrough, outdoor: true, map: 3, seed: true),

        // ── Fantasyland ───────────────────────────────────────────────────────
        MA("Matterhorn Bobsleds",
           park: .disneyland, land: "Fantasyland",
           type: .ride, outdoor: true, map: 1, seed: true),

        // Holiday overlay: the feed's name is literally "it's a small world" Holiday,
        // straight double quotes included.
        MA("It's a Small World",
           park: .disneyland, land: "Fantasyland",
           type: .ride, outdoor: false, map: 3, seed: true,
           aliases: ["it's a small world", "\"it's a small world\" Holiday"]),

        MA("Peter Pan's Flight",
           park: .disneyland, land: "Fantasyland",
           type: .ride, outdoor: false, map: 2, seed: true),

        MA("Snow White's Enchanted Wish",
           park: .disneyland, land: "Fantasyland",
           type: .ride, outdoor: false, map: 2, seed: true),

        MA("Pinocchio's Daring Journey",
           park: .disneyland, land: "Fantasyland",
           type: .ride, outdoor: false, map: 3, seed: true),

        MA("Mr. Toad's Wild Ride",
           park: .disneyland, land: "Fantasyland",
           type: .ride, outdoor: false, map: 3, seed: true),

        MA("Alice in Wonderland",
           park: .disneyland, land: "Fantasyland",
           type: .ride, outdoor: false, map: 3, seed: true),

        MA("Casey Jr. Circus Train",
           park: .disneyland, land: "Fantasyland",
           type: .ride, outdoor: true, map: 3, seed: true),

        MA("Storybook Land Canal Boats",
           park: .disneyland, land: "Fantasyland",
           type: .ride, outdoor: true, map: 3, seed: true),

        MA("Dumbo the Flying Elephant",
           park: .disneyland, land: "Fantasyland",
           type: .ride, outdoor: true, map: 3, seed: true),

        MA("King Arthur Carrousel",
           park: .disneyland, land: "Fantasyland",
           type: .ride, outdoor: true, map: 3, seed: true),

        MA("Mad Tea Party",
           park: .disneyland, land: "Fantasyland",
           type: .ride, outdoor: true, map: 3, seed: true),

        // ── Mickey's Toontown ─────────────────────────────────────────────────
        MA("Mickey & Minnie's Runaway Railway",
           park: .disneyland, land: "Mickey's Toontown",
           type: .ride, outdoor: false, map: 2, seed: true),

        MA("Chip 'n' Dale's GADGETcoaster",
           park: .disneyland, land: "Mickey's Toontown",
           type: .ride, outdoor: true, map: 3, seed: true),

        MA("Roger Rabbit's Car Toon Spin",
           park: .disneyland, land: "Mickey's Toontown",
           type: .ride, outdoor: false, map: 2, seed: true),

        // ── Tomorrowland ──────────────────────────────────────────────────────
        MA("Space Mountain",
           park: .disneyland, land: "Tomorrowland",
           type: .ride, outdoor: false, map: 1, seed: true),

        MA("Star Tours \u{2013} The Adventures Continue",
           park: .disneyland, land: "Tomorrowland",
           type: .ride, outdoor: false, map: 2, seed: true,
           aliases: ["Star Tours: The Adventures Continue"]),

        MA("Buzz Lightyear Astro Blasters",
           park: .disneyland, land: "Tomorrowland",
           type: .ride, outdoor: false, map: 2, seed: true),

        MA("Autopia",
           park: .disneyland, land: "Tomorrowland",
           type: .ride, outdoor: true, map: 3, seed: true),

        MA("Finding Nemo Submarine Voyage",
           park: .disneyland, land: "Tomorrowland",
           type: .ride, outdoor: true, map: 3, seed: true),

        MA("Astro Orbitor",
           park: .disneyland, land: "Tomorrowland",
           type: .ride, outdoor: true, map: 3, seed: true),

        MA("Disneyland Monorail",
           park: .disneyland, land: "Tomorrowland",
           type: .transport, outdoor: true, map: 3, seed: true),

        // ── Star Wars: Galaxy's Edge ──────────────────────────────────────────
        MA("Star Wars: Rise of the Resistance",
           park: .disneyland, land: "Star Wars: Galaxy's Edge",
           type: .ride, outdoor: false, map: 1, seed: true),

        MA("Millennium Falcon: Smugglers Run",
           park: .disneyland, land: "Star Wars: Galaxy's Edge",
           type: .ride, outdoor: false, map: 2, seed: true),

        // ── Character Meet & Greets ───────────────────────────────────────────
        MA("Mickey & Friends Character Greetings",
           park: .disneyland, land: "Mickey's Toontown",
           type: .characterMeet, outdoor: true, map: nil, seed: true),

        MA("Character Greetings at Town Square",
           park: .disneyland, land: "Main Street, U.S.A.",
           type: .characterMeet, outdoor: false, map: nil, seed: true),
    ]
}

// MARK: - Disney California Adventure

private extension RideMasterData {

    static let dcaAttractions: [MasterAttraction] = [

        // ── Buena Vista Street ────────────────────────────────────────────────
        MA("Red Car Trolley",
           park: .californiaAdventure, land: "Buena Vista Street",
           type: .transport, outdoor: true, map: 3, seed: true),

        // ── Hollywood Land ────────────────────────────────────────────────────
        MA("Monsters, Inc. Mike & Sulley to the Rescue!",
           park: .californiaAdventure, land: "Hollywood Land",
           type: .ride, outdoor: false, map: 2, seed: true),

        // ── Avengers Campus ───────────────────────────────────────────────────
        MA("Guardians of the Galaxy \u{2013} Mission: BREAKOUT!",
           park: .californiaAdventure, land: "Avengers Campus",
           type: .ride, outdoor: false, map: 1, seed: true),

        MA("WEB SLINGERS: A Spider-Man Adventure",
           park: .californiaAdventure, land: "Avengers Campus",
           type: .ride, outdoor: false, map: 2, seed: true),

        // ── Cars Land ─────────────────────────────────────────────────────────
        MA("Radiator Springs Racers",
           park: .californiaAdventure, land: "Cars Land",
           type: .ride, outdoor: true, map: 1, seed: true),

        // Holiday overlay: "Luigi's Joy to the Whirl" in the feed during the season.
        MA("Luigi's Rollickin' Roadsters",
           park: .californiaAdventure, land: "Cars Land",
           type: .ride, outdoor: true, map: 3, seed: true,
           aliases: ["Luigi's Joy to the Whirl"]),

        // Holiday overlay: "Mater's Jingle Jamboree" in the feed during the season.
        MA("Mater's Junkyard Jamboree",
           park: .californiaAdventure, land: "Cars Land",
           type: .ride, outdoor: true, map: 3, seed: true,
           aliases: ["Mater's Jingle Jamboree"]),

        // ── Pixar Pier ────────────────────────────────────────────────────────
        MA("Incredicoaster",
           park: .californiaAdventure, land: "Pixar Pier",
           type: .ride, outdoor: true, map: 1, seed: true),

        MA("Toy Story Midway Mania!",
           park: .californiaAdventure, land: "Pixar Pier",
           type: .ride, outdoor: false, map: 2, seed: true),

        MA("Pixar Pal-A-Round",
           park: .californiaAdventure, land: "Pixar Pier",
           type: .ride, outdoor: true, map: 3, seed: true),

        MA("Inside Out Emotional Whirlwind",
           park: .californiaAdventure, land: "Pixar Pier",
           type: .ride, outdoor: true, map: 2, seed: true),

        MA("Jessie's Critter Carousel",
           park: .californiaAdventure, land: "Pixar Pier",
           type: .ride, outdoor: true, map: 3, seed: true),

        MA("The Little Mermaid \u{2013} Ariel's Undersea Adventure",
           park: .californiaAdventure, land: "Pixar Pier",
           type: .ride, outdoor: false, map: 3, seed: true),

        // ── Paradise Gardens Park ─────────────────────────────────────────────
        MA("Goofy's Sky School",
           park: .californiaAdventure, land: "Paradise Gardens Park",
           type: .ride, outdoor: true, map: 3, seed: true),

        MA("Silly Symphony Swings",
           park: .californiaAdventure, land: "Paradise Gardens Park",
           type: .ride, outdoor: true, map: 3, seed: true),

        MA("Golden Zephyr",
           park: .californiaAdventure, land: "Paradise Gardens Park",
           type: .ride, outdoor: true, map: 3, seed: true),

        // ── Grizzly Peak ──────────────────────────────────────────────────────
        // DCA's Soarin' may be reported by the API as any of several variant names.
        // The MapViewModel already has a special-case prefix check for "soarin" —
        // aliases are added here for the WaitTimeViewModel path and for completeness.
        // "Soarin' Across America" variant scheduled from July 2, 2026; alias added
        // ahead of the changeover (same as the EPCOT entry).
        MA("Soarin'",
           park: .californiaAdventure, land: "Grizzly Peak",
           type: .ride, outdoor: false, map: 2, seed: true,
           aliases: ["Soarin' Around the World", "Soarin' Over California", "Soarin' Across America"]),

        MA("Grizzly River Run",
           park: .californiaAdventure, land: "Grizzly Peak",
           type: .ride, outdoor: true, map: 2, seed: true),

        // ── Character Meet & Greets ───────────────────────────────────────────
        MA("Marvel Character Greetings",
           park: .californiaAdventure, land: "Avengers Campus",
           type: .characterMeet, outdoor: true, map: nil, seed: true),

        MA("Character Greetings at Buena Vista Street",
           park: .californiaAdventure, land: "Buena Vista Street",
           type: .characterMeet, outdoor: true, map: nil, seed: true),
    ]
}

// MARK: - DEBUG validation

#if DEBUG
extension RideMasterData {

    /// Run at app launch (DEBUG only) to catch data integrity issues early.
    static func validate() {
        var issues = 0

        // ── 1. Duplicate stable IDs ─────────────────────────────────────────
        let ids = all.map(\.stableID)
        let dupIDs = Dictionary(grouping: ids, by: { $0 })
            .filter { $0.value.count > 1 }.keys.sorted()
        for id in dupIDs {
            print("⚠️ RideMasterData: duplicate stableID '\(id)'")
            issues += 1
        }

        // ── 2. Missing land ─────────────────────────────────────────────────
        for a in all where a.land.isEmpty {
            print("⚠️ RideMasterData: '\(a.name)' [\(a.park.rawValue)] has an empty land")
            issues += 1
        }

        // ── 3. Park / land consistency against Park.lands ──────────────────
        for a in all {
            if !a.park.lands.contains(a.land) {
                print("⚠️ RideMasterData: '\(a.name)' land '\(a.land)' is not in Park.lands for \(a.park.rawValue)")
                issues += 1
            }
        }

        // ── 4. Seeded rides should have a map priority ─────────────────────
        //    (missing coordinates in MapCoordinates.json is caught separately
        //     by MapCoordinateService.validate — just flag the priority gap here)
        for a in all where a.shouldSeed && a.mapPriority == nil {
            print("ℹ️ RideMasterData: '\(a.name)' [\(a.park.rawValue)] is seeded but has no map priority — add coordinates if it should appear on the map")
        }

        // ── 5. Aliases on non-wait-time attractions ────────────────────────
        //    Aliases drive WaitTimeViewModel name matching; they are also used
        //    by MapViewModel for coordinate lookups. Having them on an attraction
        //    with shouldUseLiveWaitTimes=false is informational (used for map
        //    matching) but won't affect wait-time display. Logged here so the
        //    data author can confirm intent.
        for a in all where !a.shouldUseLiveWaitTimes && !a.aliases.isEmpty {
            print("ℹ️ RideMasterData: '\(a.name)' has aliases but shouldUseLiveWaitTimes=false — aliases used for map matching only")
        }

        // ── 6. DinoLand U.S.A. removed — assert no re-introduction ────────
        //    DINOSAUR and DinoLand U.S.A. were removed from Animal Kingdom
        //    in April 2026. This guard prevents accidental re-addition.
        let dinolandEntries = all.filter {
            $0.park == .animalKingdom && $0.land == "DinoLand U.S.A."
        }
        for entry in dinolandEntries {
            print("⚠️ RideMasterData: '\(entry.name)' is listed under DinoLand U.S.A. (Animal Kingdom) — this land was removed; use a different land or remove the attraction.")
            issues += 1
        }

        // ── 7. ThemeParks entity ID coverage ──────────────────────────────
        //    Seeded rides without a themeparksEntityId fall back to name-based
        //    wait-time matching; flagged as informational (not an error) until
        //    IDs are confirmed via:
        //    GET https://api.themeparks.wiki/v1/entity/{park.themeparksEntityId}/live
        let seedableWithMap   = seedableAttractions.filter { $0.mapPriority != nil }
        let withEntityId      = seedableWithMap.filter { $0.themeparksEntityId != nil }
        let missingEntityId   = seedableWithMap.filter { $0.themeparksEntityId == nil }
        if missingEntityId.isEmpty {
            print("✅ RideMasterData: all \(seedableWithMap.count) map-eligible seeded rides have ThemeParks entity IDs.")
        } else {
            print("ℹ️ RideMasterData: ThemeParks entity ID coverage \(withEntityId.count)/\(seedableWithMap.count) — \(missingEntityId.count) seeded map rides missing IDs:")
            let byPark = Dictionary(grouping: missingEntityId, by: { $0.park.rawValue })
            for parkKey in byPark.keys.sorted() {
                let names = byPark[parkKey]!.map(\.name).sorted()
                print("  [\(parkKey)] — \(names.joined(separator: ", "))")
            }
            print("  → Confirm IDs via GET https://api.themeparks.wiki/v1/entity/{park.themeparksEntityId}/live")
            print("  → Then add entityId: \"<uuid>\" to each MasterAttraction and its MapCoordinates.json entry.")
        }

        if issues == 0 {
            print("✅ RideMasterData: all \(all.count) attractions passed validation (\(seedableAttractions.count) seeded)")
        } else {
            print("⚠️ RideMasterData: \(issues) issue(s) found — see above")
        }
    }
}
#endif
