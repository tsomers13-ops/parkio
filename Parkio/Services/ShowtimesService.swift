// ShowtimesService.swift — fetches today's live showtimes from Parkio's own API.
//
//   GET {ParkioAPI.baseURL}/api/parks/{parkSlug}/live      (edge-cached 5 minutes)
//
// One request per park at most every 5 minutes (in-memory cache), no retries, and
// any failure gives an empty list. It is separate from WaitTimeService and never
// touches the wait-time pipeline.

import Foundation
import Observation

actor ShowtimesService {

    /// How long a park's answer is reused.
    static let cacheLifetime: TimeInterval = 5 * 60

    typealias Fetch = @Sendable (URL) async throws -> Data

    private let fetch: Fetch
    private let baseURL: URL
    private var cache: [String: (fetched: Date, events: [LiveEvent])] = [:]
    private(set) var requestCount = 0

    init(baseURL: URL = ParkioAPI.baseURL, fetch: Fetch? = nil) {
        self.baseURL = baseURL
        #if DEBUG
        if fetch == nil, UITestConfiguration.stubsShowtimes {
            self.fetch = { _ in Self.uiTestStubBody() }
            return
        }
        #endif
        self.fetch = fetch ?? { url in
            var request = URLRequest(url: url, timeoutInterval: 15)
            request.setValue("application/json", forHTTPHeaderField: "Accept")
            let (data, response) = try await URLSession.shared.data(for: request)
            guard (response as? HTTPURLResponse).map({ (200..<300).contains($0.statusCode) }) ?? false else {
                throw URLError(.badServerResponse)
            }
            return data
        }
    }

    #if DEBUG
    /// UI tests only: one show at +5, +65 and +125 minutes (park-local ISO 8601).
    static func uiTestStubBody(now: Date = Date()) -> Data {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]
        formatter.timeZone = LiveShowtimes.timeZone(for: .epcot)
        let times = [5, 65, 125].map { "\"" + formatter.string(from: now.addingTimeInterval(Double($0) * 60)) + "\"" }
        let later = [6, 66, 126].map { "\"" + formatter.string(from: now.addingTimeInterval(Double($0) * 60)) + "\"" }
        let json = #"{"events":[{"id":"stub-luminous","name":"Luminous The Symphony of Us","type":"show","showtimes":[\#(times.joined(separator: ","))]},{"id":"stub-philharmonic","name":"Main Street Philharmonic at Main Street, U.S.A.","type":"show","showtimes":[\#(later.joined(separator: ","))]}]}"#
        return Data(json.utf8)
    }
    #endif

    /// `/api/parks/epcot/live/` — the website runs with trailing slashes.
    static func path(for park: Park) -> String { "/api/parks/\(park.backendId)/live/" }

    /// The park's live events; cached for five minutes. Empty when offline or on any error.
    func events(for park: Park, isOnline: Bool, now: Date = Date()) async -> [LiveEvent] {
        if let hit = cache[park.backendId], now.timeIntervalSince(hit.fetched) < Self.cacheLifetime {
            return hit.events
        }
        guard isOnline, let url = ParkioAPI.url(path: Self.path(for: park), base: baseURL) else {
            return cache[park.backendId]?.events ?? []
        }
        requestCount += 1
        do {
            let events = LiveShowtimes.decodeEvents(try await fetch(url))
            cache[park.backendId] = (now, events)
            return events
        } catch {
            // No retry loop; try again the next time something asks.
            return []
        }
    }
}

/// What the screens read: the latest events for each park.
@MainActor
@Observable
final class LiveShowtimesModel {
    private(set) var eventsByPark: [String: [LiveEvent]] = [:]
    @ObservationIgnored private let service: ShowtimesService

    init(service: ShowtimesService = ShowtimesService()) {
        self.service = service
    }

    func events(for park: Park) -> [LiveEvent] { eventsByPark[park.backendId] ?? [] }

    /// Asks the service (which reuses a recent answer) and publishes the result.
    func refresh(_ park: Park) async {
        let online = ConnectivityMonitor.shared.isConnected
        let events = await service.events(for: park, isOnline: online)
        eventsByPark[park.backendId] = events
    }
}
