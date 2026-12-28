import XCTest

@testable import Parkio

/// One public rating per thing, picked from the star menu: what a choice sends,
/// "No Rating", the private dining store kept in step, records with no rating,
/// and the one-time upload of ratings that were still only on the phone.
@MainActor
final class OnePublicRatingTests: XCTestCase {

    private let venue = "ep-le-cellier"
    private let item = "yukon-holiday-kitchen/frozen-joffreys-coffee"
    private let festival = EpcotHolidays2026.festivalID

    private let venueRated = """
    {"venueKey":"ep-le-cellier","ratingCount":3,"overallAverage":4.0,
     "tasteAverage":4,"tasteCount":1,"valueAverage":null,"valueCount":0,
     "qualityAverage":null,"qualityCount":0}
    """
    /// The guest's own restaurant rating, with a Taste answer.
    private let venueMine = #"{"venueKey":"ep-le-cellier","rating":{"overall":4,"taste":4,"value":null,"quality":null}}"#
    private func venueWrite(_ overall: Double) -> String {
        """
        {"rating":{"overall":\(overall),"taste":4,"value":null,"quality":null},
         "aggregate":{"venueKey":"ep-le-cellier","ratingCount":3,"overallAverage":3.8,
          "tasteAverage":4,"tasteCount":1,"valueAverage":null,"valueCount":0,
          "qualityAverage":null,"qualityCount":0}}
        """
    }

    private var festivalAggregates: String {
        """
        {"festivalId":"epcot-festival-of-the-holidays-2026","ratings":{
          "\(item)":{"ratingCount":1,"overallAverage":4,"tasteAverage":null,"tasteCount":0,
             "valueAverage":null,"valueCount":0,"qualityAverage":null,"qualityCount":0}}}
        """
    }
    private var festivalMine: String {
        #"{"festivalId":"epcot-festival-of-the-holidays-2026","ratings":{""# + item
            + #"":{"overall":4,"taste":null,"value":null,"quality":null}}}"#
    }
    private var festivalCleared: String {
        #"{"festivalId":"epcot-festival-of-the-holidays-2026","ratings":{""# + item + #"":null},"aggregates":{""#
            + item + #"":{"ratingCount":0,"overallAverage":null,"tasteAverage":null,"tasteCount":0,"valueAverage":null,"valueCount":0,"qualityAverage":null,"qualityCount":0}}}"#
    }

    private func body(_ request: URLRequest) throws -> [String: Any] {
        try JSONSerialization.jsonObject(with: request.httpBody!) as! [String: Any]
    }

    private func settle() async {
        for _ in 0..<50 {
            await Task.yield()
            try? await Task.sleep(nanoseconds: 2_000_000)
        }
    }

    private func ratedVenueModel(_ extra: [FakeTransport.Stub]) -> (CommunityRatingViewModel, FakeTransport) {
        let transport = FakeTransport([.init(200, venueRated), .init(200, venueMine)] + extra)
        let model = CommunityRatingViewModel(
            venueKey: venue,
            service: makeService(transport, credentials: InMemoryRatingCredentialStore(credential: "v1.abc.sig"))
        )
        return (model, transport)
    }

    // MARK: - Choosing

    func testTheMenuListsZeroToFiveInHalfSteps() {
        XCTAssertEqual(RatingChoiceList.values.first, 0.5)
        XCTAssertEqual(RatingChoiceList.values.last, 5)
        XCTAssertEqual(RatingChoiceList.values.count, 10, "0.5 … 5.0, plus the separate No Rating row")
    }

    func testAChoiceKeepsTasteValueAndQuality() async throws {
        let (model, transport) = ratedVenueModel([.init(200, venueWrite(3.5))])
        model.loadIfNeeded()
        await settle()
        XCTAssertEqual(model.displayedOverall, 4)

        await model.choose(3.5)

        let sent = try body(transport.requests.last!)
        XCTAssertEqual(transport.requests.last?.httpMethod, "POST")
        XCTAssertEqual(sent["overall"] as? Double, 3.5)
        XCTAssertEqual(sent["taste"] as? Double, 4, "the server replaces the whole rating, so Taste is sent again")
        XCTAssertEqual(model.displayedOverall, 3.5)
        XCTAssertEqual(model.confirmation, .updated)
    }

    func testChoosingTheCurrentValueSendsNothing() async {
        let (model, transport) = ratedVenueModel([])
        model.loadIfNeeded()
        await settle()
        let before = transport.requests.count

        await model.choose(4)

        XCTAssertEqual(transport.requests.count, before)
    }

    func testARatedRestaurantCannotChooseNoRating() async {
        let (model, transport) = ratedVenueModel([])
        model.loadIfNeeded()
        await settle()
        let before = transport.requests.count

        XCTAssertFalse(model.canChooseNoRating)
        await model.choose(nil)

        XCTAssertEqual(transport.requests.count, before, "restaurant ratings can't be removed")
        XCTAssertEqual(model.displayedOverall, 4)
    }

    func testAFailedChoicePutsTheSavedRatingBack() async {
        let (model, _) = ratedVenueModel([.init(500, "{}")])
        model.loadIfNeeded()
        await settle()

        await model.choose(2)

        XCTAssertEqual(model.form, .failure)
        XCTAssertEqual(model.displayedOverall, 4)
        XCTAssertNotNil(model.formErrorMessage)
    }

    func testNoRatingTakesAFestivalRatingBack() async throws {
        let transport = FakeTransport([
            .init(200, festivalAggregates),
            .init(200, festivalMine),
            .init(200, festivalCleared),
        ])
        let model = CommunityRatingViewModel(
            target: .festivalItem(item, festivalID: festival),
            service: makeService(transport, credentials: InMemoryRatingCredentialStore(credential: "v1.abc.sig"))
        )
        model.loadIfNeeded()
        await settle()
        XCTAssertEqual(model.displayedOverall, 4)
        XCTAssertTrue(model.canChooseNoRating)

        await model.choose(nil)

        let sent = try body(transport.requests.last!)
        XCTAssertTrue(sent["overall"] is NSNull, "a withdraw sends overall: null")
        XCTAssertNil(model.displayedOverall)
        XCTAssertEqual(model.load, .zero)
        XCTAssertEqual(model.confirmation, .removed)
    }

    // MARK: - The private dining store follows the public rating

    func testMyRatingChangesAreReportedAfterLoadAndSave() async {
        let (model, _) = ratedVenueModel([.init(200, venueWrite(5))])
        var reported: [Double?] = []
        model.onMyRatingChanged = { reported.append($0) }
        model.loadIfNeeded()
        await settle()

        await model.choose(5)

        XCTAssertEqual(reported, [4, 5])
    }

    func testRecordingTheSharedRatingKeepsFavouriteAndNotes() {
        let store = DiningRatingStore()
        let id = "test|one-public-rating|\(UUID().uuidString)"
        defer { store.delete(attractionID: id) }
        store.save(DiningRating(attractionID: id, rating: nil, isFavorite: true, notes: "Window table"))

        store.recordSharedRating(4.5, for: id, lastVisited: nil)

        let saved = store.rating(for: id)
        XCTAssertEqual(saved?.rating, 4.5)
        XCTAssertEqual(saved?.isFavorite, true)
        XCTAssertEqual(saved?.notes, "Window table")
    }

    // MARK: - Records with no rating

    func testAFavouriteOnlyRecordAndOldWholeNumberRatingsDecode() throws {
        let favouriteOnly = try JSONDecoder().decode(
            DiningRating.self,
            from: Data(#"{"attractionID":"x","isFavorite":true,"notes":"","dateRated":0}"#.utf8)
        )
        XCTAssertNil(favouriteOnly.rating)
        XCTAssertTrue(favouriteOnly.isFavorite)

        let old = try JSONDecoder().decode(
            DiningRating.self,
            from: Data(#"{"attractionID":"x","rating":4,"isFavorite":false,"notes":"","dateRated":0}"#.utf8)
        )
        XCTAssertEqual(old.rating, 4)

        let roundTrip = try JSONDecoder().decode(
            DiningRating.self,
            from: try JSONEncoder().encode(DiningRating(attractionID: "x", rating: nil, notes: "Note"))
        )
        XCTAssertNil(roundTrip.rating)
        XCTAssertEqual(roundTrip.notes, "Note")
    }

    func testOnlyRatedRecordsWithAVenueKeyAreSentAsLeftovers() {
        // No venueKey: can't take a public rating.
        XCTAssertNil(CommunityRatingService.venueKey(forStableID: "not|a|venue"))
        XCTAssertTrue(LeftoverPrivateRatingsUpload.restaurantRatings(
            from: ["not|a|venue": DiningRating(attractionID: "not|a|venue", rating: 4)]
        ).isEmpty)
        // A favourite with no rating has nothing to send.
        XCTAssertTrue(LeftoverPrivateRatingsUpload.restaurantRatings(
            from: ["x": DiningRating(attractionID: "x", rating: nil, isFavorite: true)]
        ).isEmpty)
    }

    // MARK: - Leftover upload

    private func defaults() -> UserDefaults { UserDefaults(suiteName: UUID().uuidString)! }

    private actor Log {
        var festival: [[FestivalRatingSubmission]] = []
        var restaurants: [(String, Double)] = []
        var sleeps: [Duration] = []
        func addFestival(_ batch: [FestivalRatingSubmission]) { festival.append(batch) }
        func addRestaurant(_ key: String, _ value: Double) { restaurants.append((key, value)) }
        func addSleep(_ d: Duration) { sleeps.append(d) }
    }

    private func emptyWrite() -> FestivalRatingWriteResult {
        FestivalRatingWriteResult(outcome: .created, ratings: [:], aggregates: [:])
    }

    func testLeftoversSkipWhatIsAlreadyPublicAndSpaceRestaurantWrites() async {
        let log = Log()
        let defaults = defaults()
        let write = emptyWrite()
        let done = await LeftoverPrivateRatingsUpload.runIfNeeded(
            festivalRatings: ["a/1": 4, "a/2": 3.5],
            restaurantRatings: ["r-1": 4, "r-2": 5, "r-3": 2],
            knownItemIDs: ["a/1", "a/2"],
            defaults: defaults,
            sleep: { await log.addSleep($0) },
            myFestivalRatings: { ["a/1": PersonalDiningRating(overall: 5, taste: nil, value: nil, quality: nil)] },
            submitFestival: { batch in await log.addFestival(batch); return write },
            myRestaurantRating: { key in
                key == "r-2" ? PersonalDiningRating(overall: 3, taste: nil, value: nil, quality: nil) : nil
            },
            submitRestaurant: { key, value in await log.addRestaurant(key, value) }
        )

        XCTAssertTrue(done)
        XCTAssertTrue(defaults.bool(forKey: LeftoverPrivateRatingsUpload.uploadedFlagKey))
        let festival = await log.festival
        XCTAssertEqual(festival.flatMap { $0 }.map(\.itemID), ["a/2"], "a/1 is already public and isn't overwritten")
        let restaurants = await log.restaurants
        XCTAssertEqual(restaurants.map { $0.0 }, ["r-1", "r-3"], "r-2 is already public")
        let sleeps = await log.sleeps
        XCTAssertEqual(sleeps, [LeftoverPrivateRatingsUpload.pauseBetweenRestaurantWrites])
    }

    func testLeftoversStopAndKeepTheFlagUnsetWhenOffline() async {
        let defaults = defaults()
        let write = emptyWrite()
        let done = await LeftoverPrivateRatingsUpload.runIfNeeded(
            festivalRatings: [:],
            restaurantRatings: ["r-1": 4],
            knownItemIDs: [],
            defaults: defaults,
            sleep: { _ in },
            myFestivalRatings: { [:] },
            submitFestival: { _ in write },
            myRestaurantRating: { _ in nil },
            submitRestaurant: { _, _ in throw CommunityRatingError.networkUnavailable }
        )
        XCTAssertFalse(done)
        XCTAssertFalse(defaults.bool(forKey: LeftoverPrivateRatingsUpload.uploadedFlagKey))
    }
}
