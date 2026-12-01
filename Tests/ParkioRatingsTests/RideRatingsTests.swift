import XCTest

@testable import Parkio

/// Shared ride ratings: the key mapping, the wire format, the service, the
/// Community view model's confirmation, and "My ride ratings".
@MainActor
final class RideRatingsTests: XCTestCase {

    private let ride = "mk-space-mountain"

    private func settle() async {
        for _ in 0..<50 {
            await Task.yield()
            try? await Task.sleep(nanoseconds: 2_000_000)
        }
    }

    // MARK: - Key mapping (like VenueKeyMappingTests)

    func testTheGeneratedMappingHasTheExpectedEntries() {
        XCTAssertEqual(RideRatingKeys.expectedCount, 147)
        XCTAssertEqual(RideRatingKeys.byStableID.count, RideRatingKeys.expectedCount)
    }

    func testEverySeededNonDiningAttractionHasARideKey() {
        let missing = RideMasterData.seedableAttractions
            .filter { !$0.type.isDining }
            .filter { RideRatingKeys.rideKey(forStableID: $0.stableID) == nil }
            .map(\.stableID)
        XCTAssertEqual(missing, [], "seeded attractions with no rideKey")
    }

    func testDiningHasNoRideKey() {
        for dining in RideMasterData.seedableAttractions where dining.type.isDining {
            XCTAssertNil(RideRatingKeys.rideKey(forStableID: dining.stableID), dining.stableID)
        }
    }

    func testRideKeysAreUnique() {
        let keys = Array(RideRatingKeys.byStableID.values)
        XCTAssertEqual(Set(keys).count, keys.count, "two attractions map to one rideKey")
    }

    func testEveryRideKeyIsParkPrefixedAndWellFormed() {
        let prefixes: [String: String] = [
            "Magic Kingdom": "mk-", "EPCOT": "ep-", "Hollywood Studios": "hs-",
            "Animal Kingdom": "ak-", "Disneyland": "dl-", "Disney California Adventure": "dca-",
        ]
        let pattern = try! NSRegularExpression(pattern: "^(ep|hs|mk|ak|dl|dca)-[a-z0-9]+(-[a-z0-9]+)*$")
        for (stableID, key) in RideRatingKeys.byStableID {
            let park = stableID.components(separatedBy: "|").first ?? ""
            let prefix = try? XCTUnwrap(prefixes[park], "unexpected park in \(stableID)")
            XCTAssertTrue(key.hasPrefix(prefix ?? "?"), "\(key) is not a \(park) key")
            XCTAssertNotNil(pattern.firstMatch(in: key, range: NSRange(key.startIndex..., in: key)), "malformed \(key)")
        }
    }

    func testEveryKeyIsAParkLandNameStableIDOfARealAttraction() {
        let known = Set(RideMasterData.all.map(\.stableID))
        for stableID in RideRatingKeys.byStableID.keys {
            XCTAssertEqual(stableID.components(separatedBy: "|").count, 3, stableID)
            XCTAssertTrue(known.contains(stableID), "\(stableID) is not in RideMasterData")
        }
    }

    func testTheShortFilmFestivalIsRateable() {
        let id = "EPCOT|World Celebration|Disney and Pixar Short Film Festival"
        XCTAssertEqual(CommunityRatingService.rideKey(forStableID: id), "ep-short-film-festival")
        XCTAssertEqual(RideRatingKeys.stableID(forRideKey: "ep-short-film-festival"), id)
    }

    func testNoFuzzyMatchingAndReverseLookup() {
        XCTAssertEqual(CommunityRatingService.rideKey(forStableID: "Magic Kingdom|Tomorrowland|Space Mountain"), ride)
        XCTAssertEqual(RideRatingKeys.stableID(forRideKey: ride), "Magic Kingdom|Tomorrowland|Space Mountain")
        for near in ["Magic Kingdom|Tomorrowland|space mountain", "Space Mountain", "mk-space-mountain",
                     "Magic Kingdom|Fantasyland|Space Mountain"] {
            XCTAssertNil(CommunityRatingService.rideKey(forStableID: near), near)
        }
        XCTAssertNil(RideRatingKeys.stableID(forRideKey: "nope"))
    }

    func testTheSidecarMatchesTheGeneratedSwiftFile() throws {
        // The sidecar lives beside the tool, not in the app bundle; read it from the source tree.
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let url = root.appendingPathComponent("Tools/RideKeys/RideRatingKeys.json")
        guard let data = try? Data(contentsOf: url) else { throw XCTSkip("sidecar not readable from this runner") }
        let text = String(decoding: data, as: UTF8.self)
        for key in RideRatingKeys.byStableID.values.prefix(20) {
            XCTAssertTrue(text.contains(key), "\(key) missing from the sidecar")
        }
    }

    // MARK: - Paths

    func testRidePathsEndInATrailingSlash() {
        XCTAssertEqual(ParkioAPI.rideRatingsPath, "/api/ride-ratings/")
        XCTAssertEqual(ParkioAPI.myRideRatingsPath, "/api/ride-ratings/me/")
        XCTAssertEqual(ParkioAPI.url(path: ParkioAPI.rideRatingsPath, base: testBaseURL)?.absoluteString,
                       "https://preview.example.parkio.pages.dev/api/ride-ratings/")
    }

    // MARK: - Encode / decode

    private func json(_ value: some Encodable) throws -> [String: Any] {
        let data = try JSONEncoder().encode(value)
        return try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
    }

    func testARatingEncodesAsRideKeyAndHalfStarOverallOnly() throws {
        let body = try json(RideRatingSubmission(rideKey: ride, overall: 4.5))
        XCTAssertEqual(Set(body.keys), ["rideKey", "overall"])
        XCTAssertEqual(body["overall"] as? Double, 4.5)
        XCTAssertEqual(body["rideKey"] as? String, ride)
    }

    func testTakingARatingBackSendsOverallNull() throws {
        let body = try json(RideRatingSubmission.clear(rideKey: ride))
        XCTAssertEqual(Set(body.keys), ["rideKey", "overall"])
        XCTAssertTrue(body["overall"] is NSNull)
    }

    func testSubmissionValidation() {
        XCTAssertTrue(RideRatingSubmission(rideKey: ride, overall: 1).isValid)
        XCTAssertTrue(RideRatingSubmission(rideKey: ride, overall: 5).isValid)
        XCTAssertTrue(RideRatingSubmission(rideKey: ride, overall: nil).isValid)
        XCTAssertFalse(RideRatingSubmission(rideKey: ride, overall: 0.5).isValid)
        XCTAssertFalse(RideRatingSubmission(rideKey: ride, overall: 4.3).isValid)
        XCTAssertFalse(RideRatingSubmission(rideKey: ride, overall: 5.5).isValid)
        XCTAssertFalse(RideRatingSubmission(rideKey: "", overall: 4).isValid)
    }

    func testAggregatesDecodeWithANullAverageForUnratedRides() throws {
        let body = #"{"ratings":{"mk-space-mountain":{"ratingCount":3,"overallAverage":4.333},"mk-buzz":{"ratingCount":0,"overallAverage":null}}}"#
        let decoded = try JSONDecoder().decode(RideRatingAggregatesResponse.self, from: Data(body.utf8))
        XCTAssertEqual(decoded.ratings["mk-space-mountain"]?.ratingCount, 3)
        XCTAssertEqual(decoded.ratings["mk-buzz"]?.ratingCount, 0)
        XCTAssertNil(decoded.ratings["mk-buzz"]?.overallAverage)
        XCTAssertFalse(decoded.ratings["mk-buzz"]!.community(rideKey: "mk-buzz").hasRatings)
    }

    func testMyRatingsDecodeWholeAndHalfStarsWithTheirDate() throws {
        let body = #"{"ratings":{"mk-space-mountain":{"overall":4,"updatedAt":"2026-12-01T18:30:00.123Z"},"mk-buzz":{"overall":3.5,"updatedAt":"2026-12-02T09:00:00Z"}}}"#
        let decoded = try JSONDecoder().decode(MyRideRatingsResponse.self, from: Data(body.utf8))
        XCTAssertEqual(decoded.ratings["mk-space-mountain"]?.overall, 4)
        XCTAssertEqual(decoded.ratings["mk-buzz"]?.overall, 3.5)
        XCTAssertNotNil(decoded.ratings["mk-space-mountain"]?.updatedDate)   // fractional seconds
        XCTAssertNotNil(decoded.ratings["mk-buzz"]?.updatedDate)             // plain
    }

    func testWriteResponseDecodesARatingAndAWithdrawnOne() throws {
        let body = #"{"ratings":{"mk-space-mountain":{"overall":4.5,"updatedAt":"2026-12-01T18:30:00.000Z"},"mk-buzz":null},"aggregates":{"mk-space-mountain":{"ratingCount":2,"overallAverage":4.25},"mk-buzz":{"ratingCount":0,"overallAverage":null}}}"#
        let decoded = try JSONDecoder().decode(RideRatingsWriteResponse.self, from: Data(body.utf8))
        XCTAssertEqual(decoded.ratings["mk-space-mountain"]??.overall, 4.5)
        XCTAssertTrue(decoded.ratings.keys.contains("mk-buzz"))
        XCTAssertNil(decoded.ratings["mk-buzz"] ?? nil)
        XCTAssertEqual(decoded.aggregates?["mk-space-mountain"]?.overallAverage, 4.25)

        let noAggregates = try JSONDecoder().decode(RideRatingsWriteResponse.self, from: Data(#"{"ratings":{"mk-buzz":null},"aggregates":null}"#.utf8))
        XCTAssertNil(noAggregates.aggregates)
    }

    // MARK: - Service

    private let aggregatesBody = #"{"ratings":{"mk-space-mountain":{"ratingCount":2,"overallAverage":4.25},"mk-buzz":{"ratingCount":0,"overallAverage":null}}}"#

    private func writeStubs() -> [FakeTransport.Stub] {
        [.init(201, #"{"credential":"v1.abc.sig"}"#),
         .init(200, #"{"ratings":{"mk-space-mountain":{"overall":4.5,"updatedAt":"2026-12-01T18:30:00.000Z"}},"aggregates":{"mk-space-mountain":{"ratingCount":3,"overallAverage":4.333}}}"#)]
    }

    func testTheRideReadIsOneUnauthenticatedGetAndCreatesNoIdentity() async throws {
        let transport = FakeTransport(status: 200, body: aggregatesBody)
        let store = InMemoryRatingCredentialStore()
        let all = try await makeService(transport, credentials: store).rideAggregates()
        XCTAssertEqual(all["mk-space-mountain"]?.ratingCount, 2)
        XCTAssertEqual(transport.urls, ["https://preview.example.parkio.pages.dev/api/ride-ratings/"])
        XCTAssertEqual(transport.methods, ["GET"])
        XCTAssertNil(transport.requests[0].value(forHTTPHeaderField: "Authorization"))
        XCTAssertNil(try store.load())
    }

    func testRideAggregatesAreCachedAboutAMinute() async throws {
        let transport = FakeTransport([.init(200, aggregatesBody), .init(200, aggregatesBody)])
        let service = makeService(transport)
        let start = Date()
        _ = try await service.rideAggregates(now: start)
        _ = try await service.rideAggregates(now: start.addingTimeInterval(30))
        XCTAssertEqual(transport.requests.count, 1)
        _ = try await service.rideAggregates(now: start.addingTimeInterval(61))
        XCTAssertEqual(transport.requests.count, 2)
    }

    func testAMissingRouteAndAnOutageAreErrorsNeverZeros() async {
        for (status, expected) in [(404, true), (503, false)] {
            let service = makeService(FakeTransport(status: status, body: #"{"error":"x"}"#))
            do {
                _ = try await service.aggregate(for: .ride(ride))
                XCTFail("expected a failure for \(status)")
            } catch let error as CommunityRatingError {
                XCTAssertEqual(error.isUnknownVenue, expected)
            } catch { XCTFail("\(error)") }
        }
    }

    func testARideTheServerOmitsIsAZeroAggregateNotAnError() async throws {
        let service = makeService(FakeTransport(status: 200, body: aggregatesBody))
        let aggregate = try await service.aggregate(for: .ride("mk-pirates"))
        XCTAssertEqual(aggregate.ratingCount, 0)
        XCTAssertNil(aggregate.overallAverage)
        XCTAssertFalse(aggregate.hasRatings)
    }

    func testMyRideRatingsNeverProvisionAnIdentity() async throws {
        let transport = FakeTransport([])
        let none = try await makeService(transport).myRideRatings()
        XCTAssertEqual(none.count, 0)
        XCTAssertTrue(transport.requests.isEmpty)

        let withCredential = FakeTransport(status: 200, body: #"{"ratings":{"mk-space-mountain":{"overall":4,"updatedAt":"2026-12-01T18:30:00.000Z"}}}"#)
        let mine = try await makeService(withCredential, credentials: InMemoryRatingCredentialStore(credential: "v1.abc.sig")).myRideRatings()
        XCTAssertEqual(mine[ride]?.overall, 4)
        XCTAssertEqual(withCredential.urls, ["https://preview.example.parkio.pages.dev/api/ride-ratings/me/"])
        XCTAssertEqual(withCredential.authorization(at: 0), "Bearer v1.abc.sig")
    }

    func testAStaleCredentialOnTheRideReadIsDiscardedAndAnswersEmpty() async throws {
        let store = InMemoryRatingCredentialStore(credential: "v1.old.sig")
        let mine = try await makeService(FakeTransport(status: 401, body: "{}"), credentials: store).myRideRatings()
        XCTAssertTrue(mine.isEmpty)
        XCTAssertNil(try store.load())
    }

    func testRatingARideSendsRideKeyAndHalfStarsThenReturnsTheServersAggregate() async throws {
        let transport = FakeTransport(writeStubs())
        let result = try await makeService(transport).submit(DiningRatingSubmission(overall: 4.5), for: .ride(ride))

        XCTAssertEqual(transport.urls, ["https://preview.example.parkio.pages.dev/api/identity/anonymous/",
                                        "https://preview.example.parkio.pages.dev/api/ride-ratings/"])
        let sent = try XCTUnwrap(JSONSerialization.jsonObject(with: transport.requests[1].httpBody!) as? [String: Any])
        XCTAssertEqual(sent["rideKey"] as? String, ride)
        XCTAssertEqual(sent["overall"] as? Double, 4.5)
        XCTAssertEqual(Set(sent.keys), ["rideKey", "overall"])
        XCTAssertEqual(result.rating.overall, 4.5)
        XCTAssertNil(result.rating.taste)
        XCTAssertEqual(result.aggregate?.ratingCount, 3)
        XCTAssertEqual(result.aggregate?.overallAverage, 4.333)
    }

    func testTakingARideRatingBackSendsNullAndReturnsTheAggregate() async throws {
        let transport = FakeTransport([.init(200, #"{"ratings":{"mk-space-mountain":null},"aggregates":{"mk-space-mountain":{"ratingCount":0,"overallAverage":null}}}"#)])
        let store = InMemoryRatingCredentialStore(credential: "v1.abc.sig")
        let aggregate = try await makeService(transport, credentials: store).withdraw(for: .ride(ride))
        let sent = try XCTUnwrap(JSONSerialization.jsonObject(with: transport.requests[0].httpBody!) as? [String: Any])
        XCTAssertTrue(sent["overall"] is NSNull)
        XCTAssertEqual(aggregate?.ratingCount, 0)
        XCTAssertEqual(aggregate?.hasRatings, false)
    }

    func testARideWriteRetriesOnceAfter401AndNeverOn429() async throws {
        let store = InMemoryRatingCredentialStore(credential: "v1.old.sig")
        let retry = FakeTransport([
            .init(401, #"{"error":"invalid_credential"}"#),
            .init(201, #"{"credential":"v1.new.sig"}"#),
            .init(200, #"{"ratings":{"mk-space-mountain":{"overall":4,"updatedAt":null}},"aggregates":null}"#),
        ])
        _ = try await makeService(retry, credentials: store).submitRides([RideRatingSubmission(rideKey: ride, overall: 4)])
        XCTAssertEqual(retry.requests.count, 3)
        XCTAssertEqual(try store.load(), "v1.new.sig")

        let keep = InMemoryRatingCredentialStore(credential: "v1.good.sig")
        let limited = FakeTransport(status: 429, body: #"{"error":"rate_limited"}"#)
        do {
            _ = try await makeService(limited, credentials: keep).submitRides([RideRatingSubmission(rideKey: ride, overall: 4)])
            XCTFail("expected rateLimited")
        } catch let error as CommunityRatingError {
            XCTAssertEqual(error, .rateLimited)
        }
        XCTAssertEqual(limited.requests.count, 1)
        XCTAssertEqual(try keep.load(), "v1.good.sig")
    }

    func testInvalidRideRatingsNeverReachTheNetwork() async {
        let transport = FakeTransport([])
        let service = makeService(transport)
        await XCTAssertThrowsErrorAsync { _ = try await service.submit(DiningRatingSubmission(overall: 4.3), for: .ride(self.ride)) }
        await XCTAssertThrowsErrorAsync { _ = try await service.submitRides([]) }
        XCTAssertTrue(transport.requests.isEmpty)
    }

    // MARK: - Confirmation message

    private func rideModel(_ transport: FakeTransport, credentials: RatingCredentialStore = InMemoryRatingCredentialStore()) -> CommunityRatingViewModel {
        CommunityRatingViewModel(target: .ride(ride), service: makeService(transport, credentials: credentials))
    }

    func testAFirstRideRatingSaysThanksAndASecondOneSaysUpdated() async {
        let transport = FakeTransport([
            .init(200, aggregatesBody),                                  // load: aggregate
            .init(201, #"{"credential":"v1.abc.sig"}"#),                  // first submit provisions
            .init(200, #"{"ratings":{"mk-space-mountain":{"overall":4.5,"updatedAt":"2026-12-01T18:30:00.000Z"}},"aggregates":{"mk-space-mountain":{"ratingCount":3,"overallAverage":4.333}}}"#),
            .init(200, #"{"ratings":{"mk-space-mountain":{"overall":5,"updatedAt":"2026-12-01T18:31:00.000Z"}},"aggregates":{"mk-space-mountain":{"ratingCount":3,"overallAverage":4.5}}}"#),
        ])
        let vm = rideModel(transport)
        vm.loadIfNeeded()
        await settle()
        XCTAssertNil(vm.confirmation)

        vm.openForm()
        vm.draftOverall = 4.5
        await vm.submit()
        XCTAssertEqual(vm.confirmation, .saved)
        XCTAssertEqual(vm.confirmation?.text, "Thanks, your rating is saved.")

        // The form pops and closes itself; the message must outlive that.
        vm.closeForm()
        XCTAssertEqual(vm.confirmation, .saved)

        vm.openForm()
        XCTAssertNil(vm.confirmation, "opening the form again clears the old note")
        vm.draftOverall = 5
        await vm.submit()
        XCTAssertEqual(vm.confirmation, .updated)
        XCTAssertEqual(vm.confirmation?.text, "Rating updated.")
    }

    func testRestaurantAndFestivalRatingsConfirmThroughTheSameNote() async {
        let created = FakeTransport([
            .init(200, #"{"venueKey":"ep-le-cellier","ratingCount":0,"overallAverage":null,"tasteAverage":null,"tasteCount":0,"valueAverage":null,"valueCount":0,"qualityAverage":null,"qualityCount":0}"#),
            .init(201, #"{"credential":"v1.abc.sig"}"#),
            .init(201, #"{"rating":{"overall":4,"taste":null,"value":null,"quality":null},"aggregate":null}"#),
        ])
        let vm = CommunityRatingViewModel(venueKey: "ep-le-cellier", service: makeService(created, credentials: InMemoryRatingCredentialStore()))
        vm.loadIfNeeded()
        await settle()
        vm.openForm()
        vm.draftOverall = 4
        await vm.submit()
        XCTAssertEqual(vm.confirmation, .saved)

        let updated = FakeTransport([
            .init(200, #"{"rating":{"overall":5,"taste":null,"value":null,"quality":null},"aggregate":null}"#),
        ])
        let again = CommunityRatingViewModel(venueKey: "ep-le-cellier", service: makeService(updated, credentials: InMemoryRatingCredentialStore(credential: "v1.abc.sig")))
        again.openForm()
        again.draftOverall = 5
        await again.submit()
        XCTAssertEqual(again.confirmation, .updated)
    }

    func testAFailedWriteShowsNoConfirmation() async {
        let vm = rideModel(FakeTransport([.init(201, #"{"credential":"v1.abc.sig"}"#), .init(503, #"{"error":"ratings_write_failed"}"#)]))
        vm.openForm()
        vm.draftOverall = 4
        await vm.submit()
        XCTAssertNil(vm.confirmation)
        XCTAssertEqual(vm.form, .failure)
    }

    // MARK: - Unavailable

    func testAnUnavailableRideRouteIsUnavailableNeverZero() async {
        for status in [404, 503] {
            let vm = rideModel(FakeTransport(status: status, body: #"{"error":"x"}"#))
            vm.loadIfNeeded()
            await settle()
            XCTAssertEqual(vm.load, .unavailable, "status \(status)")
            XCTAssertNotEqual(vm.load, .zero)
        }
    }

    func testARideWriteAgainstAMissingRouteSaysRatingsAreUnavailable() async {
        let vm = rideModel(FakeTransport([.init(201, #"{"credential":"v1.abc.sig"}"#), .init(404, #"{"error":"not_found"}"#)]))
        vm.openForm()
        vm.draftOverall = 4
        await vm.submit()
        XCTAssertEqual(vm.form, .failure)
        XCTAssertEqual(vm.formErrorMessage, "Ratings aren't available right now.")
    }

    // MARK: - Withdraw

    func testRemovingARideRatingClearsItAndTheServersAggregateReplacesTheCount() async {
        let transport = FakeTransport([
            .init(200, #"{"ratings":{"mk-space-mountain":{"ratingCount":1,"overallAverage":4.5}}}"#),
            .init(200, #"{"ratings":{"mk-space-mountain":{"overall":4.5,"updatedAt":"2026-12-01T18:30:00.000Z"}}}"#),
            .init(200, #"{"ratings":{"mk-space-mountain":null},"aggregates":{"mk-space-mountain":{"ratingCount":0,"overallAverage":null}}}"#),
        ])
        let vm = rideModel(transport, credentials: InMemoryRatingCredentialStore(credential: "v1.abc.sig"))
        vm.loadIfNeeded()
        await settle()
        XCTAssertTrue(vm.hasPersonalRating)

        await vm.withdraw()

        XCTAssertFalse(vm.hasPersonalRating)
        XCTAssertEqual(vm.load, .zero)
        XCTAssertEqual(vm.confirmation, .removed)
        XCTAssertNil(vm.draftOverall)
    }

    func testOnlyRidesCanBeWithdrawnFromTheCommunityForm() async {
        let transport = FakeTransport([])
        let vm = CommunityRatingViewModel(venueKey: "ep-le-cellier", service: makeService(transport))
        await vm.withdraw()
        XCTAssertTrue(transport.requests.isEmpty)
    }

    // MARK: - My ride ratings

    func testMyRideRatingsAreNewestFirstAndSkipKeysThisBuildDoesNotKnow() {
        let mine: [String: MyRideRating] = [
            "mk-space-mountain": MyRideRating(overall: 4.5, updatedAt: "2026-12-01T10:00:00.000Z"),
            "mk-buzz":           MyRideRating(overall: 3,   updatedAt: "2026-12-03T10:00:00.000Z"),
            "mk-pirates":        MyRideRating(overall: 5,   updatedAt: "2026-12-02T10:00:00.000Z"),
            "zz-not-a-ride":     MyRideRating(overall: 5,   updatedAt: "2026-12-04T10:00:00.000Z"),
        ]
        let entries = MyRideRatings.entries(from: mine)
        XCTAssertEqual(entries.map(\.id), ["mk-buzz", "mk-pirates", "mk-space-mountain"])
        XCTAssertEqual(entries.map(\.overall), [3, 5, 4.5])
        XCTAssertEqual(entries.first?.name, "Buzz Lightyear's Space Ranger Spin")
        XCTAssertEqual(entries.first?.stableID, "Magic Kingdom|Tomorrowland|Buzz Lightyear's Space Ranger Spin")
    }

    func testAnUndatedRatingSortsLast() {
        let mine: [String: MyRideRating] = [
            "mk-space-mountain": MyRideRating(overall: 4, updatedAt: nil),
            "mk-buzz":           MyRideRating(overall: 3, updatedAt: "2026-12-03T10:00:00.000Z"),
        ]
        XCTAssertEqual(MyRideRatings.entries(from: mine).map(\.id), ["mk-buzz", "mk-space-mountain"])
    }

    func testNoRatingsIsAnEmptyList() {
        XCTAssertTrue(MyRideRatings.entries(from: [:]).isEmpty)
    }
}

/// `XCTAssertThrowsError` with an async body.
private func XCTAssertThrowsErrorAsync(_ body: () async throws -> Void, file: StaticString = #filePath, line: UInt = #line) async {
    do {
        try await body()
        XCTFail("expected an error", file: file, line: line)
    } catch {}
}
