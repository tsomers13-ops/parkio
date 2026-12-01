// HolidayNameAliasTests.swift — ThemeParks.wiki renames some rides for the holidays.
// The exact spellings below are the ones the live feed used on Dec 1 2026.

import XCTest
@testable import Parkio

@MainActor
final class HolidayNameAliasTests: XCTestCase {

    private let cases: [(park: Park, name: String, holiday: String)] = [
        (.magicKingdom, "Jungle Cruise", "Jingle Cruise"),
        (.disneyland, "Haunted Mansion", "Haunted Mansion Holiday"),
        (.disneyland, "It's a Small World", "\"it's a small world\" Holiday"),
        (.californiaAdventure, "Mater's Junkyard Jamboree", "Mater's Jingle Jamboree"),
        (.californiaAdventure, "Luigi's Rollickin' Roadsters", "Luigi's Joy to the Whirl"),
    ]

    private func attraction(_ park: Park, _ name: String) -> MasterAttraction? {
        RideMasterData.all.first { $0.park == park && $0.name == name }
    }

    /// The master entry whose name or aliases match a feed name, within one park.
    private func resolve(_ park: Park, feedName: String) -> MasterAttraction? {
        let key = WaitTimeViewModel.normalizedForMatching(feedName)
        return RideMasterData.all.first { a in
            a.park == park && !a.type.isDining
                && ([a.name] + a.aliases).map(WaitTimeViewModel.normalizedForMatching).contains(key)
        }
    }

    func testEachHolidayNameResolvesToTheRegularEntryAndKeepsItsStableID() throws {
        for c in cases {
            let regular = try XCTUnwrap(attraction(c.park, c.name), c.name)
            let byHoliday = try XCTUnwrap(resolve(c.park, feedName: c.holiday), c.holiday)
            XCTAssertEqual(byHoliday.stableID, regular.stableID, c.holiday)
            XCTAssertTrue(regular.aliases.contains(c.holiday), "\(c.name) lacks the alias \(c.holiday)")
        }
    }

    func testTheLiveLookupSeesTheHolidayAliases() {
        for c in cases {
            XCTAssertTrue(RideMasterData.matchingAliases(forName: c.name).contains(c.holiday), c.holiday)
        }
    }

    func testBothParksKeepTheirAliasesWhenTheyShareAName() {
        // Haunted Mansion and it's a small world exist in two parks.
        XCTAssertTrue(RideMasterData.matchingAliases(forName: "Haunted Mansion").contains("The Haunted Mansion"))
        XCTAssertTrue(RideMasterData.matchingAliases(forName: "Haunted Mansion").contains("Haunted Mansion Holiday"))
    }

    func testTheLightningLaneTierFollowsTheHolidayName() throws {
        for c in cases {
            let regular = try XCTUnwrap(attraction(c.park, c.name))
            let holiday = try XCTUnwrap(resolve(c.park, feedName: c.holiday))
            XCTAssertEqual(LightningLaneTable.tier(for: holiday), regular.lightningLane, c.holiday)
        }
        // The rides with a Lightning Lane tier keep it (Mater's and Luigi's have none).
        XCTAssertEqual(attraction(.magicKingdom, "Jungle Cruise")?.lightningLane, .multiPass)
        XCTAssertEqual(attraction(.disneyland, "Haunted Mansion")?.lightningLane, .multiPass)
        XCTAssertEqual(attraction(.disneyland, "It's a Small World")?.lightningLane, .multiPass)
        // A name that is only the holiday name still matches the table through the alias.
        let renamed = MasterAttraction("Jingle Cruise Placeholder", park: .magicKingdom, land: "Adventureland",
                                       type: .ride, seed: false, aliases: ["Jingle Cruise"])
        XCTAssertEqual(LightningLaneTable.tier(for: renamed), .none, "Jungle Cruise's alias list is not Jingle Cruise's name")
        let viaAlias = MasterAttraction("Something Else", park: .magicKingdom, land: "Adventureland",
                                        type: .ride, seed: false, aliases: ["Jungle Cruise"])
        XCTAssertEqual(LightningLaneTable.tier(for: viaAlias), .multiPass)
    }

    func testTheMatcherDoesNotStripQuotesSoTheAliasKeepsTheFeedSpelling() {
        // Quotes and apostrophes are not removed by normalizedForMatching, so the alias must carry
        // the feed's exact punctuation to match exactly.
        XCTAssertEqual(WaitTimeViewModel.normalizedForMatching("\"it's a small world\" Holiday"),
                       "\"it's a small world\" holiday")
    }
}
