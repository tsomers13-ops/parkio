// CommunityRatingModels.swift — wire contract for Parkio Community Dining Ratings.
//
// These mirror the live Website API exactly; they are not a local model the app
// is free to reshape. The same rows back the website and this app, so a rating
// left here and a rating left on parkio.info land in the same community.
//
// Deliberately NOT to be confused with `DiningRating`, which is the private,
// on-device journal (favourite, notes, never leaves the device). This file is
// about the public, server-owned community score. Different data, different
// lifetime, different privacy story — hence different names.
//
// Two invariants carried from the backend:
//   • Zero is not the same as unavailable. An unrated venue has count 0 and a
//     nil average — never 0.0, which reads as "rated, and bad".
//   • Each optional dimension carries its own count, because a venue can have
//     40 Overall ratings and 6 Value ratings.

import Foundation

// MARK: - Aggregate

/// The public community aggregate for one venue.
struct CommunityRatingAggregate: Codable, Equatable, Sendable {

    let venueKey: String

    /// Number of Overall ratings. Zero is a fact, not a failure.
    let ratingCount: Int

    /// `nil` when nobody has rated this venue. Never 0.0 in that case.
    let overallAverage: Double?

    let tasteAverage: Double?
    let tasteCount: Int
    let valueAverage: Double?
    let valueCount: Int
    let qualityAverage: Double?
    let qualityCount: Int

    /// True when at least one guest has rated this venue.
    var hasRatings: Bool { ratingCount > 0 && overallAverage != nil }
}

/// The compact shape returned by the bulk discovery endpoint.
struct CommunityRatingSummary: Codable, Equatable, Sendable {
    let ratingCount: Int
    let overallAverage: Double?

    var hasRatings: Bool { ratingCount > 0 && overallAverage != nil }
}

/// `GET /api/dining/ratings/?venueKeys=…`
struct CommunityRatingSummaryResponse: Codable, Equatable, Sendable {
    let ratings: [String: CommunityRatingSummary]
}

// MARK: - Personal rating

/// This guest's own current rating for a venue.
///
/// Optional dimensions are genuinely optional: `nil` means "not answered",
/// never zero and never a copy of `overall`.
///
/// Stars are half steps (1, 1.5 … 5). A whole number in the JSON (`4`) decodes
/// as a Double like any other.
struct PersonalDiningRating: Codable, Equatable, Sendable {
    let overall: Double
    let taste: Double?
    let value: Double?
    let quality: Double?
}

/// `GET /api/dining/[venueKey]/ratings/me/` — `rating` is null when the guest
/// has not rated this venue, or is not identified at all.
struct PersonalRatingResponse: Codable, Equatable, Sendable {
    let venueKey: String
    let rating: PersonalDiningRating?
}

// MARK: - Submission

/// What the guest is submitting.
///
/// Encoding omits unanswered dimensions entirely rather than sending null, so
/// an unanswered Taste never reaches the database as a value.
struct DiningRatingSubmission: Equatable, Sendable {

    /// Required. Half-step stars, 1 to 5.
    let overall: Double
    let taste: Double?
    let value: Double?
    let quality: Double?

    init(overall: Double, taste: Double? = nil, value: Double? = nil, quality: Double? = nil) {
        self.overall = overall
        self.taste = taste
        self.value = value
        self.quality = quality
    }

    /// 1–5 in half steps, matching the backend's validation.
    static let starRange = 1.0...5.0

    /// True for 1, 1.5, 2 … 5: between 1 and 5, and twice the value is a whole number.
    static func isValidStep(_ value: Double) -> Bool {
        starRange.contains(value) && (value * 2).rounded() == value * 2
    }

    var isValid: Bool {
        guard Self.isValidStep(overall) else { return false }
        for dimension in [taste, value, quality] {
            if let dimension, !Self.isValidStep(dimension) { return false }
        }
        return true
    }
}

extension DiningRatingSubmission: Encodable {
    enum CodingKeys: String, CodingKey { case overall, taste, value, quality }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(overall, forKey: .overall)
        // encodeIfPresent, never encode(nil): the backend rejects unknown
        // shapes and treats an absent dimension as "not answered".
        try container.encodeIfPresent(taste, forKey: .taste)
        try container.encodeIfPresent(value, forKey: .value)
        try container.encodeIfPresent(quality, forKey: .quality)
    }
}

/// `POST /api/dining/[venueKey]/ratings/` response.
///
/// The aggregate here is authoritative — callers replace what they were
/// showing rather than incrementing a count locally, because an update must
/// not add a vote and only the server knows which case it was.
struct DiningRatingSubmissionResponse: Codable, Equatable, Sendable {
    let rating: PersonalDiningRating
    let aggregate: CommunityRatingAggregate?
}

/// Whether the server created a new rating or revised an existing one.
enum DiningRatingWriteOutcome: Equatable, Sendable {
    case created
    case updated
}

struct DiningRatingSubmissionResult: Equatable, Sendable {
    let outcome: DiningRatingWriteOutcome
    let rating: PersonalDiningRating
    let aggregate: CommunityRatingAggregate?
}


// MARK: - Festival item ratings
//
// Same community, same rules, different subject: a festival food or drink item
// instead of a restaurant. Item ids are the app's own `FestivalItem.id`.

/// The public aggregate for one festival item. Unrated items have count 0 and
/// nil averages — never 0.0.
struct FestivalRatingAggregate: Codable, Equatable, Sendable {
    let ratingCount: Int
    let overallAverage: Double?
    let tasteAverage: Double?
    let tasteCount: Int
    let valueAverage: Double?
    let valueCount: Int
    let qualityAverage: Double?
    let qualityCount: Int

    /// The same aggregate in the shape the restaurant views already show.
    func community(itemID: String) -> CommunityRatingAggregate {
        CommunityRatingAggregate(
            venueKey: itemID, ratingCount: ratingCount, overallAverage: overallAverage,
            tasteAverage: tasteAverage, tasteCount: tasteCount,
            valueAverage: valueAverage, valueCount: valueCount,
            qualityAverage: qualityAverage, qualityCount: qualityCount
        )
    }

    var summary: CommunityRatingSummary {
        CommunityRatingSummary(ratingCount: ratingCount, overallAverage: overallAverage)
    }
}

/// `GET /api/festival-ratings/{festivalId}/` — every item is present.
struct FestivalRatingAggregatesResponse: Codable, Equatable, Sendable {
    let festivalId: String?
    let ratings: [String: FestivalRatingAggregate]
}

/// `GET /api/festival-ratings/{festivalId}/me/` — only the items this guest rated.
struct FestivalMyRatingsResponse: Codable, Equatable, Sendable {
    let festivalId: String?
    let ratings: [String: PersonalDiningRating]
}

/// One festival rating going out. `overall == nil` takes the guest's rating back
/// (and must carry no dimensions).
struct FestivalRatingSubmission: Equatable, Sendable {
    let itemID: String
    let overall: Double?
    let taste: Double?
    let value: Double?
    let quality: Double?

    init(itemID: String, overall: Double?, taste: Double? = nil, value: Double? = nil, quality: Double? = nil) {
        self.itemID = itemID
        self.overall = overall
        self.taste = taste
        self.value = value
        self.quality = quality
    }

    /// Withdraws this guest's rating for the item.
    static func clear(itemID: String) -> FestivalRatingSubmission {
        FestivalRatingSubmission(itemID: itemID, overall: nil)
    }

    var isValid: Bool {
        guard !itemID.isEmpty else { return false }
        guard let overall else { return taste == nil && value == nil && quality == nil }
        guard DiningRatingSubmission.isValidStep(overall) else { return false }
        return [taste, value, quality].allSatisfy { $0.map(DiningRatingSubmission.isValidStep) ?? true }
    }
}

extension FestivalRatingSubmission: Encodable {
    enum CodingKeys: String, CodingKey { case itemId, overall, taste, value, quality }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(itemID, forKey: .itemId)
        if let overall {
            try container.encode(overall, forKey: .overall)
            // Unanswered dimensions are left out, never sent as null.
            try container.encodeIfPresent(taste, forKey: .taste)
            try container.encodeIfPresent(value, forKey: .value)
            try container.encodeIfPresent(quality, forKey: .quality)
        } else {
            // The one place null is sent on purpose: it withdraws the rating.
            try container.encodeNil(forKey: .overall)
        }
    }
}

/// `POST /api/festival-ratings/{festivalId}/` response, for the items sent.
/// A rating that was withdrawn comes back as null.
struct FestivalRatingsWriteResponse: Decodable, Equatable, Sendable {
    let festivalId: String?
    let ratings: [String: PersonalDiningRating?]
    let aggregates: [String: FestivalRatingAggregate]?
}

struct FestivalRatingWriteResult: Equatable, Sendable {
    let outcome: DiningRatingWriteOutcome
    let ratings: [String: PersonalDiningRating?]
    /// Authoritative: replace what was showing, never add to a count locally.
    let aggregates: [String: FestivalRatingAggregate]
}

// MARK: - What is being rated

/// The thing a Community rating is about, so the restaurant views and view model
/// serve festival items too.
enum RatingTarget: Equatable, Sendable {
    case venue(String)
    /// A festival food or drink item, by its item id and the festival it belongs to.
    case festivalItem(String, festivalID: String)
    /// A ride, by its rideKey. Overall only.
    case ride(String)

    /// The venueKey, item id or rideKey.
    var key: String {
        switch self {
        case .venue(let key), .festivalItem(let key, _), .ride(let key): return key
        }
    }

    var isFestivalItem: Bool {
        if case .festivalItem = self { return true }
        return false
    }

    var isRide: Bool {
        if case .ride = self { return true }
        return false
    }

    /// Whether a guest can take their rating back. The restaurant route cannot
    /// withdraw a rating, only replace it.
    var canWithdraw: Bool { !isVenue }

    var isVenue: Bool {
        if case .venue = self { return true }
        return false
    }
}

// MARK: - Ride ratings
//
// Shared ride ratings carry Overall only (half stars). The wire shapes differ a
// little from restaurants: a write is always a 200 (the response cannot tell a
// first rating from a revision), and a withdrawn rating comes back as null.

/// One ride's public aggregate. Unrated is a count of 0 and a nil average — never 0.0.
struct RideRatingAggregate: Codable, Equatable, Sendable {
    let ratingCount: Int
    let overallAverage: Double?

    /// The same aggregate in the shape the Community views already show.
    func community(rideKey: String) -> CommunityRatingAggregate {
        CommunityRatingAggregate(
            venueKey: rideKey, ratingCount: ratingCount, overallAverage: overallAverage,
            tasteAverage: nil, tasteCount: 0, valueAverage: nil, valueCount: 0,
            qualityAverage: nil, qualityCount: 0
        )
    }
}

/// `GET /api/ride-ratings/` — every ride in the registry is present.
struct RideRatingAggregatesResponse: Decodable, Equatable, Sendable {
    let ratings: [String: RideRatingAggregate]
}

/// This guest's own rating of one ride.
struct MyRideRating: Codable, Equatable, Sendable {
    let overall: Double
    /// ISO-8601, as the server stored it.
    let updatedAt: String?

    var updatedDate: Date? { updatedAt.flatMap(RideRatingDates.parse) }
}

/// `GET /api/ride-ratings/me/` — only the rides this guest rated.
struct MyRideRatingsResponse: Decodable, Equatable, Sendable {
    let ratings: [String: MyRideRating]
}

enum RideRatingDates {
    /// With or without fractional seconds.
    static func parse(_ text: String) -> Date? {
        let plain = ISO8601DateFormatter()
        if let date = plain.date(from: text) { return date }
        let fractional = ISO8601DateFormatter()
        fractional.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return fractional.date(from: text)
    }
}

/// One ride rating going out. `overall == nil` takes the guest's rating back.
struct RideRatingSubmission: Equatable, Sendable {
    let rideKey: String
    let overall: Double?

    static func clear(rideKey: String) -> RideRatingSubmission {
        RideRatingSubmission(rideKey: rideKey, overall: nil)
    }

    var isValid: Bool {
        guard !rideKey.isEmpty else { return false }
        guard let overall else { return true }
        return DiningRatingSubmission.isValidStep(overall)
    }
}

extension RideRatingSubmission: Encodable {
    enum CodingKeys: String, CodingKey { case rideKey, overall }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(rideKey, forKey: .rideKey)
        if let overall {
            try container.encode(overall, forKey: .overall)
        } else {
            // The one place null is sent on purpose: it withdraws the rating.
            try container.encodeNil(forKey: .overall)
        }
    }
}

/// `POST /api/ride-ratings/` response, for the rides sent. A withdrawn rating is null,
/// and `aggregates` is null when the server could not re-read them.
struct RideRatingsWriteResponse: Decodable, Equatable, Sendable {
    let ratings: [String: MyRideRating?]
    let aggregates: [String: RideRatingAggregate]?
}

struct RideRatingWriteResult: Equatable, Sendable {
    let ratings: [String: MyRideRating?]
    /// Authoritative when present: replace what was showing, never add to a count locally.
    let aggregates: [String: RideRatingAggregate]
}

// MARK: - Rating text

enum RatingText {
    /// "4" for a whole rating, "4.5" for a half step.
    static func stars(_ value: Double) -> String {
        value == value.rounded() ? String(Int(value)) : String(format: "%.1f", value)
    }

    /// Snaps to the nearest half step and keeps it inside 1…5.
    static func clampedHalfStep(_ value: Double) -> Double {
        max(1, min(5, (value * 2).rounded() / 2))
    }
}
