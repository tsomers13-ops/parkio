// PastFestivals.swift — what a guest saved at festivals that are over.
//
// Wishes, tasted, favorites, notes and photos stay in the festival journal on the phone,
// and shared ratings stay on parkio.info. Nothing is moved or deleted when a festival ends;
// this only gathers it, by festival and booth, for Profile ▸ Past festivals.

import Foundation
import Observation

/// One past festival with something saved in it.
struct PastFestivalNotes: Identifiable, Sendable {
    let festival: Festival
    /// The booths with only the items the guest saved something for, in menu order.
    let booths: [FestivalBooth]

    var id: String { festival.id }
    var itemCount: Int { booths.reduce(0) { $0 + $1.items.count } }

    /// Every past festival with a saved item: something in the journal, or a shared rating.
    /// `ratings` is festival id → item id → the guest's own Overall.
    static func all(
        on date: Date = Date(),
        in festivals: [Festival] = Festivals.all,
        entries: [String: FestivalItemJournalEntry],
        ratings: [String: [String: Double]] = [:]
    ) -> [PastFestivalNotes] {
        Festivals.past(on: date, in: festivals).compactMap { festival in
            let rated = ratings[festival.id] ?? [:]
            let booths = festival.booths.compactMap { booth -> FestivalBooth? in
                let saved = booth.items.filter { item in
                    rated[item.id] != nil || entries[item.id].map { !$0.isEmpty } == true
                }
                return saved.isEmpty ? nil : booth.with(items: saved)
            }
            return booths.isEmpty ? nil : PastFestivalNotes(festival: festival, booths: booths)
        }
    }
}

/// The guest's own shared ratings at past festivals. Only read when this device already has
/// a rating identity; asking never creates one.
@MainActor
@Observable
final class PastFestivalRatingsModel {

    /// Festival id → item id → Overall.
    private(set) var ratings: [String: [String: Double]] = [:]

    @ObservationIgnored private let service: CommunityRatingService

    init(service: CommunityRatingService = .shared) { self.service = service }

    /// A failed read keeps what was already there.
    func refresh(on date: Date = Date(), in festivals: [Festival] = Festivals.all) async {
        for festival in Festivals.past(on: date, in: festivals) {
            guard let mine = try? await service.myFestivalRatings(festivalID: festival.id) else { continue }
            ratings[festival.id] = mine.mapValues(\.overall)
        }
    }
}
