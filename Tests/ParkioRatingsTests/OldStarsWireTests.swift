import XCTest
@testable import Parkio

/// Temporary: every request the real service makes around the question.
@MainActor
final class OldStarsWireTests: XCTestCase {
    private let agg = #"{"ratingCount":1,"overallAverage":4,"tasteAverage":null,"tasteCount":0,"valueAverage":null,"valueCount":0,"qualityAverage":null,"qualityCount":0}"#
    private func run(_ answer: (OldStarsSharing) async -> Void) async throws -> FakeTransport {
        let t = FakeTransport([
            .init(200, #"{"festivalId":"f","ratings":{}}"#),
            .init(200, #"{"festivalId":"f","ratings":{}}"#),
            .init(201, #"{"festivalId":"f","ratings":{"a/1":{"overall":4,"taste":null,"value":null,"quality":null}},"aggregates":{"a/1":"# + agg + "}}"),
            .init(200, #"{"venueKey":"ep-akershus","rating":null}"#),
            .init(201, #"{"rating":{"overall":4.5,"taste":null,"value":null,"quality":null},"aggregate":{"venueKey":"ep-akershus","ratingCount":1,"overallAverage":4.5,"tasteAverage":null,"tasteCount":0,"valueAverage":null,"valueCount":0,"qualityAverage":null,"qualityCount":0}}"#),
        ])
        let service = makeService(t, credentials: InMemoryRatingCredentialStore(credential: "v1.abc.sig"))
        let server = LeftoverPrivateRatingsUpload.Server(
            myFestivalRatings: { try await service.myFestivalRatings(festivalID: "f") },
            submitFestival: { _ = try await service.submitFestival($0, festivalID: "f") },
            myRestaurantRating: { try await service.myRating(venueKey: $0) },
            submitRestaurant: { k, v in _ = try await service.submit(DiningRatingSubmission(overall: v), venueKey: k) })
        let model = OldStarsSharing(defaults: UserDefaults(suiteName: "wire-\(UUID().uuidString)")!, server: server, sleep: { _ in })
        await model.start(found: OldStars(festival: ["a/1": 4], restaurants: ["ep-akershus": 4.5]), canAsk: { true })
        XCTAssertTrue(model.isAsking)
        model.wasShown()
        XCTAssertEqual(t.methods, ["GET"])
        XCTAssertNil(t.requests[0].httpBody)
        await answer(model)
        for r in t.requests { print("AUDIT \(r.httpMethod!) \(r.url!.path) \(String(data: r.httpBody ?? Data(), encoding: .utf8)!)") }
        return t
    }
    func testYes() async throws {
        let t = try await run { await $0.share() }
        XCTAssertEqual(t.methods, ["GET", "GET", "POST", "GET", "POST"])
        let bodies = try t.requests.compactMap(\.httpBody).map { try JSONSerialization.jsonObject(with: $0) as! [String: Any] }
        XCTAssertEqual(bodies.count, 2)
        XCTAssertEqual(bodies[0].keys.sorted(), ["itemId", "overall"])
        XCTAssertEqual(bodies[0]["overall"] as? Double, 4)
        XCTAssertEqual(bodies[1].keys.sorted(), ["overall"])
        XCTAssertEqual(bodies[1]["overall"] as? Double, 4.5)
    }
    func testNo() async throws {
        let t = try await run { $0.keepPrivate() }
        XCTAssertEqual(t.methods, ["GET"])
    }
}
