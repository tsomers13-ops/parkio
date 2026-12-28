// FestivalShows.swift — a festival's entertainment: sections of shows, the rows inside
// them, and nightly lineups (a different performer by date).
//
// A row or section carries everything the screens need: its dates, where it plays, its name
// in the live showtimes feed. The text itself is shown as its source wrote it.

import Foundation

enum FestivalShowStatus: Equatable, Sendable {
    /// The row's dates are over.
    case ended
    /// A performer who is on today (Orlando time).
    case today
    /// Not over yet, or it has no end date.
    case upcoming
}

/// The days something is on: single days, runs of days, or both ("Jan 15, 17-18 and 21").
struct FestivalDates: Hashable, Sendable {
    let runs: [ClosedRange<FestivalDay>]

    init(_ runs: [ClosedRange<FestivalDay>]) { self.runs = runs }
    init(_ first: FestivalDay, _ last: FestivalDay) { runs = [first...last] }
    init(days: [FestivalDay]) { runs = days.map { $0...$0 } }

    var first: FestivalDay? { runs.map(\.lowerBound).min() }
    var last: FestivalDay? { runs.map(\.upperBound).max() }
    func contains(_ day: FestivalDay) -> Bool { runs.contains { $0.contains(day) } }
}

struct FestivalShowRow: Identifiable, Hashable, Sendable {
    /// What the row is about (a date range, a pavilion, a meet-and-greet).
    let label: String
    /// The performer, or the times, exactly as the source writes them.
    let text: String
    /// When it is on, if that is not the whole festival. A performer in a lineup needs it.
    var dates: FestivalDates? = nil
    /// True for a performer in the section's lineup: it has no showtimes of its own.
    var isPerformer = false
    /// Times are windows ("from 11:30 a.m. to 3:15 p.m."), not start times.
    var timesAreWindows = false
    /// Where it plays, for My Day.
    var location: String? = nil
    /// Its name in the live showtimes feed; nil when the feed doesn't have it.
    var liveName: String? = nil

    var id: String { label }

    func status(on date: Date = Date()) -> FestivalShowStatus {
        guard let dates, let last = dates.last else { return .upcoming }
        let today = FestivalDay(orlandoDayOf: date)
        if today > last { return .ended }
        return isPerformer && dates.contains(today) ? .today : .upcoming
    }
}

/// How a section with a different performer by date names tonight's.
struct FestivalLineup: Hashable, Sendable {
    /// On the festival screen: "Tonight's narrator".
    let tonightLabel: String
    /// On the EPCOT Home card: "Tonight's Candlelight narrator".
    let homeLabel: String
    /// Before the name in My Day: "Narrator".
    let detailLabel: String
}

struct FestivalShowSection: Identifiable, Hashable, Sendable {
    let title: String
    /// The description, with times and location where the source gives them.
    let intro: String?
    /// Heading above the rows ("Narrators by date:").
    let rowsHeading: String?
    let rows: [FestivalShowRow]
    /// A caution the source attaches to this section.
    let note: String?
    /// Where to queue.
    var queueNote: String? = nil
    /// Set when the rows are performers by date.
    var lineup: FestivalLineup? = nil
    var location: String? = nil
    var liveName: String? = nil

    var id: String { title }

    /// My Day detail for a night with a named performer: "Narrator: Eva Longoria".
    func detail(performer: FestivalShowRow?) -> String? {
        guard let lineup, let performer else { return nil }
        return "\(lineup.detailLabel): \(performer.text)"
    }
}

/// A lettered show spot on the official festival map.
struct FestivalShowSpot: Identifiable, Hashable, Sendable {
    /// Where the spot's times are in the entertainment list.
    enum Source: Hashable, Sendable {
        case section(title: String)
        case row(labelPrefix: String)
    }

    let letter: String
    let name: String
    let location: String
    let source: Source

    var id: String { letter }
}

/// What a show spot's sheet shows: one row, or a whole section.
struct FestivalShowEntry: Sendable {
    let title: String
    let text: String
    var row: FestivalShowRow? = nil
    var section: FestivalShowSection? = nil
}

extension Festival {

    /// The show's row or section from the entertainment list.
    func showEntry(for spot: FestivalShowSpot) -> FestivalShowEntry? {
        switch spot.source {
        case .row(let prefix):
            return entertainment.flatMap(\.rows).first { $0.label.hasPrefix(prefix) }
                .map { FestivalShowEntry(title: $0.label, text: $0.text, row: $0) }
        case .section(let title):
            return entertainment.first { $0.title == title }
                .map { FestivalShowEntry(title: $0.title, text: $0.intro ?? "", section: $0) }
        }
    }
}
