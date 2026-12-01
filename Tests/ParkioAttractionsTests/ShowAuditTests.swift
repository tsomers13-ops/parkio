// ShowAuditTests.swift — the Dec 1 2026 show audit.
//
// Seeded shows and walkthroughs must be listable in each park's Shows filter,
// Mickey's PhilharMagic must be seeded with live waits, and the new seeds must
// reach existing installs without touching any guest's logs.

import XCTest
import SwiftData
@testable import Parkio

@MainActor
final class ShowAuditTests: XCTestCase {

    private func master(_ park: Park, _ name: String) -> MasterAttraction? {
        RideMasterData.all.first { $0.park == park && $0.name == name }
    }

    // MARK: - Shows filter

    func testEverySeededShowAndWalkthroughAppearsInItsParksShowsFilter() {
        let allowed = AttractionCategoryFilter.shows.allowedTypes ?? []
        let shows = RideMasterData.seedableAttractions.filter { $0.type == .show || $0.type == .walkthrough }
        XCTAssertFalse(shows.isEmpty)
        for attraction in shows {
            XCTAssertTrue(allowed.contains(attraction.type), "\(attraction.stableID) is not in the Shows filter")
            // The list builds its rows from the seeded Ride rows, so the seed must exist.
            XCTAssertTrue(RideSeeder.canonicalRideIDs.contains(attraction.stableID),
                          "\(attraction.stableID) is not seeded")
        }
        // Disney California Adventure has no seeded shows today, so there is no
        // per-park non-empty requirement beyond the ones the audit names.
        let parksWithShows = Set(shows.map(\.park))
        XCTAssertTrue(parksWithShows.isSuperset(of: [.magicKingdom, .epcot, .hollywoodStudios, .animalKingdom]))
    }

    func testPhilharMagicIsListedUnderMagicKingdomShows() throws {
        let attraction = try XCTUnwrap(master(.magicKingdom, "Mickey's PhilharMagic"))
        XCTAssertTrue(attraction.shouldSeed)
        XCTAssertEqual(attraction.type, .show)
        XCTAssertTrue(AttractionCategoryFilter.shows.allowedTypes?.contains(attraction.type) == true)
        XCTAssertTrue(RideSeeder.canonicalRideIDs.contains(attraction.stableID))
    }

    // MARK: - Live waits

    func testPhilharMagicIsSeededAndLiveWaitEnabled() throws {
        let a = try XCTUnwrap(master(.magicKingdom, "Mickey's PhilharMagic"))
        XCTAssertTrue(a.shouldSeed)
        XCTAssertTrue(a.hasLiveWaitTime)
        XCTAssertEqual(a.themeparksEntityId, "7c5e1e02-3a44-4151-9005-44066d5ba1da")
    }

    func testTikiRoomHallOfPresidentsAndCountBearPostLiveWaits() throws {
        for name in ["Walt Disney's Enchanted Tiki Room", "Hall of Presidents", "Country Bear Jamboree"] {
            let a = try XCTUnwrap(master(.magicKingdom, name), name)
            XCTAssertTrue(a.shouldSeed, name)
            XCTAssertTrue(a.hasLiveWaitTime, name)
            XCTAssertNotNil(a.themeparksEntityId, name)
        }
        let bear = try XCTUnwrap(master(.magicKingdom, "Country Bear Jamboree"))
        XCTAssertTrue(bear.aliases.contains("Country Bear Musical Jamboree"))
        // Renaming would change the stableID that ratings and logs are keyed on.
        XCTAssertEqual(bear.stableID, "Magic Kingdom|Frontierland|Country Bear Jamboree")
    }

    // MARK: - Seed list

    func testRequestedShowsAreSeeded() {
        let expected: [(Park, String)] = [
            (.magicKingdom, "Mickey's PhilharMagic"),
            (.magicKingdom, "Walt Disney's Enchanted Tiki Room"),
            (.magicKingdom, "Hall of Presidents"),
            (.magicKingdom, "Liberty Belle Riverboat"),
            (.epcot, "Turtle Talk with Crush"),
            (.epcot, "Disney and Pixar Short Film Festival"),
            (.hollywoodStudios, "Indiana Jones Epic Stunt Spectacular!"),
            (.animalKingdom, "Gorilla Falls Exploration Trail"),
            (.animalKingdom, "Maharajah Jungle Trek"),
            (.animalKingdom, "Wildlife Express Train"),
        ]
        for (park, name) in expected {
            XCTAssertEqual(master(park, name)?.shouldSeed, true, "\(park.rawValue) \(name)")
        }
    }

    func testNewMagicKingdomEntriesUseTheWebsiteNamesAndLands() throws {
        let expected: [(String, String, AttractionType)] = [
            ("Swiss Family Treehouse", "Adventureland", .walkthrough),
            ("Enchanted Tales with Belle", "Fantasyland", .show),
            ("Festival of Fantasy Parade", "Main Street, U.S.A.", .show),
            ("Happily Ever After", "Main Street, U.S.A.", .show),
            ("Mickey's Magical Friendship Faire", "Main Street, U.S.A.", .show),
        ]
        for (name, land, type) in expected {
            let a = try XCTUnwrap(master(.magicKingdom, name), name)
            XCTAssertEqual(a.land, land, name)
            XCTAssertEqual(a.type, type, name)
            XCTAssertTrue(a.shouldSeed, name)
            XCTAssertTrue(Park.magicKingdom.lands.contains(land), "\(land) is not a Magic Kingdom land")
        }
    }

    func testTheShortFilmFestivalIsAnEpcotShowInTheShowsFilter() throws {
        let a = try XCTUnwrap(master(.epcot, "Disney and Pixar Short Film Festival"))
        XCTAssertTrue(a.shouldSeed)
        XCTAssertEqual(a.type, .show)
        XCTAssertEqual(a.land, "World Celebration")
        XCTAssertTrue(a.hasLiveWaitTime)
        XCTAssertEqual(a.themeparksEntityId, "35ed719b-f7f0-488f-8346-4fbf8055d373")
        XCTAssertTrue(AttractionCategoryFilter.shows.allowedTypes?.contains(a.type) == true)
        XCTAssertTrue(RideSeeder.canonicalRideIDs.contains(a.stableID))
        XCTAssertEqual(a.lightningLane, .multiPass)
    }

    func testCarouselOfProgressBecomesAShowWithoutChangingItsStableID() throws {
        let a = try XCTUnwrap(master(.magicKingdom, "Carousel of Progress"))
        XCTAssertEqual(a.type, .show)
        XCTAssertEqual(a.stableID, "Magic Kingdom|Tomorrowland|Carousel of Progress")
    }

    func testNoTicketedPartyShowsWereAdded() {
        let names = RideMasterData.all.map(\.name).joined(separator: "|").lowercased()
        XCTAssertFalse(names.contains("hallowtime"))
        XCTAssertFalse(names.contains("boo-to-you"))
        XCTAssertFalse(names.contains("mickey's very merry christmas party"))
    }

    func testStableIDsAreUnique() {
        let ids = RideMasterData.all.map(\.stableID)
        XCTAssertEqual(ids.count, Set(ids).count)
    }

    // MARK: - Migration on an existing store

    private func makeContext() throws -> ModelContext {
        let schema = Schema([Ride.self, RideLog.self])
        let container = try ModelContainer(
            for: schema,
            configurations: ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        )
        return ModelContext(container)
    }

    func testNewSeedsReachAnExistingStoreWithoutTouchingLogs() throws {
        let context = try makeContext()
        let newNames: Set<String> = [
            "Mickey's PhilharMagic", "Walt Disney's Enchanted Tiki Room", "Hall of Presidents",
            "Liberty Belle Riverboat", "Turtle Talk with Crush", "Indiana Jones Epic Stunt Spectacular!",
            "Gorilla Falls Exploration Trail", "Maharajah Jungle Trek", "Wildlife Express Train",
            "Swiss Family Treehouse", "Enchanted Tales with Belle", "Festival of Fantasy Parade",
            "Happily Ever After", "Mickey's Magical Friendship Faire",
            "Disney and Pixar Short Film Festival",
        ]

        // An install from before the audit: every other seed is present.
        var carousel: Ride?
        var pirates: Ride?
        for (index, a) in RideMasterData.seedableAttractions.enumerated() where !newNames.contains(a.name) {
            let ride = Ride(id: a.stableID, name: a.name, park: a.park.rawValue, land: a.land, order: index)
            context.insert(ride)
            if a.name == "Carousel of Progress" { carousel = ride }
            if a.name == "Pirates of the Caribbean" && a.park == .magicKingdom { pirates = ride }
        }
        let carouselLog = RideLog(date: Date(timeIntervalSince1970: 1_700_000_000), ride: carousel)
        let pirateLog = RideLog(date: Date(timeIntervalSince1970: 1_700_100_000), ride: pirates)
        context.insert(carouselLog)
        context.insert(pirateLog)
        carousel?.logs.append(carouselLog)
        pirates?.logs.append(pirateLog)
        try context.save()

        RideSeeder.seedIfNeeded(context: context)

        let rides = try context.fetch(FetchDescriptor<Ride>())
        let ids = Set(rides.map(\.id))
        XCTAssertEqual(rides.count, ids.count, "no duplicate rows")
        XCTAssertEqual(ids, RideSeeder.canonicalRideIDs)
        XCTAssertTrue(ids.contains("Magic Kingdom|Fantasyland|Mickey's PhilharMagic"))
        XCTAssertTrue(ids.contains("Magic Kingdom|Main Street, U.S.A.|Happily Ever After"))

        // Existing logs are exactly as they were.
        let logs = try context.fetch(FetchDescriptor<RideLog>())
        XCTAssertEqual(logs.count, 2)
        XCTAssertEqual(carousel?.logs.count, 1)
        XCTAssertEqual(carousel?.logs.first?.date, Date(timeIntervalSince1970: 1_700_000_000))
        XCTAssertEqual(pirates?.logs.first?.date, Date(timeIntervalSince1970: 1_700_100_000))
        // The new rows start empty.
        let philhar = rides.first { $0.id == "Magic Kingdom|Fantasyland|Mickey's PhilharMagic" }
        XCTAssertEqual(philhar?.logs.count, 0)

        // A second launch changes nothing.
        RideSeeder.seedIfNeeded(context: context)
        XCTAssertEqual(try context.fetch(FetchDescriptor<Ride>()).count, rides.count)
        XCTAssertEqual(try context.fetch(FetchDescriptor<RideLog>()).count, 2)
    }
}
