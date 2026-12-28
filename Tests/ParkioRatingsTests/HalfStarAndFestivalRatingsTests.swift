import XCTest

@testable import Parkio

/// Half-step ratings for restaurants, and shared ratings for Festival of the
/// Holidays items: validation, encoding, saved-data compatibility, endpoints,
/// response decoding, and the one-time upload of existing private ratings.
final class HalfStarAndFestivalRatingsTests: XCTestCase {

    private let festival = "epcot-festival-of-the-holidays-2026"
    private let item = "yukon-holiday-kitchen/frozen-joffreys-coffee"
    private let latteItem = "joffreys-coffee-and-tea-company/frozen-joffreys-coffee@epcot-test"

    private func json(_ encodable: some Encodable) throws -> [String: Any] {
        try JSONSerialization.jsonObject(with: try JSONEncoder().encode(encodable)) as! [String: Any]
    }

    private func body(_ request: URLRequest) throws -> [String: Any] {
        try JSONSerialization.jsonObject(with: request.httpBody!) as! [String: Any]
    }

    // MARK: - Half-step validation

    func testHalfStepsAreValidForEveryDimension() {
        for value in stride(from: 1.0, through: 5.0, by: 0.5) {
            XCTAssertTrue(DiningRatingSubmission(overall: value).isValid, "overall \(value)")
            XCTAssertTrue(DiningRatingSubmission(overall: 3, taste: value, value: value, quality: value).isValid, "dimension \(value)")
        }
    }

    func testNonHalfStepsAndOutOfRangeValuesAreInvalid() {
        for bad in [0.5, 0.0, 4.25, 1.1, 5.5, 6.0, -1.0] {
            XCTAssertFalse(DiningRatingSubmission(overall: bad).isValid, "overall \(bad)")
            XCTAssertFalse(DiningRatingSubmission(overall: 3, taste: bad).isValid, "taste \(bad)")
            XCTAssertFalse(DiningRatingSubmission(overall: 3, quality: bad).isValid, "quality \(bad)")
        }
    }

    func testClampedHalfStepKeepsRatingsInRange() {
        XCTAssertEqual(RatingText.clampedHalfStep(4.2), 4)
        XCTAssertEqual(RatingText.clampedHalfStep(4.3), 4.5)
        XCTAssertEqual(RatingText.clampedHalfStep(0), 1)
        XCTAssertEqual(RatingText.clampedHalfStep(9), 5)
        XCTAssertEqual(RatingText.stars(4), "4")
        XCTAssertEqual(RatingText.stars(4.5), "4.5")
    }

    // MARK: - Restaurant submission encoding

    func testRestaurantSubmissionEncodesHalfStepsAndOmitsUnansweredDimensions() throws {
        let submission = DiningRatingSubmission(overall: 4.5, taste: 3.5)
        let text = String(decoding: try JSONEncoder().encode(submission), as: UTF8.self)
        let decoded = try json(submission)

        XCTAssertEqual(decoded["overall"] as? Double, 4.5)
        XCTAssertEqual(decoded["taste"] as? Double, 3.5)
        XCTAssertFalse(decoded.keys.contains("value"), "an unanswered dimension is absent, never null")
        XCTAssertFalse(decoded.keys.contains("quality"))
        XCTAssertTrue(text.contains("4.5"))
    }

    func testAWholeRatingStillGoesOutAsANumberLikeFour() throws {
        let text = String(decoding: try JSONEncoder().encode(DiningRatingSubmission(overall: 4)), as: UTF8.self)
        XCTAssertTrue(text.contains("\"overall\":4"), text)
        XCTAssertFalse(text.contains("4.0"), text)
    }

    func testRestaurantSubmitSendsAHalfStar() async throws {
        let transport = FakeTransport([
            .init(201, #"{"credential":"v1.abc.sig"}"#),
            .init(201, #"{"rating":{"overall":4.5,"taste":null,"value":null,"quality":null},"aggregate":null}"#),
        ])
        let result = try await makeService(transport).submit(DiningRatingSubmission(overall: 4.5), venueKey: "ep-le-cellier")
        XCTAssertEqual(result.rating.overall, 4.5)
        XCTAssertEqual(try body(transport.requests[1])["overall"] as? Double, 4.5)
    }

    func testPersonalRatingDecodesWholeAndHalfNumbers() throws {
        let decoder = JSONDecoder()
        let whole = try decoder.decode(PersonalDiningRating.self, from: Data(#"{"overall":4,"taste":5,"value":null,"quality":null}"#.utf8))
        XCTAssertEqual(whole.overall, 4)
        XCTAssertEqual(whole.taste, 5)
        let half = try decoder.decode(PersonalDiningRating.self, from: Data(#"{"overall":3.5,"taste":null,"value":2.5,"quality":null}"#.utf8))
        XCTAssertEqual(half.overall, 3.5)
        XCTAssertEqual(half.value, 2.5)
    }

    // MARK: - Saved private ratings from earlier versions

    func testAnOldSavedDiningRatingWithAnIntRatingStillDecodes() throws {
        let old = #"{"attractionID":"EPCOT|World Showcase|Le Cellier","rating":4,"isFavorite":true,"notes":"yum","dateRated":700000000}"#
        let rating = try JSONDecoder().decode(DiningRating.self, from: Data(old.utf8))
        XCTAssertEqual(rating.rating, 4)
        XCTAssertTrue(rating.isFavorite)
        XCTAssertEqual(rating.notes, "yum")
    }

    func testADiningRatingKeepsAHalfStarAndClampsToHalfSteps() throws {
        XCTAssertEqual(DiningRating(attractionID: "x", rating: 4.5).rating, 4.5)
        XCTAssertEqual(DiningRating(attractionID: "x", rating: 7).rating, 5)
        XCTAssertEqual(DiningRating(attractionID: "x", rating: 0.2).rating, 1)
        XCTAssertEqual(DiningRating(attractionID: "x", rating: 3.8).rating, 4)

        let roundTrip = try JSONDecoder().decode(DiningRating.self, from: try JSONEncoder().encode(DiningRating(attractionID: "x", rating: 4.5)))
        XCTAssertEqual(roundTrip.rating, 4.5)
    }

    func testAnOldSavedFestivalEntryWithAnIntRatingStillDecodes() throws {
        let old = #"{"wished":true,"tasted":true,"favorite":false,"rating":4,"notes":"warm","photoFiles":["a.jpg"]}"#
        let entry = try JSONDecoder().decode(FestivalItemJournalEntry.self, from: Data(old.utf8))
        XCTAssertEqual(entry.rating, 4)
        XCTAssertEqual(entry.notes, "warm")
        XCTAssertEqual(entry.photoFiles, ["a.jpg"])
        XCTAssertTrue(entry.wished)

        // An entry with no rating, and one written before any optional key existed.
        XCTAssertNil(try JSONDecoder().decode(FestivalItemJournalEntry.self, from: Data(#"{"wished":true}"#.utf8)).rating)
        let half = try JSONDecoder().decode(FestivalItemJournalEntry.self, from: Data(#"{"rating":4.5}"#.utf8))
        XCTAssertEqual(half.rating, 4.5)
    }

    @MainActor
    func testTheJournalRatesInHalfStepsAndTheSameValueClears() {
        let base = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString, directoryHint: .isDirectory)
        try? FileManager.default.createDirectory(at: base, withIntermediateDirectories: true)
        let store = FestivalItemJournalStore(saveURL: base.appending(path: "j.json"),
                                             photosDirectory: base.appending(path: "p", directoryHint: .isDirectory),
                                             defaults: UserDefaults(suiteName: UUID().uuidString)!)
        store.setRating(4.5, for: item)
        XCTAssertEqual(store.entry(for: item).rating, 4.5)
        store.setRating(4.5, for: item)
        XCTAssertNil(store.entry(for: item).rating, "the same value clears")
        store.setRating(3, for: item)
        store.setRating(4.25, for: item)
        XCTAssertNil(store.entry(for: item).rating, "a non-half step is not a rating")
    }

    // MARK: - Endpoint paths

    func testFestivalPathsEndInATrailingSlash() {
        XCTAssertEqual(ParkioAPI.festivalRatingsPath(festivalID: festival), "/api/festival-ratings/\(festival)/")
        XCTAssertEqual(ParkioAPI.myFestivalRatingsPath(festivalID: festival), "/api/festival-ratings/\(festival)/me/")
        XCTAssertEqual(EpcotHolidays2026.festivalID, festival)
        XCTAssertEqual(
            ParkioAPI.url(path: ParkioAPI.myFestivalRatingsPath(festivalID: festival), base: testBaseURL)?.absoluteString,
            "https://preview.example.parkio.pages.dev/api/festival-ratings/\(festival)/me/"
        )
    }

    // MARK: - Response decoding

    private let aggregatesBody = """
    {"festivalId":"epcot-festival-of-the-holidays-2026","ratings":{
      "yukon-holiday-kitchen/frozen-joffreys-coffee":{"ratingCount":3,"overallAverage":4.5,"tasteAverage":4,"tasteCount":2,
         "valueAverage":null,"valueCount":0,"qualityAverage":5,"qualityCount":1},
      "yukon-holiday-kitchen/seared-salmon":{"ratingCount":0,"overallAverage":null,"tasteAverage":null,"tasteCount":0,
         "valueAverage":null,"valueCount":0,"qualityAverage":null,"qualityCount":0}}}
    """

    func testFestivalAggregatesDecodeWithNullAveragesForUnratedItems() async throws {
        let transport = FakeTransport(status: 200, body: aggregatesBody)
        let all = try await makeService(transport).festivalAggregates(festivalID: festival)

        let rated = try XCTUnwrap(all["yukon-holiday-kitchen/frozen-joffreys-coffee"])
        XCTAssertEqual(rated.ratingCount, 3)
        XCTAssertEqual(rated.overallAverage, 4.5)
        XCTAssertNil(rated.valueAverage)
        XCTAssertEqual(rated.valueCount, 0)
        let unrated = try XCTUnwrap(all["yukon-holiday-kitchen/seared-salmon"])
        XCTAssertEqual(unrated.ratingCount, 0)
        XCTAssertNil(unrated.overallAverage, "unrated is nil, never 0.0")
        XCTAssertEqual(transport.methods, ["GET"])
        XCTAssertEqual(transport.urls, ["https://preview.example.parkio.pages.dev/api/festival-ratings/\(festival)/"])
        XCTAssertNil(transport.authorization(at: 0), "the public read sends no credential")
    }

    func testFestivalAggregatesAreCachedAboutAMinute() async throws {
        let transport = FakeTransport([.init(200, aggregatesBody), .init(200, aggregatesBody)])
        let service = makeService(transport)
        let t0 = Date(timeIntervalSince1970: 1_800_000_000)
        _ = try await service.festivalAggregates(festivalID: festival, now: t0)
        _ = try await service.festivalAggregates(festivalID: festival, now: t0.addingTimeInterval(59))
        XCTAssertEqual(transport.requests.count, 1)
        _ = try await service.festivalAggregates(festivalID: festival, now: t0.addingTimeInterval(61))
        XCTAssertEqual(transport.requests.count, 2)
    }

    func testAnItemTheServerListsAsUnratedIsAZeroAggregateInTheSharedViews() async throws {
        let service = makeService(FakeTransport(status: 200, body: aggregatesBody))
        let zero = try await service.aggregate(for: .festivalItem("yukon-holiday-kitchen/seared-salmon", festivalID: festival))
        XCTAssertFalse(zero.hasRatings)
        let missing = try await service.aggregate(for: .festivalItem("not-an-item", festivalID: festival))
        XCTAssertEqual(missing.ratingCount, 0)
        XCTAssertNil(missing.overallAverage)
        let rated = try await service.aggregate(for: .festivalItem("yukon-holiday-kitchen/frozen-joffreys-coffee", festivalID: festival))
        XCTAssertEqual(rated.overallAverage, 4.5)
        XCTAssertEqual(rated.tasteCount, 2)
    }

    func testMyFestivalRatingsDecodeWithNullDimensionsAndNeverProvision() async throws {
        let mine = #"{"festivalId":"x","ratings":{"a/b":{"overall":4.5,"taste":null,"value":3,"quality":null}}}"#

        // No credential: an empty answer and no request at all.
        let none = FakeTransport(status: 200, body: mine)
        let empty = try await makeService(none).myFestivalRatings(festivalID: festival)
        XCTAssertTrue(empty.isEmpty)
        XCTAssertTrue(none.requests.isEmpty)

        let transport = FakeTransport(status: 200, body: mine)
        let ratings = try await makeService(transport, credentials: InMemoryRatingCredentialStore(credential: "v1.abc.sig")).myFestivalRatings(festivalID: festival)
        XCTAssertEqual(ratings["a/b"]?.overall, 4.5)
        XCTAssertNil(ratings["a/b"]?.taste)
        XCTAssertEqual(ratings["a/b"]?.value, 3)
        XCTAssertEqual(transport.authorization(at: 0), "Bearer v1.abc.sig")
        XCTAssertTrue(transport.urls[0].hasSuffix("/api/festival-ratings/\(festival)/me/"))
    }

    func testAStaleCredentialOnTheFestivalReadIsDiscardedAndAnswersEmpty() async throws {
        let store = InMemoryRatingCredentialStore(credential: "v1.stale.sig")
        let ratings = try await makeService(FakeTransport(status: 401, body: "{}"), credentials: store).myFestivalRatings(festivalID: festival)
        XCTAssertTrue(ratings.isEmpty)
        XCTAssertNil(try store.load())
    }

    func testWriteResponseDecodesRatingsAggregatesAndAClearedRating() throws {
        let created = #"""
        {"festivalId":"x","ratings":{"a/b":{"overall":4.5,"taste":4,"value":null,"quality":5},"c/d":null},
         "aggregates":{"a/b":{"ratingCount":1,"overallAverage":4.5,"tasteAverage":4,"tasteCount":1,
                              "valueAverage":null,"valueCount":0,"qualityAverage":5,"qualityCount":1},
                       "c/d":{"ratingCount":0,"overallAverage":null,"tasteAverage":null,"tasteCount":0,
                              "valueAverage":null,"valueCount":0,"qualityAverage":null,"qualityCount":0}}}
        """#
        let response = try JSONDecoder().decode(FestivalRatingsWriteResponse.self, from: Data(created.utf8))
        XCTAssertEqual(response.ratings["a/b"]??.overall, 4.5)
        XCTAssertNil(response.ratings["a/b"]??.value)
        // A withdrawn rating comes back as null: the key is there, the value is nil.
        XCTAssertTrue(response.ratings.keys.contains("c/d"))
        XCTAssertNil(response.ratings["c/d"] ?? nil)
        XCTAssertEqual(response.aggregates?["c/d"]?.ratingCount, 0)
        XCTAssertNil(response.aggregates?["c/d"]?.overallAverage)

        let noAggregates = try JSONDecoder().decode(FestivalRatingsWriteResponse.self, from: Data(#"{"festivalId":"x","ratings":{"a/b":null},"aggregates":null}"#.utf8))
        XCTAssertNil(noAggregates.aggregates)
    }

    // MARK: - POST bodies

    private func writeStubs(_ status: Int = 201) -> [FakeTransport.Stub] {
        [.init(201, #"{"credential":"v1.abc.sig"}"#),
         .init(status, #"{"festivalId":"x","ratings":{"yukon-holiday-kitchen/frozen-joffreys-coffee":{"overall":4.5,"taste":4,"value":null,"quality":null}},"aggregates":{"yukon-holiday-kitchen/frozen-joffreys-coffee":{"ratingCount":2,"overallAverage":4.25,"tasteAverage":4,"tasteCount":1,"valueAverage":null,"valueCount":0,"qualityAverage":null,"qualityCount":0}}}"#)]
    }

    func testOneFestivalRatingIsSentAsItselfWithHalfStarsAndNoNulls() async throws {
        let transport = FakeTransport(writeStubs())
        let result = try await makeService(transport).submitFestival([
            FestivalRatingSubmission(itemID: item, overall: 4.5, taste: 4)
        ], festivalID: festival)

        let sent = transport.requests[1]
        XCTAssertEqual(sent.httpMethod, "POST")
        XCTAssertTrue(sent.url!.absoluteString.hasSuffix("/api/festival-ratings/\(festival)/"))
        XCTAssertEqual(sent.value(forHTTPHeaderField: "Content-Type"), "application/json")
        XCTAssertEqual(sent.value(forHTTPHeaderField: "Authorization"), "Bearer v1.abc.sig")
        let object = try body(sent)
        XCTAssertEqual(object["itemId"] as? String, item)
        XCTAssertEqual(object["overall"] as? Double, 4.5)
        XCTAssertEqual(object["taste"] as? Double, 4)
        XCTAssertFalse(object.keys.contains("value"), "unanswered dimensions are left out")
        XCTAssertFalse(object.keys.contains("quality"))
        XCTAssertFalse(object.keys.contains("ratings"), "a single rating is not wrapped in a batch")

        XCTAssertEqual(result.outcome, .created)
        // The returned aggregate is what the screen shows; nothing is added locally.
        XCTAssertEqual(result.aggregates[item]?.ratingCount, 2)
        XCTAssertEqual(result.aggregates[item]?.overallAverage, 4.25)
    }

    func testSeveralFestivalRatingsGoAsABatchAndAItemIdNeverEntersThePath() async throws {
        let transport = FakeTransport(writeStubs(200))
        _ = try await makeService(transport).submitFestival([
            FestivalRatingSubmission(itemID: item, overall: 4),
            FestivalRatingSubmission(itemID: latteItem, overall: 3.5),
        ], festivalID: festival)
        let object = try body(transport.requests[1])
        let batch = try XCTUnwrap(object["ratings"] as? [[String: Any]])
        XCTAssertEqual(batch.count, 2)
        XCTAssertEqual(batch[1]["itemId"] as? String, latteItem)
        XCTAssertEqual(batch[1]["overall"] as? Double, 3.5)
        XCTAssertFalse(transport.urls.contains { $0.contains("@") }, "item ids only ever travel in JSON bodies")
    }

    func testTakingARatingBackSendsOverallNullAndNothingElse() async throws {
        let transport = FakeTransport(writeStubs(200))
        _ = try await makeService(transport).submitFestival([.clear(itemID: item)], festivalID: festival)
        let object = try body(transport.requests[1])
        XCTAssertEqual(object.keys.sorted(), ["itemId", "overall"])
        XCTAssertTrue(object["overall"] is NSNull)
    }

    func testInvalidFestivalSubmissionsNeverReachTheNetwork() async throws {
        let transport = FakeTransport(writeStubs())
        let service = makeService(transport)
        for bad in [
            [FestivalRatingSubmission(itemID: item, overall: 4.25)],
            [FestivalRatingSubmission(itemID: item, overall: 0.5)],
            [FestivalRatingSubmission(itemID: item, overall: nil, taste: 3)],   // a clear carries no dimensions
            [FestivalRatingSubmission(itemID: "", overall: 4)],
            [],
            (0..<21).map { FestivalRatingSubmission(itemID: "a/\($0)", overall: 4) },   // over the batch limit
        ] {
            do {
                _ = try await service.submitFestival(bad, festivalID: festival)
                XCTFail("expected notRateable")
            } catch let error as CommunityRatingError {
                XCTAssertEqual(error, .notRateable)
            }
        }
        XCTAssertTrue(transport.requests.isEmpty)
    }

    func testFestivalWriteRetriesOnceAfter401AndNeverOn429() async throws {
        // 401: replace the identity and try once more.
        let store = InMemoryRatingCredentialStore(credential: "v1.stale.sig")
        let retry = FakeTransport([
            .init(401, "{}"),
            .init(201, #"{"credential":"v1.fresh.sig"}"#),
            .init(200, #"{"festivalId":"x","ratings":{},"aggregates":null}"#),
        ])
        _ = try await makeService(retry, credentials: store).submitFestival([FestivalRatingSubmission(itemID: item, overall: 4)], festivalID: festival)
        XCTAssertEqual(retry.requests.count, 3)
        XCTAssertEqual(retry.authorization(at: 2), "Bearer v1.fresh.sig")

        // 429: surfaced as itself, no retry, credential kept.
        let keep = InMemoryRatingCredentialStore(credential: "v1.good.sig")
        let limited = FakeTransport(status: 429, body: "{}")
        do {
            _ = try await makeService(limited, credentials: keep).submitFestival([FestivalRatingSubmission(itemID: item, overall: 4)], festivalID: festival)
            XCTFail("expected rateLimited")
        } catch let error as CommunityRatingError {
            XCTAssertEqual(error, .rateLimited)
        }
        XCTAssertEqual(limited.requests.count, 1)
        XCTAssertEqual(try keep.load(), "v1.good.sig")
    }

    /// Two festivals keep separate averages, and each request names its own festival.
    func testEachFestivalHasItsOwnAveragesAndRoute() async throws {
        let transport = FakeTransport([
            .init(200, aggregatesBody),
            .init(200, #"{"festivalId":"epcot-festival-of-the-arts-2027","ratings":{}}"#),
        ])
        let service = makeService(transport)
        let holidays = try await service.festivalAggregates(festivalID: festival)
        let arts = try await service.festivalAggregates(festivalID: "epcot-festival-of-the-arts-2027")
        XCTAssertFalse(holidays.isEmpty)
        XCTAssertTrue(arts.isEmpty)
        XCTAssertTrue(transport.urls[0].hasSuffix("/api/festival-ratings/\(festival)/"))
        XCTAssertTrue(transport.urls[1].hasSuffix("/api/festival-ratings/epcot-festival-of-the-arts-2027/"))
        // Both answers are cached, each under its own festival.
        let again = try await service.festivalAggregates(festivalID: festival)
        XCTAssertEqual(again.count, holidays.count)
        XCTAssertEqual(transport.urls.count, 2)
    }

    func testFestivalServiceUnavailableIsNotZeros() async {
        let service = makeService(FakeTransport(status: 503, body: #"{"error":"ratings_unavailable"}"#))
        do {
            _ = try await service.aggregate(for: .festivalItem(item, festivalID: festival))
            XCTFail("expected serviceUnavailable")
        } catch let error as CommunityRatingError {
            XCTAssertEqual(error, .serviceUnavailable)
        } catch { XCTFail("\(error)") }
    }

    func testSubmittingThroughTheSharedTargetReturnsTheServersAggregateForTheItem() async throws {
        let transport = FakeTransport(writeStubs())
        let result = try await makeService(transport).submit(DiningRatingSubmission(overall: 4.5, taste: 4), for: .festivalItem(item, festivalID: festival))
        XCTAssertEqual(result.outcome, .created)
        XCTAssertEqual(result.rating.overall, 4.5)
        XCTAssertEqual(result.aggregate?.ratingCount, 2)
        XCTAssertEqual(result.aggregate?.overallAverage, 4.25)
    }

    // MARK: - One-time upload of private ratings

    private func entries(_ count: Int, rated: Bool = true) -> ([String: FestivalItemJournalEntry], Set<String>) {
        var map: [String: FestivalItemJournalEntry] = [:]
        for i in 0..<count {
            map["booth/item-\(String(format: "%03d", i))"] = FestivalItemJournalEntry(
                wished: true, tasted: true, favorite: true, rating: rated ? 4.5 : nil, notes: "private", photoFiles: ["p.jpg"])
        }
        return (map, Set(map.keys))
    }

    private func defaults() -> UserDefaults { UserDefaults(suiteName: UUID().uuidString)! }

    private final class Recorder: @unchecked Sendable {
        private let lock = NSLock()
        private(set) var batches: [[FestivalRatingSubmission]] = []
        private(set) var sleeps = 0
        private(set) var pauses: [Duration] = []
        var failOnBatch: Int?            // zero-based
        var rejectIDs: Set<String> = []
        func record(_ batch: [FestivalRatingSubmission]) throws {
            lock.lock(); defer { lock.unlock() }
            batches.append(batch)
            if let failOnBatch, batches.count - 1 == failOnBatch { throw CommunityRatingError.networkUnavailable }
            if batch.contains(where: { rejectIDs.contains($0.itemID) }) { throw CommunityRatingError.validationFailed(message: "unknown item") }
        }
        func sleep(_ pause: Duration = .zero) { lock.lock(); sleeps += 1; pauses.append(pause); lock.unlock() }
    }

    private func result() -> FestivalRatingWriteResult {
        FestivalRatingWriteResult(outcome: .created, ratings: [:], aggregates: [:])
    }

    func testTheUploadBatchesAtTwentyAndSetsTheFlagOnlyOnSuccess() async {
        let (map, ids) = entries(45)
        let recorder = Recorder()
        let d = defaults()

        let done = await FestivalSharedRatingsUpload.runIfNeeded(
            entries: map, knownItemIDs: ids, defaults: d, pause: .seconds(3),
            sleep: { _ in recorder.sleep() },
            submit: { batch in try recorder.record(batch); return self.result() }
        )

        XCTAssertTrue(done)
        XCTAssertEqual(recorder.batches.map(\.count), [20, 20, 5])
        XCTAssertEqual(recorder.sleeps, 2, "a pause between batches, none before the first")
        XCTAssertTrue(d.bool(forKey: FestivalSharedRatingsUpload.uploadedFlagKey))
        // Overall only: no dimensions, nothing but the rating.
        XCTAssertTrue(recorder.batches.joined().allSatisfy { $0.overall == 4.5 && $0.taste == nil && $0.value == nil && $0.quality == nil })

        // Once done it never sends again.
        let again = Recorder()
        _ = await FestivalSharedRatingsUpload.runIfNeeded(entries: map, knownItemIDs: ids, defaults: d, sleep: { _ in }, submit: { b in try again.record(b); return self.result() })
        XCTAssertTrue(again.batches.isEmpty)
    }

    func testAFailedBatchLeavesTheFlagUnsetSoTheNextLaunchTriesAgain() async {
        let (map, ids) = entries(45)
        let recorder = Recorder()
        recorder.failOnBatch = 1
        let d = defaults()

        let done = await FestivalSharedRatingsUpload.runIfNeeded(
            entries: map, knownItemIDs: ids, defaults: d, sleep: { _ in },
            submit: { batch in try recorder.record(batch); return self.result() }
        )

        XCTAssertFalse(done)
        XCTAssertEqual(recorder.batches.count, 2, "it stops at the failure")
        XCTAssertFalse(d.bool(forKey: FestivalSharedRatingsUpload.uploadedFlagKey))

        // Next launch, the network is back.
        let retry = Recorder()
        let finished = await FestivalSharedRatingsUpload.runIfNeeded(
            entries: map, knownItemIDs: ids, defaults: d, sleep: { _ in },
            submit: { batch in try retry.record(batch); return self.result() }
        )
        XCTAssertTrue(finished)
        XCTAssertTrue(d.bool(forKey: FestivalSharedRatingsUpload.uploadedFlagKey))
    }

    func testItemsTheServerRejectsAreSkippedNotFatal() async {
        let (map, ids) = entries(25)
        let recorder = Recorder()
        recorder.rejectIDs = ["booth/item-003"]
        let d = defaults()

        let done = await FestivalSharedRatingsUpload.runIfNeeded(
            entries: map, knownItemIDs: ids, defaults: d, sleep: { recorder.sleep($0) },
            submit: { batch in try recorder.record(batch); return self.result() }
        )

        XCTAssertTrue(done, "one rejected item must not fail the run")
        // Singles are spaced at least 6 s apart (the server allows 10 writes a minute):
        // the first rejected batch holds 20 items, so 19 gaps of 6 s, plus the 3 s
        // pause before the second batch.
        XCTAssertEqual(recorder.pauses.filter { $0 >= .seconds(6) }.count, 19)
        XCTAssertEqual(recorder.pauses.filter { $0 == .seconds(3) }.count, 1)
        XCTAssertTrue(recorder.pauses.allSatisfy { $0 == .seconds(6) || $0 == .seconds(3) })
        XCTAssertEqual(FestivalSharedRatingsUpload.pauseBetweenSingles, .seconds(6))
        XCTAssertTrue(d.bool(forKey: FestivalSharedRatingsUpload.uploadedFlagKey))
        // The rejected batch was resent one item at a time; every other item went through.
        let accepted = Set(recorder.batches.filter { !$0.contains { recorder.rejectIDs.contains($0.itemID) } }.flatMap { $0.map(\.itemID) })
        XCTAssertEqual(accepted.count, 24)
        XCTAssertFalse(accepted.contains("booth/item-003"))
    }

    func testNothingIsSentForUnratedItemsOrKeysThatAreNotFestivalItems() async {
        var (map, ids) = entries(3)
        map["festival-2026|Old Booth|Old Item"] = FestivalItemJournalEntry(rating: 5)     // a pre-migration key
        map["booth/unrated"] = FestivalItemJournalEntry(wished: true, favorite: true, notes: "n")
        ids.insert("booth/unrated")
        let recorder = Recorder()
        let d = defaults()

        _ = await FestivalSharedRatingsUpload.runIfNeeded(
            entries: map, knownItemIDs: ids, defaults: d, sleep: { _ in },
            submit: { batch in try recorder.record(batch); return self.result() }
        )
        XCTAssertEqual(Set(recorder.batches.joined().map(\.itemID)), Set(ids).subtracting(["booth/unrated"]))
    }

    func testNoPrivateRatingsMeansNoRequestsAndTheFlagIsStillSet() async {
        let recorder = Recorder()
        let d = defaults()
        let (map, ids) = entries(5, rated: false)
        let done = await FestivalSharedRatingsUpload.runIfNeeded(
            entries: map, knownItemIDs: ids, defaults: d, sleep: { _ in },
            submit: { batch in try recorder.record(batch); return self.result() }
        )
        XCTAssertTrue(done)
        XCTAssertTrue(recorder.batches.isEmpty)
        XCTAssertTrue(d.bool(forKey: FestivalSharedRatingsUpload.uploadedFlagKey))
    }

    func testTheBatchSizeIsTheServersLimit() {
        XCTAssertEqual(FestivalSharedRatingsUpload.batchSize, 20)
    }

    // MARK: - The shared form

    @MainActor
    func testTheFestivalFormOpensWithThePrivateRatingWhenThereIsNoSharedOne() {
        let model = CommunityRatingViewModel(target: .festivalItem(item, festivalID: festival), service: makeService(FakeTransport([])))
        model.prefillOverall = { 3.5 }
        model.openForm()
        XCTAssertEqual(model.draftOverall, 3.5)
        XCTAssertNil(model.draftTaste, "only Overall is prefilled")
        XCTAssertTrue(model.canSubmit)

        // Half steps are submittable; anything else is not.
        model.draftOverall = 4.25
        XCTAssertFalse(model.canSubmit)
        model.draftOverall = 4.5
        XCTAssertTrue(model.canSubmit)
    }
}
