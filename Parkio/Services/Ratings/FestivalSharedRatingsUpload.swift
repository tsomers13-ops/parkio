// FestivalSharedRatingsUpload.swift — one-time upload of a guest's existing
// private festival ratings as Overall-only shared ratings.
//
// Before half stars and shared festival ratings, a guest's stars on a festival
// item were private. On first launch of this version those ratings are sent to
// the server, once, as Overall-only Community ratings — in batches of up to 20,
// a few seconds apart. Nothing else is sent: no notes, photos, wishes or
// favorites, and nothing for an item with no rating.
//
// It runs behind a UserDefaults flag (the same pattern as
// FestivalItemJournalStore.migratedFlagKey) that is set only after every batch
// has gone through. An item whose id the server rejects (400) is skipped rather
// than failing the whole run. All of them are from the 2026 Festival of the
// Holidays, the only festival that ever had private ratings. To drop this behaviour,
// remove the call in ParkioApp and this file; there is no other trace of it.

import Foundation

enum FestivalSharedRatingsUpload {

    /// Set once every batch has been accepted (or its rejected items skipped).
    static let uploadedFlagKey = "festivalSharedRatingsUploaded.v1"

    static let batchSize = CommunityRatingService.festivalBatchLimit
    static let pauseBetweenBatches: Duration = .seconds(3)
    /// The server allows 10 rating writes a minute, so items resent one at a time
    /// after a rejected batch go out at least this far apart.
    static let pauseBetweenSingles: Duration = .seconds(6)

    typealias Submit = @Sendable ([FestivalRatingSubmission]) async throws -> FestivalRatingWriteResult

    /// Uploads the private ratings if that hasn't been done. Returns true when the
    /// flag is (now) set, false when the run stopped early and will try again
    /// next launch.
    @discardableResult
    static func runIfNeeded(
        entries: [String: FestivalItemJournalEntry],
        knownItemIDs: Set<String> = EpcotHolidays2026.itemIDs,
        defaults: UserDefaults = .standard,
        pause: Duration = pauseBetweenBatches,
        singlePause: Duration = pauseBetweenSingles,
        sleep: @Sendable (Duration) async throws -> Void = { try await Task.sleep(for: $0) },
        submit: Submit
    ) async -> Bool {
        guard !defaults.bool(forKey: uploadedFlagKey) else { return true }

        // Overall only, and only for items the festival really has (old
        // name-based keys left over from before the full menus are not items).
        let submissions = entries
            .filter { knownItemIDs.contains($0.key) }
            .compactMap { id, entry in entry.rating.map { FestivalRatingSubmission(itemID: id, overall: $0) } }
            .filter(\.isValid)
            .sorted { $0.itemID < $1.itemID }

        var start = 0
        while start < submissions.count {
            if start > 0 { try? await sleep(pause) }
            let batch = Array(submissions[start..<min(start + batchSize, submissions.count)])
            do {
                _ = try await submit(batch)
            } catch CommunityRatingError.validationFailed {
                // The server rejected something in this batch. Send the items one
                // at a time and skip only the ones it rejects.
                for (index, single) in batch.enumerated() {
                    // 20 quick single sends would hit the 10-a-minute limit (429).
                    if index > 0 { try? await sleep(singlePause) }
                    do {
                        _ = try await submit([single])
                    } catch CommunityRatingError.validationFailed {
                        continue
                    } catch {
                        return false
                    }
                }
            } catch {
                // Offline, rate limited, unavailable …: stop, keep the flag unset.
                return false
            }
            start += batchSize
        }

        defaults.set(true, forKey: uploadedFlagKey)
        return true
    }
}
