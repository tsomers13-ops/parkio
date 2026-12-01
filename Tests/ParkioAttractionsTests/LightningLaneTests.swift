// LightningLaneTests.swift — static Lightning Lane tiers and the RETURN_TIME decode.

import XCTest
@testable import Parkio

final class LightningLaneTests: XCTestCase {

    private func tier(_ park: Park, _ name: String, file: StaticString = #filePath, line: UInt = #line) -> LightningLaneTier? {
        let a = RideMasterData.all.first { $0.park == park && $0.name == name }
        XCTAssertNotNil(a, "\(park.rawValue) has no attraction named \(name)", file: file, line: line)
        return a?.lightningLane
    }

    // MARK: - Table coverage

    func testEveryListedNameMatchesAnAttractionInItsPark() {
        XCTAssertEqual(LightningLaneTable.unmatchedNames(in: RideMasterData.all), [])
    }

    func testListedCountsPerParkAndTier() {
        func count(_ park: Park, _ tier: LightningLaneTier) -> Int {
            RideMasterData.all.filter { $0.park == park && $0.lightningLane == tier }.count
        }
        XCTAssertEqual(count(.magicKingdom, .singlePass), 2)
        XCTAssertEqual(count(.magicKingdom, .multiPass), 18)
        XCTAssertEqual(count(.epcot, .singlePass), 1)
        XCTAssertEqual(count(.epcot, .multiPass), 11)
        XCTAssertEqual(count(.hollywoodStudios, .singlePass), 1)
        XCTAssertEqual(count(.hollywoodStudios, .multiPass), 8)
        XCTAssertEqual(count(.animalKingdom, .singlePass), 1)
        XCTAssertEqual(count(.animalKingdom, .multiPass), 5)
        XCTAssertEqual(count(.disneyland, .singlePass), 1)
        XCTAssertEqual(count(.disneyland, .multiPass), 13)
        XCTAssertEqual(count(.californiaAdventure, .singlePass), 1)
        XCTAssertEqual(count(.californiaAdventure, .multiPass), 8)
    }

    func testEveryTableNameResolvesToItsListedTier() {
        for entry in LightningLaneTable.entries {
            for name in entry.names {
                let key = LightningLaneTable.normalize(name)
                let matches = RideMasterData.all.filter {
                    $0.park == entry.park && !$0.type.isDining
                        && ([$0.name] + $0.aliases).map(LightningLaneTable.normalize).contains(key)
                }
                XCTAssertFalse(matches.isEmpty, "\(entry.park.rawValue): \(name)")
                for m in matches {
                    XCTAssertEqual(m.lightningLane, entry.tier, "\(entry.park.rawValue): \(m.name)")
                }
            }
        }
    }

    // MARK: - Name variants

    func testFeedNamesThatDifferFromOursStillMatch() {
        XCTAssertEqual(tier(.magicKingdom, "Magic Carpets of Aladdin"), .multiPass)      // "The" prefix, via alias
        XCTAssertEqual(tier(.magicKingdom, "Barnstormer"), .multiPass)                   // "The Barnstormer"
        XCTAssertEqual(tier(.magicKingdom, "It's a Small World"), .multiPass)            // case
        XCTAssertEqual(tier(.magicKingdom, "Tron Lightcycle / Run"), .singlePass)        // case
        XCTAssertEqual(tier(.magicKingdom, "Under the Sea \u{2013} Journey of The Little Mermaid"), .multiPass) // en dash
        XCTAssertEqual(tier(.epcot, "Soarin' Around the World"), .multiPass)             // "Soarin' Across America"
        XCTAssertEqual(tier(.epcot, "Turtle Talk with Crush"), .multiPass)               // "With"
        XCTAssertEqual(tier(.hollywoodStudios, "Star Tours \u{2013} The Adventures Continue"), .multiPass)
        XCTAssertEqual(tier(.californiaAdventure, "Guardians of the Galaxy \u{2013} Mission: BREAKOUT!"), .multiPass)
        XCTAssertEqual(tier(.californiaAdventure, "The Little Mermaid \u{2013} Ariel's Undersea Adventure"), .multiPass)
    }

    func testSinglePassRides() {
        XCTAssertEqual(tier(.magicKingdom, "Seven Dwarfs Mine Train"), .singlePass)
        XCTAssertEqual(tier(.epcot, "Guardians of the Galaxy: Cosmic Rewind"), .singlePass)
        XCTAssertEqual(tier(.hollywoodStudios, "Star Wars: Rise of the Resistance"), .singlePass)
        XCTAssertEqual(tier(.animalKingdom, "Avatar Flight of Passage"), .singlePass)
        XCTAssertEqual(tier(.disneyland, "Star Wars: Rise of the Resistance"), .singlePass)
        XCTAssertEqual(tier(.californiaAdventure, "Radiator Springs Racers"), .singlePass)
    }

    func testSameRideCanDifferByPark() {
        // Rise of the Resistance is Single Pass in both parks; Big Thunder is Multi Pass in both.
        XCTAssertEqual(tier(.magicKingdom, "Big Thunder Mountain Railroad"), .multiPass)
        XCTAssertEqual(tier(.disneyland, "Big Thunder Mountain Railroad"), .multiPass)
        // Disneyland's Fantasyland rides that are not listed stay unlabelled.
        XCTAssertEqual(tier(.disneyland, "Peter Pan's Flight"), LightningLaneTier.none)
    }

    func testUnlistedAttractionsAndDiningHaveNoTier() {
        XCTAssertEqual(tier(.magicKingdom, "Astro Orbiter"), LightningLaneTier.none)
        XCTAssertEqual(tier(.magicKingdom, "PeopleMover"), LightningLaneTier.none)
        XCTAssertEqual(tier(.magicKingdom, "Prince Charming Regal Carrousel"), LightningLaneTier.none)
        XCTAssertEqual(tier(.magicKingdom, "Carousel of Progress"), LightningLaneTier.none)
        for dining in RideMasterData.all where dining.type.isDining {
            XCTAssertEqual(dining.lightningLane, LightningLaneTier.none, dining.name)
        }
    }

    func testStableIDsAreUnchangedByTheTierField() {
        XCTAssertEqual(
            RideMasterData.all.first { $0.park == .magicKingdom && $0.name == "Space Mountain" }?.stableID,
            "Magic Kingdom|Tomorrowland|Space Mountain"
        )
        XCTAssertEqual(RideMasterData.lightningLaneByStableID["Magic Kingdom|Tomorrowland|Space Mountain"], .multiPass)
    }

    // MARK: - Copy

    func testLabelsAndDetailLine() {
        XCTAssertEqual(LightningLaneTier.multiPass.rowLabel, "Multi Pass")
        XCTAssertEqual(LightningLaneTier.singlePass.rowLabel, "Single Pass")
        XCTAssertNil(LightningLaneTier.none.rowLabel)
        XCTAssertEqual(LightningLaneTier.multiPass.detailLine,
                       "Lightning Lane Multi Pass offered. It may be sold out or unavailable today.")
        XCTAssertEqual(LightningLaneTier.singlePass.detailLine,
                       "Lightning Lane Single Pass offered. It may be sold out or unavailable today.")
        XCTAssertNil(LightningLaneTier.none.detailLine)
    }

    // MARK: - RETURN_TIME decode

    private func decode(_ queue: String) throws -> LiveRideDTO {
        let json = """
        {"liveData":[{"id":"r1","name":"Ride","entityType":"ATTRACTION","status":"OPERATING",
          "queue":\(queue)}]}
        """
        let dto = try WaitTimeService.parkLive(parkId: "magic-kingdom", themeParksJSON: Data(json.utf8))
        return try XCTUnwrap(dto.rides.first)
    }

    func testMultiPassReturnTimeIsDecoded() throws {
        let ride = try decode("""
        {"STANDBY":{"waitTime":25},
         "RETURN_TIME":{"state":"AVAILABLE","returnStart":"2026-12-01T14:45:00-05:00","returnEnd":"2026-12-01T15:45:00-05:00"}}
        """)
        XCTAssertTrue(ride.lightningLaneAvailable)
        XCTAssertEqual(ride.waitMinutes, 25)
    }

    func testSinglePassPaidReturnTimeStillDecodes() throws {
        let ride = try decode("""
        {"STANDBY":{"waitTime":40},
         "PAID_RETURN_TIME":{"state":"AVAILABLE","price":{"amount":1800,"currency":"USD","formatted":"$18.00"}}}
        """)
        XCTAssertTrue(ride.lightningLaneAvailable)
    }

    func testSoldOutReturnTimeIsNotAvailable() throws {
        let ride = try decode("""
        {"STANDBY":{"waitTime":40},"RETURN_TIME":{"state":"FINISHED","returnStart":null,"returnEnd":null}}
        """)
        XCTAssertFalse(ride.lightningLaneAvailable)
    }

    func testNoReturnSlotMeansNotAvailable() throws {
        XCTAssertFalse(try decode(#"{"STANDBY":{"waitTime":5}}"#).lightningLaneAvailable)
    }
}
