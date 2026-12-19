// DiningRating.swift — On-device user rating for a dining venue.
//
// Stored by DiningRatingStore as [attractionID: DiningRating] via
// JSONEncoder / UserDefaults — the same persistence pattern used for
// attraction favourites and recently-viewed lists.
//
// attractionID is the MasterAttraction stableID: "{Park.rawValue}|{land}|{name}".
//
// No accounts, cloud sync, or social features. Data never leaves the device.

import Foundation

// MARK: - DiningRating

struct DiningRating: Codable, Equatable {

    // MARK: Identity

    /// stableID of the rated venue — matches MasterAttraction.stableID and Ride.id.
    var attractionID: String

    // MARK: Rating fields

    /// Overall rating, 1–5 stars in half steps (4.5 is a real rating); nil when
    /// the guest has only a favourite or a note. Since ratings became public this
    /// mirrors the guest's Parkio Community rating (kept in step by
    /// `DiningRatingStore.recordSharedRating`), so recommendations and sorting
    /// keep working offline. Restaurants with no venueKey keep any rating saved
    /// before then.
    var rating: Double?

    /// User has marked this venue as a personal favourite.
    var isFavorite: Bool

    /// Personal note, max 200 characters. Empty string when not provided.
    var notes: String

    // MARK: Timestamps

    /// Date of the user's most-recent logged visit, if any.
    /// Updated from Ride.mostRecentDate each time a rating is saved.
    var lastVisited: Date?

    /// Timestamp when this rating was last saved.
    var dateRated: Date

    // MARK: Init

    init(
        attractionID: String,
        rating:       Double?,
        isFavorite:   Bool   = false,
        notes:        String = "",
        lastVisited:  Date?  = nil,
        dateRated:    Date   = Date()
    ) {
        self.attractionID = attractionID
        self.rating       = rating.map(RatingText.clampedHalfStep)
        self.isFavorite   = isFavorite
        self.notes        = String(notes.prefix(200))
        self.lastVisited  = lastVisited
        self.dateRated    = dateRated
    }

    // MARK: Decoding

    private enum CodingKeys: String, CodingKey {
        case attractionID, rating, isFavorite, notes, lastVisited, dateRated
    }

    /// Reads a rating saved as a whole number (before half stars) as well as a
    /// Double, so ratings saved by earlier versions keep loading. A record with
    /// no rating (a favourite or a note only) loads with a nil rating.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let saved: Double?
        if let value = try? c.decodeIfPresent(Double.self, forKey: .rating) {
            saved = value
        } else if let value = try? c.decodeIfPresent(Int.self, forKey: .rating) {
            saved = Double(value)
        } else {
            saved = nil
        }
        self.init(
            attractionID: try c.decode(String.self, forKey: .attractionID),
            rating:       saved,
            isFavorite:   try c.decodeIfPresent(Bool.self, forKey: .isFavorite) ?? false,
            notes:        try c.decodeIfPresent(String.self, forKey: .notes) ?? "",
            lastVisited:  try c.decodeIfPresent(Date.self, forKey: .lastVisited),
            dateRated:    try c.decodeIfPresent(Date.self, forKey: .dateRated) ?? Date()
        )
    }
}
