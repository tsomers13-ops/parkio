// EpcotHolidayShowStatus.swift — which festival shows have passed.
//
// The show text in EpcotHolidayEntertainment.swift is copied verbatim from the
// guide and is never edited here. This file only adds the dates behind it:
//   • each Candlelight Processional narrator's date range, and
//   • the last day of shows that end before the festival does.
// Everything is decided on the Orlando calendar day, whatever time zone the
// phone is in.

import Foundation

/// A calendar day in the festival (2026), compared by year, month, day.
struct FestivalDay: Comparable, Hashable, Sendable {
    let year: Int
    let month: Int
    let day: Int

    init(_ month: Int, _ day: Int, year: Int = 2026) {
        self.year = year
        self.month = month
        self.day = day
    }

    /// The Orlando calendar day that `date` falls on.
    init(orlandoDayOf date: Date) {
        let parts = EpcotHolidayFestival.orlando.dateComponents([.year, .month, .day], from: date)
        self.init(parts.month ?? 1, parts.day ?? 1, year: parts.year ?? 2026)
    }

    static func < (lhs: FestivalDay, rhs: FestivalDay) -> Bool {
        (lhs.year, lhs.month, lhs.day) < (rhs.year, rhs.month, rhs.day)
    }
}

enum HolidayShowStatus: Equatable, Sendable {
    /// The row's dates are over.
    case ended
    /// A narrator whose range includes today (Orlando time).
    case today
    /// Not over yet, or the guide gives it no end date.
    case upcoming
}

extension EpcotHolidayFestival {

    static let candlelightTitle = "Candlelight Processional"

    /// First and last day of each narrator's run, keyed by the row's label in
    /// the guide ("Nov. 29-Dec. 1" …).
    static let narratorDays: [String: (first: FestivalDay, last: FestivalDay)] = [
        "Nov. 27-28":      (FestivalDay(11, 27), FestivalDay(11, 28)),
        "Nov. 29-Dec. 1":  (FestivalDay(11, 29), FestivalDay(12, 1)),
        "Dec. 2-3":        (FestivalDay(12, 2),  FestivalDay(12, 3)),
        "Dec. 4-5":        (FestivalDay(12, 4),  FestivalDay(12, 5)),
        "Dec. 6-7":        (FestivalDay(12, 6),  FestivalDay(12, 7)),
        "Dec. 8-9":        (FestivalDay(12, 8),  FestivalDay(12, 9)),
        "Dec. 10-12":      (FestivalDay(12, 10), FestivalDay(12, 12)),
        "Dec. 13-14":      (FestivalDay(12, 13), FestivalDay(12, 14)),
        "Dec. 15-16":      (FestivalDay(12, 15), FestivalDay(12, 16)),
        "Dec. 17-19":      (FestivalDay(12, 17), FestivalDay(12, 19)),
        "Dec. 20-21":      (FestivalDay(12, 20), FestivalDay(12, 21)),
        "Dec. 22-23":      (FestivalDay(12, 22), FestivalDay(12, 23)),
        "Dec. 24-25":      (FestivalDay(12, 24), FestivalDay(12, 25)),
        "Dec. 26-27":      (FestivalDay(12, 26), FestivalDay(12, 27)),
        "Dec. 28-30":      (FestivalDay(12, 28), FestivalDay(12, 30)),
    ]

    /// Shows that finish before the festival does, keyed by the row's label in
    /// the guide.
    static let showLastDays: [String: FestivalDay] = [
        "Santa Claus in CommuniCore Hall": FestivalDay(12, 24),          // "Daily through December 24"
        "China, Chinese Lion Dancer (daily through Dec 25)": FestivalDay(12, 25),
    ]

    static func status(of row: HolidayShowRow, on date: Date = Date()) -> HolidayShowStatus {
        let today = FestivalDay(orlandoDayOf: date)
        if let range = narratorDays[row.label] {
            if today > range.last { return .ended }
            if today >= range.first { return .today }
            return .upcoming
        }
        if let last = showLastDays[row.label], today > last { return .ended }
        return .upcoming
    }

    /// Whether `row` is a Candlelight narrator row (gets a check mark when
    /// it has passed).
    static func isNarratorRow(_ row: HolidayShowRow) -> Bool {
        narratorDays[row.label] != nil
    }

    /// The narrator for today's Orlando date, if the festival is on.
    static func tonightsNarrator(on date: Date = Date()) -> HolidayShowRow? {
        guard isActive(on: date),
              let candlelight = entertainment.first(where: { $0.title == candlelightTitle })
        else { return nil }
        return candlelight.rows.first { status(of: $0, on: date) == .today }
    }
}
