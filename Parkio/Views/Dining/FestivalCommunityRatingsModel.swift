// FestivalCommunityRatingsModel.swift — the Community average shown next to each
// festival item in the booth list.
//
// One bulk request for every item (the same cached answer the item screen uses),
// never one per row. When it can't be read the badges simply don't show; an
// unavailable service is never drawn as "no ratings".

import Foundation
import Observation

@MainActor
@Observable
final class FestivalCommunityRatingsModel {

    /// Item id → compact average and count, for every item the server listed.
    private(set) var summaries: [String: CommunityRatingSummary] = [:]

    @ObservationIgnored private let service: CommunityRatingService

    init(service: CommunityRatingService = .shared) {
        self.service = service
    }

    /// Asks the shared service (which reuses a recent answer) and publishes the
    /// result. A failure keeps whatever was already showing.
    func refresh(festivalID: String) async {
        guard let all = try? await service.festivalAggregates(festivalID: festivalID) else { return }
        summaries = all.mapValues(\.summary)
    }
}
