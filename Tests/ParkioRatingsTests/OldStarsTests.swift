import XCTest

@testable import Parkio

/// Star ratings that were private in earlier versions: which ones there are, the question
/// asked once about them, and what is sent after a yes. Every server here is a fake.
@MainActor
final class OldStarsTests: XCTestCase {

    private func defaults() -> UserDefaults { UserDefaults(suiteName: "OldStars-\(UUID().uuidString)")! }

    /// Stands in for parkio.info and remembers what it was sent.
    private final class FakeServer: @unchecked Sendable {
        private let lock = NSLock()
        private var _batches: [[FestivalRatingSubmission]] = []
        private var _restaurants: [String] = []
        private var _values: [String: Double] = [:]
        private var _asked: [String] = []
        var publicFestival: Set<String> = []
        var publicRestaurants: Set<String> = []
        var rejected: Set<String> = []
        /// Writes that go through before the connection is lost. nil: it never is.
        var writesLeft: Int?
        var readsFail = false

        var batches: [[FestivalRatingSubmission]] { lock.withLock { _batches } }
        var restaurants: [String] { lock.withLock { _restaurants } }
        var values: [String: Double] { lock.withLock { _values } }
        /// Every request, reads included.
        var requests: [String] { lock.withLock { _asked } }
        var writes: Int { batches.count + restaurants.count }

        private func write() throws {
            guard let left = writesLeft else { return }
            if left == 0 { throw CommunityRatingError.networkUnavailable }
            writesLeft = left - 1
        }
        private let mine = PersonalDiningRating(overall: 3, taste: nil, value: nil, quality: nil)

        var server: LeftoverPrivateRatingsUpload.Server {
            .init(
                myFestivalRatings: { [self] in
                    try lock.withLock {
                        _asked.append("festival/me")
                        if readsFail { throw CommunityRatingError.networkUnavailable }
                        return Dictionary(uniqueKeysWithValues: publicFestival.map { ($0, mine) })
                    }
                },
                submitFestival: { [self] batch in
                    try lock.withLock {
                        _asked.append("festival")
                        try write()
                        _batches.append(batch)
                        if batch.contains(where: { rejected.contains($0.itemID) }) {
                            throw CommunityRatingError.validationFailed(message: "unknown item")
                        }
                    }
                },
                myRestaurantRating: { [self] key in
                    lock.withLock {
                        _asked.append("\(key)/me")
                        return publicRestaurants.contains(key) ? mine : nil
                    }
                },
                submitRestaurant: { [self] key, overall in
                    try lock.withLock {
                        _asked.append(key)
                        try write()
                        if rejected.contains(key) { throw CommunityRatingError.unknownVenue(venueKey: key) }
                        _restaurants.append(key)
                        _values[key] = overall
                    }
                }
            )
        }
    }

    private func sharing(_ fake: FakeServer, _ defaults: UserDefaults) -> OldStarsSharing {
        OldStarsSharing(defaults: defaults, server: fake.server, sleep: { _ in })
    }

    private let stars = OldStars(festival: ["a/1": 4], restaurants: ["r-1": 4.5])

    /// A launch. Returns the sharing model with the question up, if it came.
    private func launch(_ fake: FakeServer, _ defaults: UserDefaults, found: OldStars) async -> OldStarsSharing {
        let model = sharing(fake, defaults)
        await model.start(found: found, canAsk: { true })
        if model.isAsking { model.wasShown() }
        return model
    }

    // MARK: - Which stars

    func testOnlyStarsThatCanBeSharedAreCounted() throws {
        let cafe = try XCTUnwrap(RideMasterData.all.first {
            CommunityRatingService.venueKey(forStableID: $0.stableID) == "ep-le-cellier"
        }).stableID
        let stars = OldStars(
            journal: ["a/1": FestivalItemJournalEntry(wished: true, rating: 3.5, notes: "n", photoFiles: ["p.jpg"]),
                      "a/2": FestivalItemJournalEntry(wished: true, favorite: true, notes: "n"),
                      "festival-2026|Old Booth|Old Item": FestivalItemJournalEntry(rating: 5)],
            dining: [cafe: DiningRating(attractionID: cafe, rating: 4, isFavorite: true, notes: "Window table"),
                     "x": DiningRating(attractionID: "x", rating: nil, isFavorite: true),
                     "not|a|venue": DiningRating(attractionID: "not|a|venue", rating: 4)],
            festivalItemIDs: ["a/1", "a/2"]
        )
        XCTAssertEqual(stars, OldStars(festival: ["a/1": 3.5], restaurants: ["ep-le-cellier": 4]))
        XCTAssertEqual(stars.count, 2)
    }

    // MARK: - The question

    func testAYesSendsTheStarsAndTheQuestionNeverComesBack() async {
        let fake = FakeServer(), defaults = defaults()
        let model = await launch(fake, defaults, found: stars)
        XCTAssertTrue(model.isAsking)
        XCTAssertEqual(model.stars.count, 2)
        XCTAssertEqual(fake.writes, 0, "nothing is sent before the answer")

        await model.share()
        XCTAssertFalse(model.isAsking)
        XCTAssertEqual(fake.batches.flatMap { $0 }.map(\.itemID), ["a/1"])
        XCTAssertEqual(fake.values, ["r-1": 4.5])

        let next = await launch(fake, defaults, found: stars)
        XCTAssertFalse(next.isAsking)
        XCTAssertEqual(fake.writes, 2, "sent once")
    }

    func testANoSendsNothingNowOrLater() async {
        let fake = FakeServer(), defaults = defaults()
        let model = await launch(fake, defaults, found: stars)
        model.keepPrivate()
        XCTAssertFalse(model.isAsking)

        let next = await launch(fake, defaults, found: stars)
        XCTAssertFalse(next.isAsking, "asked twice")
        XCTAssertEqual(fake.writes, 0)
    }

    /// Swiping the sheet away only clears `isAsking`; quitting doesn't even do that.
    func testClosingTheQuestionOrQuittingSendsNothingAndIsNotAskedAgain() async {
        for closes in [true, false] {
            let fake = FakeServer(), defaults = defaults()
            let model = await launch(fake, defaults, found: stars)
            if closes { model.isAsking = false }

            let next = await launch(fake, defaults, found: stars)
            XCTAssertFalse(next.isAsking)
            XCTAssertEqual(fake.writes, 0)
        }
    }

    func testAGuestWithNoOldStarsIsNeverAskedNotEvenAfterRatingSomething() async {
        let fake = FakeServer(), defaults = defaults()
        let first = await launch(fake, defaults, found: OldStars())
        XCTAssertFalse(first.isAsking)
        // A new rating is public, and is also kept on the phone.
        let next = await launch(fake, defaults, found: stars)
        XCTAssertFalse(next.isAsking)
        XCTAssertEqual(fake.requests, [])
    }

    /// The test builds of 1.0.10 before 45 sent the stars without asking.
    func testAPhoneThatAlreadySentItsStarsIsNotAsked() async {
        let fake = FakeServer(), defaults = defaults()
        defaults.set(true, forKey: LeftoverPrivateRatingsUpload.uploadedFlagKey)
        let model = await launch(fake, defaults, found: stars)
        XCTAssertFalse(model.isAsking)
        XCTAssertEqual(fake.requests, [])
    }

    /// 1.0.9 shared festival stars given before it, so those are public already.
    func testFestivalStarsThatArePublicAlreadyAreNotAskedAbout() async {
        let fake = FakeServer()
        fake.publicFestival = ["a/1"]
        let some = await launch(fake, defaults(), found: stars)
        XCTAssertTrue(some.isAsking)
        XCTAssertEqual(some.stars, OldStars(restaurants: ["r-1": 4.5]))

        let none = await launch(fake, defaults(), found: OldStars(festival: ["a/1": 4]))
        XCTAssertFalse(none.isAsking)
        // Asking which restaurants are public would name the private ones.
        XCTAssertEqual(Set(fake.requests), ["festival/me"])
    }

    func testOfflineItWaitsForALaterLaunchAndAsksAboutTheSameStars() async {
        let fake = FakeServer(), defaults = defaults()
        fake.readsFail = true
        let offline = await launch(fake, defaults, found: stars)
        XCTAssertFalse(offline.isAsking)

        fake.readsFail = false
        var later = stars
        later.restaurants["r-2"] = 5            // rated since then, so public already
        let online = await launch(fake, defaults, found: later)
        XCTAssertTrue(online.isAsking)
        XCTAssertEqual(online.stars, stars)
    }

    func testItWaitsUntilNothingElseIsOnScreen() async {
        let model = sharing(FakeServer(), defaults())
        var looks = 0
        await model.start(found: stars, canAsk: {
            looks += 1
            XCTAssertFalse(model.isAsking)
            return looks == 4
        })
        XCTAssertEqual(looks, 4)
        XCTAssertTrue(model.isAsking)
    }

    func testAYesThatIsCutOffFinishesOnALaterLaunchWithoutSendingAnythingTwice() async {
        let fake = FakeServer(), defaults = defaults()
        fake.writesLeft = 1
        let model = await launch(fake, defaults, found: stars)
        await model.share()
        XCTAssertEqual(fake.batches.count, 1)
        XCTAssertEqual(fake.restaurants, [])

        // Taken back in the app meanwhile: it must not be sent again.
        fake.publicFestival = []
        fake.writesLeft = nil
        let next = await launch(fake, defaults, found: stars)
        XCTAssertFalse(next.isAsking)
        XCTAssertEqual(fake.batches.count, 1)
        XCTAssertEqual(fake.values, ["r-1": 4.5])

        _ = await launch(fake, defaults, found: stars)
        XCTAssertEqual(fake.writes, 2)
    }

    // MARK: - Sending

    private func festival(_ count: Int) -> OldStars {
        OldStars(festival: Dictionary(uniqueKeysWithValues: (0..<count).map {
            ("booth/item-\(String(format: "%03d", $0))", 4.5)
        }))
    }

    func testWhatIsAlreadyPublicIsSkippedAndRestaurantsAreSpacedOut() async {
        let fake = FakeServer()
        fake.publicFestival = ["a/1"]
        fake.publicRestaurants = ["r-2"]
        var pauses: [Duration] = []
        let left = await LeftoverPrivateRatingsUpload.send(
            OldStars(festival: ["a/1": 4, "a/2": 3.5], restaurants: ["r-1": 4, "r-2": 5, "r-3": 2]),
            to: fake.server, sleep: { pauses.append($0) }
        )
        XCTAssertTrue(left.isEmpty)
        XCTAssertEqual(fake.batches.flatMap { $0 }.map(\.itemID), ["a/2"], "a/1 is public and isn't overwritten")
        XCTAssertEqual(fake.restaurants, ["r-1", "r-3"], "r-2 is public")
        XCTAssertEqual(pauses, [.seconds(6)], "the server allows 10 writes a minute")
    }

    func testFestivalStarsGoInBatchesOfTwentyWithNothingButTheStars() async {
        let fake = FakeServer()
        var pauses: [Duration] = []
        let left = await LeftoverPrivateRatingsUpload.send(festival(45), to: fake.server, sleep: { pauses.append($0) })
        XCTAssertTrue(left.isEmpty)
        XCTAssertEqual(LeftoverPrivateRatingsUpload.batchSize, 20, "the server's limit")
        XCTAssertEqual(fake.batches.map(\.count), [20, 20, 5])
        XCTAssertEqual(pauses, [.seconds(3), .seconds(3)])
        XCTAssertTrue(fake.batches.joined().allSatisfy {
            $0.overall == 4.5 && $0.taste == nil && $0.value == nil && $0.quality == nil
        })
    }

    func testAFailedBatchStopsAndOnlyTheRestIsStillToSend() async {
        let fake = FakeServer()
        fake.writesLeft = 1
        let left = await LeftoverPrivateRatingsUpload.send(festival(45), to: fake.server, sleep: { _ in })
        XCTAssertEqual(left.festival.count, 25)
        XCTAssertNil(left.festival["booth/item-000"])
    }

    func testWhatTheServerRejectsIsSkippedNotFatal() async {
        let fake = FakeServer()
        fake.rejected = ["booth/item-003", "r-1"]
        var stars = festival(25)
        stars.restaurants = ["r-1": 4, "r-2": 4]
        var pauses: [Duration] = []
        let left = await LeftoverPrivateRatingsUpload.send(stars, to: fake.server, sleep: { pauses.append($0) })
        XCTAssertTrue(left.isEmpty)
        // The rejected batch of 20 goes again one at a time, 6 seconds apart.
        XCTAssertEqual(fake.batches.map(\.count), [20] + Array(repeating: 1, count: 20) + [5])
        XCTAssertEqual(pauses.filter { $0 == .seconds(6) }.count, 19 + 1)
        XCTAssertEqual(fake.restaurants, ["r-2"])
    }

    /// Through the real service: the request holds the star value and nothing of the guest's.
    func testARestaurantRequestHoldsOnlyTheStars() async throws {
        let transport = FakeTransport([.init(201, """
        {"rating":{"overall":4.5,"taste":null,"value":null,"quality":null},
         "aggregate":{"venueKey":"ep-le-cellier","ratingCount":1,"overallAverage":4.5,
          "tasteAverage":null,"tasteCount":0,"valueAverage":null,"valueCount":0,
          "qualityAverage":null,"qualityCount":0}}
        """)])
        let service = makeService(transport, credentials: InMemoryRatingCredentialStore(credential: "v1.abc.sig"))
        _ = try await service.submit(DiningRatingSubmission(overall: 4.5), venueKey: "ep-le-cellier")
        let body = try JSONSerialization.jsonObject(with: XCTUnwrap(transport.requests.first?.httpBody)) as? [String: Any]
        XCTAssertEqual(body?.keys.sorted(), ["overall"])
    }
}
