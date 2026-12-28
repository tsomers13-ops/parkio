import XCTest

@testable import Parkio

/// Today's live showtimes: decoding, the "still to come today" rule in both park
/// time zones, name cleanup and the festival name-match table.
final class LiveShowtimesTests: XCTestCase {

    private func date(_ iso: String) -> Date { LiveShowtimes.parse(iso)! }

    private func event(_ name: String, _ times: [String], type: String = "show") -> LiveEvent {
        LiveEvent(id: name, name: name, type: type, showtimes: times)
    }

    // MARK: Decoding

    func testDecodesTheEventsArrayAndIgnoresTheRest() {
        let json = """
        {"parkSlug":"epcot","live":[1,2],"attractions":[{"x":1}],"events":[
          {"id":"a","parkSlug":"epcot","name":"Matsuriza","type":"show",
           "showtimes":["2026-11-30T16:30:00-05:00"],"lastUpdated":"2026-11-30T05:01:58.870Z"}]}
        """.data(using: .utf8)!
        let events = LiveShowtimes.decodeEvents(json)
        XCTAssertEqual(events.map(\.name), ["Matsuriza"])
        XCTAssertEqual(events.first?.showtimes, ["2026-11-30T16:30:00-05:00"])
    }

    func testMissingOrEmptyEventsGivesAnEmptyList() {
        XCTAssertTrue(LiveShowtimes.decodeEvents(Data(#"{"parkSlug":"epcot"}"#.utf8)).isEmpty)
        XCTAssertTrue(LiveShowtimes.decodeEvents(Data(#"{"events":[]}"#.utf8)).isEmpty)
        XCTAssertTrue(LiveShowtimes.decodeEvents(Data(#"{"events":null}"#.utf8)).isEmpty)
        XCTAssertTrue(LiveShowtimes.decodeEvents(Data("not json".utf8)).isEmpty)
    }

    func testOneBadEventDoesNotDropTheOthers() {
        let json = #"{"events":[{"id":1},{"name":"Good","type":"meet","showtimes":["2026-11-30T17:00:00-05:00"]}]}"#
        let events = LiveShowtimes.decodeEvents(Data(json.utf8))
        XCTAssertEqual(events.map(\.name), ["Good"])
        XCTAssertTrue(events[0].isMeet)
    }

    func testBadDatesAreSkipped() {
        let now = date("2026-11-30T12:00:00-05:00")
        let e = event("Show", ["garbage", "2026-11-30T17:00:00-05:00", ""])
        XCTAssertEqual(LiveShowtimes.remainingTimes(of: e, now: now, zone: LiveShowtimes.timeZone(for: .epcot)),
                       [date("2026-11-30T17:00:00-05:00")])
    }

    func testFractionalSecondsParse() {
        XCTAssertNotNil(LiveShowtimes.parse("2026-11-30T17:00:00.000-05:00"))
    }

    // MARK: Still to come today

    func testOnlyTimesStillToComeTodayInOrlando() {
        let zone = LiveShowtimes.timeZone(for: .epcot)
        let now = date("2026-11-30T17:20:00-05:00")
        let e = event("Show", ["2026-11-30T16:45:00-05:00", "2026-11-30T17:20:00-05:00",
                               "2026-11-30T18:30:00-05:00", "2026-11-30T18:30:00-05:00",
                               "2026-12-01T10:00:00-05:00"])
        // Past time dropped, "now" kept, duplicate dropped, tomorrow dropped.
        XCTAssertEqual(LiveShowtimes.remainingTimes(of: e, now: now, zone: zone).map { LiveShowtimes.label($0, in: zone) },
                       ["5:20 PM", "6:30 PM"])
    }

    func testOnlyTimesStillToComeTodayInCalifornia() {
        let zone = LiveShowtimes.timeZone(for: .californiaAdventure)
        XCTAssertEqual(zone.identifier, "America/Los_Angeles")
        XCTAssertEqual(LiveShowtimes.timeZone(for: .disneyland).identifier, "America/Los_Angeles")
        // 5:00 PM Pacific on Nov 30 is 8:00 PM Eastern.
        let now = date("2026-11-30T17:00:00-08:00")
        let e = event("World of Color", ["2026-11-30T16:30:00-08:00", "2026-11-30T20:30:00-08:00", "2026-12-01T09:00:00-08:00"])
        XCTAssertEqual(LiveShowtimes.remainingTimes(of: e, now: now, zone: zone).map { LiveShowtimes.label($0, in: zone) },
                       ["8:30 PM"])
    }

    func testTodayIsTheParksDayNotTheDevicesDay() {
        // 11:30 PM in California on Nov 30 is already Dec 1 in Orlando; a 9 AM Dec 1
        // California show is tomorrow for the park, however the clock reads elsewhere.
        let zone = LiveShowtimes.timeZone(for: .disneyland)
        let now = date("2026-11-30T23:30:00-08:00")
        let e = event("Late", ["2026-11-30T23:45:00-08:00", "2026-12-01T09:00:00-08:00"])
        XCTAssertEqual(LiveShowtimes.remainingTimes(of: e, now: now, zone: zone).count, 1)
    }

    func testEntriesAreOrderedByTheirNextStartAndHideFinishedShows() {
        let now = date("2026-11-30T17:00:00-05:00")
        let events = [
            event("Later", ["2026-11-30T19:00:00-05:00"]),
            event("Done", ["2026-11-30T09:00:00-05:00"]),
            event("Sooner", ["2026-11-30T17:30:00-05:00", "2026-11-30T20:00:00-05:00"], type: "meet"),
        ]
        let entries = LiveShowtimes.entries(from: events, park: .epcot, now: now)
        XCTAssertEqual(entries.map(\.name), ["Sooner", "Later"])
        XCTAssertEqual(entries[0].labels, ["5:30 PM", "8:00 PM"])
        XCTAssertEqual(entries[0].mark, "👑")
        XCTAssertEqual(entries[1].mark, "🎭")
    }

    // MARK: Names

    func testCleanNameStripsTheFestivalSuffix() {
        XCTAssertEqual(LiveShowtimes.cleanName("Candlelight Processional at EPCOT International Festival of the Holidays"),
                       "Candlelight Processional")
        XCTAssertEqual(LiveShowtimes.cleanName("Something at EPCOT International Food & Wine Festival"), "Something")
        XCTAssertEqual(LiveShowtimes.cleanName("JOYFUL! A Celebration of the Season"), "JOYFUL! A Celebration of the Season")
        XCTAssertEqual(LiveShowtimes.cleanName("  Matsuriza "), "Matsuriza")
    }

    // MARK: Festival matching

    func testTheSampleFestivalsShowsCarryTheirLiveNames() {
        func name(_ title: String, _ rowLabel: String?) -> String? {
            guard let section = Festival.sample.entertainment.first(where: { $0.title == title }) else { return nil }
            guard let rowLabel else { return section.liveName }
            return section.rows.first { $0.label == rowLabel }?.liveName
        }
        XCTAssertEqual(name("Candlelight Processional", nil), "Candlelight Processional at EPCOT International Festival of the Holidays")
        XCTAssertEqual(name("JOYFUL!", nil), "JOYFUL! A Celebration of the Season")
        XCTAssertEqual(name("Voices of Liberty as Dickens Carolers", nil), "Voices of Liberty - Voices of the Season")
        XCTAssertEqual(name("Meet Santa", "Santa Claus in CommuniCore Hall"), "See Santa Claus in Communicore Hall")
        XCTAssertNil(name("Meet Santa", "Goofy as Santa in The Odyssey Pavilion"))

        // Every storyteller row except Germany's gets a live name, by its country.
        let rows = Festival.sample.entertainment.first { $0.title == "Holiday storytellers" }!.rows
        let matched: [(String, String)] = rows.compactMap { row in row.liveName.map { (row.label, $0) } }
        XCTAssertEqual(matched.count, rows.count - 1)
        XCTAssertNil(name("Holiday storytellers", rows.first { $0.label.hasPrefix("Germany") }!.label))
        let expected = ["China": "China Pavilion – Chinese Lion Dancer", "France": "France Pavilion – Père Noël",
                        "Italy": "Italy Pavilion – La Befana", "Japan": "Japan Pavilion – Daruma Storyteller",
                        "Mexico": "Mexico Pavilion – Las Posadas Celebration",
                        "Norway": "Norway Pavilion – A Mischievous Magical Barn Santa",
                        "United Kingdom": "United Kingdom Pavilion – Father Christmas",
                        "Canada": "Canada Pavilion – Canadian Holiday Voyageurs",
                        "Between Morocco": "Between Morocco & France Pavilions – Hanukkah Storyteller"]
        for (prefix, live) in expected {
            XCTAssertEqual(matched.first { $0.0.hasPrefix(prefix) }?.1, live, prefix)
        }
        // The narrator rows and the "more to do" rows never match.
        XCTAssertNil(name("Candlelight Processional", "Nov. 27-28"))
        XCTAssertNil(name("More to do at the festival", "Festive Fragrances presented by Scentsy"))
    }

    func testLookupIsCaseInsensitiveAndDistinguishesDoneFromNoMatch() {
        let now = date("2026-11-30T17:00:00-05:00")
        let events = [event("JOYFUL! A CELEBRATION OF THE SEASON", ["2026-11-30T17:10:00-05:00"]),
                      event("France Pavilion – Père Noël", ["2026-11-30T09:00:00-05:00"])]
        let zone = LiveShowtimes.timeZone(for: .epcot)

        let joyful = LiveShowtimes.lookup(liveName: "JOYFUL! A Celebration of the Season", in: events, park: .epcot, now: now)
        XCTAssertEqual(LiveShowtimes.todayLine(joyful, zone: zone), "Today: 5:10 PM")

        let france = LiveShowtimes.lookup(liveName: "France Pavilion – Père Noël", in: events, park: .epcot, now: now)
        XCTAssertEqual(france, .doneForToday)
        XCTAssertEqual(LiveShowtimes.todayLine(france, zone: zone), "Done for today")

        let none = LiveShowtimes.lookup(liveName: "Italy Pavilion – La Befana", in: events, park: .epcot, now: now)
        XCTAssertEqual(none, .noMatch)
        XCTAssertNil(LiveShowtimes.todayLine(none, zone: zone))
        XCTAssertEqual(LiveShowtimes.lookup(liveName: nil, in: events, park: .epcot, now: now), .noMatch)
    }

    func testTodayLineJoinsTimesWithDots() {
        let zone = LiveShowtimes.timeZone(for: .epcot)
        let times = ["2026-11-30T16:45:00-05:00", "2026-11-30T18:30:00-05:00", "2026-11-30T20:00:00-05:00"].map(date)
        XCTAssertEqual(LiveShowtimes.todayLine(.times(times), zone: zone), "Today: 4:45 PM · 6:30 PM · 8:00 PM")
    }

    func testLiveTimesBecomeAddToMyDayTimes() {
        let zone = LiveShowtimes.timeZone(for: .epcot)
        let times = LiveShowtimes.showtimes(from: [date("2026-11-30T16:45:00-05:00")], zone: zone)
        XCTAssertEqual(times.map(\.label), ["4:45 PM"])
        XCTAssertEqual(times.first?.hour, 16)
        XCTAssertEqual(times.first?.minute, 45)
    }

    // MARK: Service

    func testTheServiceReusesAnAnswerForFiveMinutesAndNeverFetchesOffline() async {
        let counter = Counter()
        let body = Data(#"{"events":[{"id":"a","name":"Show","type":"show","showtimes":[]}]}"#.utf8)
        let service = ShowtimesService(baseURL: URL(string: "https://example.test")!, fetch: { url in
            await counter.hit(url)
            return body
        })
        let t0 = Date(timeIntervalSince1970: 1_800_000_000)

        // Offline and nothing cached: no request, empty list.
        let offline = await service.events(for: .epcot, isOnline: false, now: t0)
        XCTAssertTrue(offline.isEmpty)
        let none = await counter.count
        XCTAssertEqual(none, 0)

        let first = await service.events(for: .epcot, isOnline: true, now: t0)
        XCTAssertEqual(first.count, 1)
        _ = await service.events(for: .epcot, isOnline: true, now: t0.addingTimeInterval(299))
        let cached = await counter.count
        XCTAssertEqual(cached, 1, "inside five minutes the cached answer is used")

        _ = await service.events(for: .epcot, isOnline: true, now: t0.addingTimeInterval(301))
        let refreshed = await counter.count
        XCTAssertEqual(refreshed, 2)

        // A different park is a different cache entry, and the path is that park's.
        _ = await service.events(for: .disneyland, isOnline: true, now: t0)
        let urls = await counter.urls.map(\.absoluteString)
        XCTAssertEqual(urls.last, "https://example.test/api/parks/disneyland/live/")
    }

    func testAFailedRequestGivesAnEmptyListAndIsNotRetriedInALoop() async {
        let counter = Counter()
        let service = ShowtimesService(baseURL: URL(string: "https://example.test")!, fetch: { url in
            await counter.hit(url)
            throw URLError(.notConnectedToInternet)
        })
        let events = await service.events(for: .epcot, isOnline: true)
        XCTAssertTrue(events.isEmpty)
        let calls = await counter.count
        XCTAssertEqual(calls, 1)
    }
}

private actor Counter {
    private(set) var urls: [URL] = []
    var count: Int { urls.count }
    func hit(_ url: URL) { urls.append(url) }
}
