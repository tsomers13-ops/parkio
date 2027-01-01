// LeftoverPrivateRatingsUpload.swift — sends the star ratings that were private in
// earlier versions, for a guest who said yes to sharing them (see OldStarsSharing).
// Nothing else calls it: without that yes, the stars stay on the phone.
//
// Two kinds can be left: restaurant ratings, and ratings of the 2026 Festival of the
// Holidays, the only festival that ever had private ones. They go as Overall-only
// public ratings. Nothing else is sent: no notes, photos, dates, favourites or wishes.
//
// Never overwrites a public rating: an item or restaurant this guest already rated
// publicly is skipped. A rating the server rejects (400, or a restaurant it doesn't
// know) is skipped too. Being offline, rate limited or unavailable stops the run, and
// what it returns is still to send.

import Foundation

/// Star ratings by festival item id and by restaurant venueKey.
struct OldStars: Codable, Equatable, Sendable {
    var festival: [String: Double] = [:]
    var restaurants: [String: Double] = [:]

    var count: Int { festival.count + restaurants.count }
    var isEmpty: Bool { count == 0 }
}

extension OldStars {
    /// Every star on this phone that could be shared. A restaurant with no venueKey and
    /// an old name-based festival key can't take a public rating, so they are left out.
    init(journal: [String: FestivalItemJournalEntry], dining: [String: DiningRating],
         festivalItemIDs: Set<String> = EpcotHolidays2026.itemIDs) {
        festival = journal
            .filter { festivalItemIDs.contains($0.key) }
            .compactMapValues(\.rating)
            .filter { DiningRatingSubmission.isValidStep($0.value) }
        for (stableID, record) in dining {
            guard let rating = record.rating, DiningRatingSubmission.isValidStep(rating),
                  let venueKey = CommunityRatingService.venueKey(forStableID: stableID)
            else { continue }
            restaurants[venueKey] = rating
        }
    }
}

enum LeftoverPrivateRatingsUpload {

    /// Set by the 1.0.10 test builds before 45, which sent these ratings without asking.
    static let uploadedFlagKey = "leftoverPrivateRatingsUploaded.v1"

    static let batchSize = CommunityRatingService.festivalBatchLimit
    static let pauseBetweenBatches: Duration = .seconds(3)
    /// The server allows 10 rating writes a minute, so single ratings go out at least this
    /// far apart.
    static let pauseBetweenSingles: Duration = .seconds(6)

    /// The four requests it makes.
    struct Server: Sendable {
        var myFestivalRatings: @Sendable () async throws -> [String: PersonalDiningRating]
        var submitFestival: @Sendable ([FestivalRatingSubmission]) async throws -> Void
        var myRestaurantRating: @Sendable (String) async throws -> PersonalDiningRating?
        var submitRestaurant: @Sendable (String, Double) async throws -> Void
    }

    /// Sends the stars and returns the ones still to send: none when all were sent or
    /// skipped. `onProgress` gets what is left after each step, so an interrupted run never
    /// sends a rating twice.
    @MainActor
    @discardableResult
    static func send(
        _ stars: OldStars,
        to server: Server,
        sleep: (Duration) async throws -> Void = { try await Task.sleep(for: $0) },
        onProgress: (OldStars) -> Void = { _ in }
    ) async -> OldStars {
        var left = stars

        // ── Festival items ────────────────────────────────────────────────
        if !left.festival.isEmpty {
            do {
                for id in try await server.myFestivalRatings().keys { left.festival[id] = nil }
            } catch {
                return left
            }
            onProgress(left)
        }
        let submissions = left.festival
            .map { FestivalRatingSubmission(itemID: $0.key, overall: $0.value) }
            .sorted { $0.itemID < $1.itemID }
        for start in stride(from: 0, to: submissions.count, by: batchSize) {
            if start > 0 { try? await sleep(pauseBetweenBatches) }
            let batch = Array(submissions[start..<min(start + batchSize, submissions.count)])
            do {
                try await server.submitFestival(batch)
            } catch CommunityRatingError.validationFailed {
                // Something in the batch was rejected: send one at a time and skip only
                // what the server rejects.
                for (index, single) in batch.enumerated() {
                    if index > 0 { try? await sleep(pauseBetweenSingles) }
                    do {
                        try await server.submitFestival([single])
                    } catch CommunityRatingError.validationFailed {
                    } catch {
                        return left
                    }
                    left.festival[single.itemID] = nil
                    onProgress(left)
                }
            } catch {
                return left
            }
            for sent in batch { left.festival[sent.itemID] = nil }
            onProgress(left)
        }

        // ── Restaurants ──────────────────────────────────────────────────
        var wroteOne = false
        for (venueKey, rating) in left.restaurants.sorted(by: { $0.key < $1.key }) {
            do {
                if try await server.myRestaurantRating(venueKey) == nil {
                    if wroteOne { try? await sleep(pauseBetweenSingles) }
                    wroteOne = true
                    try await server.submitRestaurant(venueKey, rating)
                }
            } catch CommunityRatingError.validationFailed {
            } catch CommunityRatingError.unknownVenue {
            } catch {
                return left
            }
            left.restaurants[venueKey] = nil
            onProgress(left)
        }
        return left
    }
}

extension LeftoverPrivateRatingsUpload.Server {
    /// parkio.info, or the in-memory stub in a UI test.
    static var live: Self {
        let service = CommunityRatingService.shared
        let festivalID = EpcotHolidays2026.festivalID
        return Self(
            myFestivalRatings: { try await service.myFestivalRatings(festivalID: festivalID) },
            submitFestival: { _ = try await service.submitFestival($0, festivalID: festivalID) },
            myRestaurantRating: { try await service.myRating(venueKey: $0) },
            submitRestaurant: { venueKey, overall in
                _ = try await service.submit(DiningRatingSubmission(overall: overall), venueKey: venueKey)
            }
        )
    }
}
