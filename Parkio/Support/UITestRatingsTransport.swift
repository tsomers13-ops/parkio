// UITestRatingsTransport.swift — an in-memory stand-in for the ratings API, so UI
// tests can rate things deterministically without touching parkio.info.
//
// DEBUG only, and only when launched with `-parkio-uitests -parkio-stub-ratings`.
// A shipping build contains none of this. State lives for one launch; the
// credential is held in memory, never the Keychain, so a test run cannot leave a
// fake identity on a simulator that is also used against the real server.
//
// It speaks just enough of the real contract for the screens under test:
//   restaurants  GET /api/dining/ratings/?venueKeys=  ·  GET|POST /api/dining/{key}/ratings/[me/]
//   festival     GET|POST /api/festival-ratings/{id}/[me/]
//   rides        GET|POST /api/ride-ratings/[me/]      (always 200, like the real route)
// `-parkio-stub-ratings-down` makes the ride routes answer 404, as an undeployed route would.

#if DEBUG
import Foundation

final class UITestRatingsTransport: RatingHTTPTransport, @unchecked Sendable {

    static let shared = UITestRatingsTransport()
    static let credentials = InMemoryRatingCredentialStore()

    private struct Stored {
        var overall: Double
        var taste: Double?
        var value: Double?
        var quality: Double?
        var updatedAt: String
    }

    private let lock = NSLock()
    /// "<scope>|<key>" → this guest's rating.
    private var store: [String: Stored] = [:]

    private var ridesDown: Bool {
        ProcessInfo.processInfo.arguments.contains("-parkio-stub-ratings-down")
    }

    func send(_ request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        lock.lock(); defer { lock.unlock() }
        let url = request.url!
        let path = url.path.hasSuffix("/") ? url.path : url.path + "/"
        let method = request.httpMethod ?? "GET"
        let body = request.httpBody.flatMap { try? JSONSerialization.jsonObject(with: $0) } as? [String: Any]

        let (status, object) = route(method: method, path: path, query: url.query, body: body)
        let data = (try? JSONSerialization.data(withJSONObject: object)) ?? Data("{}".utf8)
        let response = HTTPURLResponse(url: url, statusCode: status, httpVersion: "HTTP/1.1",
                                       headerFields: ["Content-Type": "application/json"])!
        return (data, response)
    }

    // MARK: - Routing

    private func route(method: String, path: String, query: String?, body: [String: Any]?) -> (Int, Any) {
        let parts = path.split(separator: "/").map(String.init)

        if path == "/api/identity/anonymous/" {
            return (201, ["credential": "uitest-credential"])
        }

        // Rides.
        if path == "/api/ride-ratings/" || path == "/api/ride-ratings/me/" {
            if ridesDown { return (404, ["error": "not_found"]) }
            if path.hasSuffix("/me/") { return (200, ["ratings": mine(scope: "ride")]) }
            if method == "POST" {
                let changes: [[String: Any]] = (body?["ratings"] as? [[String: Any]]) ?? (body.map { [$0] } ?? [])
                var touched: [String] = []
                for change in changes {
                    guard let key = change["rideKey"] as? String else { return (400, ["error": "bad_request"]) }
                    touched.append(key)
                    if let overall = change["overall"] as? Double {
                        store["ride|\(key)"] = Stored(overall: overall, updatedAt: Self.now())
                    } else {
                        store["ride|\(key)"] = nil
                    }
                }
                var ratings: [String: Any] = [:]
                var aggregates: [String: Any] = [:]
                for key in touched {
                    ratings[key] = store["ride|\(key)"].map { ["overall": $0.overall, "updatedAt": $0.updatedAt] } ?? NSNull()
                    aggregates[key] = rideAggregate(key)
                }
                return (200, ["ratings": ratings, "aggregates": aggregates])
            }
            var all: [String: Any] = [:]
            for (k, _) in store where k.hasPrefix("ride|") { all[String(k.dropFirst(5))] = rideAggregate(String(k.dropFirst(5))) }
            return (200, ["ratings": all])
        }

        // Festival items.
        if parts.count >= 3, parts[0] == "api", parts[1] == "festival-ratings" {
            let me = parts.last == "me"
            if me { return (200, ["ratings": mine(scope: "festival")]) }
            if method == "POST" {
                guard let item = body?["itemId"] as? String else { return (400, ["error": "bad_request"]) }
                let existed = store["festival|\(item)"] != nil
                if let overall = body?["overall"] as? Double {
                    store["festival|\(item)"] = Stored(
                        overall: overall, taste: body?["taste"] as? Double,
                        value: body?["value"] as? Double, quality: body?["quality"] as? Double,
                        updatedAt: Self.now())
                } else {
                    store["festival|\(item)"] = nil
                }
                let rating: Any = store["festival|\(item)"].map(Self.personal) ?? NSNull()
                return (existed ? 200 : 201, ["ratings": [item: rating], "aggregates": [item: foodAggregate("festival|\(item)")]])
            }
            var all: [String: Any] = [:]
            for (k, _) in store where k.hasPrefix("festival|") {
                all[String(k.dropFirst(9))] = foodAggregate(k)
            }
            return (200, ["ratings": all])
        }

        // Restaurants.
        if parts.count >= 3, parts[0] == "api", parts[1] == "dining" {
            if parts[2] == "ratings" { return (200, ["ratings": [String: Any]()]) }   // bulk discovery
            let key = parts[2]
            if parts.last == "me" {
                return (200, ["venueKey": key, "rating": store["dining|\(key)"].map(Self.personal) ?? NSNull()])
            }
            if method == "POST" {
                let existed = store["dining|\(key)"] != nil
                guard let overall = body?["overall"] as? Double else { return (400, ["error": "bad_request"]) }
                store["dining|\(key)"] = Stored(
                    overall: overall, taste: body?["taste"] as? Double,
                    value: body?["value"] as? Double, quality: body?["quality"] as? Double,
                    updatedAt: Self.now())
                return (existed ? 200 : 201, ["rating": Self.personal(store["dining|\(key)"]!),
                                              "aggregate": venueAggregate(key)])
            }
            return (200, venueAggregate(key))
        }

        return (404, ["error": "not_found"])
    }

    // MARK: - Shapes

    private static func now() -> String { ISO8601DateFormatter().string(from: Date()) }

    private static func personal(_ s: Stored) -> [String: Any] {
        var out: [String: Any] = ["overall": s.overall]
        out["taste"] = s.taste ?? NSNull()
        out["value"] = s.value ?? NSNull()
        out["quality"] = s.quality ?? NSNull()
        return out
    }

    private func mine(scope: String) -> [String: Any] {
        var out: [String: Any] = [:]
        for (k, v) in store where k.hasPrefix("\(scope)|") {
            let key = String(k.dropFirst(scope.count + 1))
            out[key] = scope == "ride" ? ["overall": v.overall, "updatedAt": v.updatedAt] : Self.personal(v)
        }
        return out
    }

    private func rideAggregate(_ key: String) -> [String: Any] {
        guard let s = store["ride|\(key)"] else { return ["ratingCount": 0, "overallAverage": NSNull()] }
        return ["ratingCount": 1, "overallAverage": s.overall]
    }

    private func foodAggregate(_ storeKey: String) -> [String: Any] {
        let s = store[storeKey]
        func dim(_ v: Double?) -> (Any, Int) { (v ?? NSNull(), v == nil ? 0 : 1) }
        let t = dim(s?.taste), va = dim(s?.value), q = dim(s?.quality)
        return [
            "ratingCount": s == nil ? 0 : 1, "overallAverage": s?.overall ?? NSNull(),
            "tasteAverage": t.0, "tasteCount": t.1,
            "valueAverage": va.0, "valueCount": va.1,
            "qualityAverage": q.0, "qualityCount": q.1,
        ]
    }

    private func venueAggregate(_ key: String) -> [String: Any] {
        var out = foodAggregate("dining|\(key)")
        out["venueKey"] = key
        return out
    }
}
#endif
