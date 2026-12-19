// LeftoverPrivateRatingsUpload.swift — one-time upload of ratings that were
// still only on the phone when every rating became public.
//
// Two kinds are left over: restaurant ratings (private until now) and festival
// ratings given after the Dec 1 one-time upload (FestivalSharedRatingsUpload).
// The screens now show only the public rating, so these are sent once as
// Overall-only public ratings, and nobody's rating quietly disappears.
//
// Never overwrites a public rating: an item or restaurant this guest already
// rated publicly is skipped, and where the two differ the public one stays.
// Nothing else is sent: no notes, photos, favourites or wishes.
//
// Behind a UserDefaults flag that is set only when everything has been sent or
// skipped. A rejected item (400, or a restaurant the server doesn't know) is
// skipped; being offline, rate limited or unavailable stops the run, and it
// tries again on the next launch. To drop this behaviour, remove the call in
// ParkioApp and this file.

import Foundation

enum LeftoverPrivateRatingsUpload {

    static let uploadedFlagKey = "leftoverPrivateRatingsUploaded.v1"

    static let batchSize = CommunityRatingService.festivalBatchLimit
    static let pauseBetweenBatches: Duration = .seconds(3)
    /// The server allows 10 rating writes a minute, so restaurant ratings (one
    /// request each) go out at least this far apart.
    static let pauseBetweenRestaurantWrites: Duration = .seconds(6)

    /// Restaurant ratings to send, by venueKey, from the private dining store.
    /// Venues with no venueKey can't take a public rating and are left out.
    static func restaurantRatings(from stored: [String: DiningRating]) -> [String: Double] {
        var result: [String: Double] = [:]
        for (stableID, record) in stored {
            guard let rating = record.rating,
                  let venueKey = CommunityRatingService.venueKey(forStableID: stableID)
            else { continue }
            result[venueKey] = rating
        }
        return result
    }

    /// Sends the leftover ratings if that hasn't been done. Returns true when the
    /// flag is (now) set, false when the run stopped early and will try again.
    @discardableResult
    static func runIfNeeded(
        festivalRatings: [String: Double],
        restaurantRatings: [String: Double],
        knownItemIDs: Set<String> = Set(HolidayFestivalTracker.allItems().map(\.id)),
        defaults: UserDefaults = .standard,
        pause: Duration = pauseBetweenBatches,
        restaurantPause: Duration = pauseBetweenRestaurantWrites,
        sleep: @Sendable (Duration) async throws -> Void = { try await Task.sleep(for: $0) },
        myFestivalRatings: @Sendable () async throws -> [String: PersonalDiningRating],
        submitFestival: FestivalSharedRatingsUpload.Submit,
        myRestaurantRating: @Sendable (String) async throws -> PersonalDiningRating?,
        submitRestaurant: @Sendable (String, Double) async throws -> Void
    ) async -> Bool {
        guard !defaults.bool(forKey: uploadedFlagKey) else { return true }

        // ── Festival items ────────────────────────────────────────────────
        let festival = festivalRatings.filter { knownItemIDs.contains($0.key) }
        if !festival.isEmpty {
            let alreadyPublic: [String: PersonalDiningRating]
            do {
                alreadyPublic = try await myFestivalRatings()
            } catch {
                return false
            }
            let submissions = festival
                .filter { alreadyPublic[$0.key] == nil }
                .map { FestivalRatingSubmission(itemID: $0.key, overall: $0.value) }
                .filter(\.isValid)
                .sorted { $0.itemID < $1.itemID }

            var start = 0
            while start < submissions.count {
                if start > 0 { try? await sleep(pause) }
                let batch = Array(submissions[start..<min(start + batchSize, submissions.count)])
                do {
                    _ = try await submitFestival(batch)
                } catch CommunityRatingError.validationFailed {
                    // Something in the batch was rejected: send one at a time and
                    // skip only what the server rejects.
                    for (index, single) in batch.enumerated() {
                        if index > 0 { try? await sleep(restaurantPause) }
                        do {
                            _ = try await submitFestival([single])
                        } catch CommunityRatingError.validationFailed {
                            continue
                        } catch {
                            return false
                        }
                    }
                } catch {
                    return false
                }
                start += batchSize
            }
        }

        // ── Restaurants ──────────────────────────────────────────────────
        var wroteOne = false
        for (venueKey, rating) in restaurantRatings.sorted(by: { $0.key < $1.key }) {
            guard DiningRatingSubmission.isValidStep(rating) else { continue }
            do {
                if try await myRestaurantRating(venueKey) != nil { continue }
                if wroteOne { try? await sleep(restaurantPause) }
                try await submitRestaurant(venueKey, rating)
                wroteOne = true
            } catch CommunityRatingError.validationFailed {
                continue
            } catch CommunityRatingError.unknownVenue {
                continue
            } catch {
                return false
            }
        }

        defaults.set(true, forKey: uploadedFlagKey)
        return true
    }
}
