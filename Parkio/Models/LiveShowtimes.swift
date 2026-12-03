// LiveShowtimes.swift — today's live showtimes from Parkio's own API
// (GET /api/parks/{park}/live, the `events` array), and the pure helpers that
// turn them into what the screens show.
//
// Nothing here touches the network or the clock directly: callers pass `now`, so
// every rule is unit tested with a pinned date in both park time zones.

import Foundation

// MARK: - API model

/// One live event. Only the fields the app uses are decoded; the rest of the
/// response is ignored, and a missing field never fails the whole list.
struct LiveEvent: Decodable, Equatable, Sendable {
    let id: String
    let name: String
    /// "show" or "meet".
    let type: String
    /// ISO 8601 start times with the park's UTC offset, sorted, future times only
    /// (as of the server's last update).
    let showtimes: [String]

    private enum CodingKeys: String, CodingKey { case id, name, type, showtimes }

    init(id: String, name: String, type: String, showtimes: [String]) {
        self.id = id; self.name = name; self.type = type; self.showtimes = showtimes
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        name = try c.decode(String.self, forKey: .name)
        id = (try? c.decode(String.self, forKey: .id)) ?? name
        type = (try? c.decode(String.self, forKey: .type)) ?? "show"
        showtimes = (try? c.decode([String].self, forKey: .showtimes)) ?? []
    }

    var isMeet: Bool { type == "meet" }
}

/// What a show looks like on screen: a clean name and the start times still to come today.
struct LiveShowEntry: Identifiable, Equatable, Sendable {
    let id: String
    let name: String
    let isMeet: Bool
    let times: [Date]
    let labels: [String]

    var next: Date { times[0] }
    /// 🎭 for a show, 👑 for a meet-and-greet.
    var mark: String { isMeet ? "👑" : "🎭" }
}

/// What the live list says about one festival show today.
enum LiveShowLookup: Equatable, Sendable {
    /// The live list doesn't have this show (or there is no live data).
    case noMatch
    /// The live list has it, but every start time has passed.
    case doneForToday
    case times([Date])
}

// MARK: - Helpers

enum LiveShowtimes {

    /// The park's own time zone.
    static func timeZone(for park: Park) -> TimeZone {
        switch park {
        case .disneyland, .californiaAdventure:
            return TimeZone(identifier: "America/Los_Angeles")!
        default:
            return TimeZone(identifier: "America/New_York")!
        }
    }

    // MARK: Decoding

    private struct Envelope: Decodable {
        let events: [LiveEvent]?

        private enum CodingKeys: String, CodingKey { case events }
        init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            // Skip an event that doesn't decode instead of dropping the list.
            var list: [LiveEvent] = []
            if var array = try? c.nestedUnkeyedContainer(forKey: .events) {
                while !array.isAtEnd {
                    if let event = try? array.decode(LiveEvent.self) { list.append(event) }
                    else { _ = try? array.decode(Skip.self) }
                }
            }
            events = list
        }
    }
    private struct Skip: Decodable {}

    /// The `events` array of a /live response; empty for anything unreadable.
    static func decodeEvents(_ data: Data) -> [LiveEvent] {
        (try? JSONDecoder().decode(Envelope.self, from: data))?.events ?? []
    }

    // MARK: Dates

    private static let withFraction: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return f
    }()
    private static let plain: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime]
        return f
    }()

    /// An ISO 8601 time with an offset; nil when it can't be read.
    static func parse(_ text: String) -> Date? {
        plain.date(from: text) ?? withFraction.date(from: text)
    }

    /// "4:45 PM" in the park's time zone.
    static func label(_ date: Date, in zone: TimeZone) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = zone
        f.dateFormat = "h:mm a"
        return f.string(from: date)
    }

    /// Start times that are still to come today in the park's zone, without
    /// duplicates, in order. Unreadable times are skipped.
    static func remainingTimes(of event: LiveEvent, now: Date, zone: TimeZone) -> [Date] {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        var seen = Set<Date>()
        return event.showtimes
            .compactMap(parse)
            .filter { $0 >= now && calendar.isDate($0, inSameDayAs: now) }
            .filter { seen.insert($0).inserted }
            .sorted()
    }

    // MARK: Names

    /// "Candlelight Processional at EPCOT International Festival of the Holidays"
    /// shows as "Candlelight Processional".
    static func cleanName(_ name: String) -> String {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let range = trimmed.range(of: #" at EPCOT International .*Festival.*$"#,
                                        options: [.regularExpression, .caseInsensitive])
        else { return trimmed }
        return String(trimmed[..<range.lowerBound])
    }

    // MARK: Lists

    /// The shows that still have a start time today, soonest first.
    static func entries(from events: [LiveEvent], park: Park, now: Date) -> [LiveShowEntry] {
        let zone = timeZone(for: park)
        var byName: [String: LiveShowEntry] = [:]
        for event in events {
            let times = remainingTimes(of: event, now: now, zone: zone)
            guard !times.isEmpty else { continue }
            // The festival suffix, then a trailing " at <land of this park>".
            let name = ShowtimeMyDay.cleanTitle(cleanName(event.name), park: park)
            let entry = LiveShowEntry(id: event.id, name: name, isMeet: event.isMeet, times: times,
                                      labels: times.map { label($0, in: zone) })
            // Two events can clean to the same name; keep one with the earlier start.
            if let existing = byName[name.lowercased()], existing.next <= entry.next { continue }
            byName[name.lowercased()] = entry
        }
        return byName.values.sorted { ($0.next, $0.name) < ($1.next, $1.name) }
    }

    // MARK: Festival matching

    /// The live name for a festival show. `section` is the entertainment section
    /// title; `row` is a row label for sections whose rows are separate shows.
    /// Nil where the live list has no counterpart (Germany's Adventskalender,
    /// the Goofy as Santa row, the narrator rows).
    static func festivalLiveName(section: String, row: String? = nil) -> String? {
        switch section {
        case "Candlelight Processional":
            guard row == nil else { return nil }          // the narrator rows have no live show
            return "Candlelight Processional at EPCOT International Festival of the Holidays"
        case "JOYFUL!":
            guard row == nil else { return nil }
            return "JOYFUL! A Celebration of the Season"
        case "Voices of Liberty as Dickens Carolers":
            guard row == nil else { return nil }
            return "Voices of Liberty - Voices of the Season"
        case "Meet Santa":
            guard let row, row.hasPrefix("Santa Claus in CommuniCore Hall") else { return nil }
            return "See Santa Claus in Communicore Hall"
        case "Holiday storytellers":
            guard let row else { return nil }
            // "Between Morocco and France" must be checked before the countries.
            let table: [(prefix: String, live: String)] = [
                ("Between Morocco and France", "Between Morocco & France Pavilions – Hanukkah Storyteller"),
                ("China", "China Pavilion – Chinese Lion Dancer"),
                ("France", "France Pavilion – Père Noël"),
                ("Italy", "Italy Pavilion – La Befana"),
                ("Japan", "Japan Pavilion – Daruma Storyteller"),
                ("Mexico", "Mexico Pavilion – Las Posadas Celebration"),
                ("Norway", "Norway Pavilion – A Mischievous Magical Barn Santa"),
                ("United Kingdom", "United Kingdom Pavilion – Father Christmas"),
                ("Canada", "Canada Pavilion – Canadian Holiday Voyageurs"),
            ]
            return table.first { row.hasPrefix($0.prefix) }?.live
        default:
            return nil
        }
    }

    /// What the live list says about `liveName` today (case-insensitive match).
    static func lookup(liveName: String?, in events: [LiveEvent], park: Park, now: Date) -> LiveShowLookup {
        guard let liveName else { return .noMatch }
        let wanted = liveName.trimmingCharacters(in: .whitespaces).lowercased()
        let matches = events.filter { $0.name.trimmingCharacters(in: .whitespaces).lowercased() == wanted }
        guard !matches.isEmpty else { return .noMatch }
        let zone = timeZone(for: park)
        var seen = Set<Date>()
        let times = matches.flatMap { remainingTimes(of: $0, now: now, zone: zone) }
            .filter { seen.insert($0).inserted }.sorted()
        return times.isEmpty ? .doneForToday : .times(times)
    }

    /// "Today: 4:45 PM · 6:30 PM · 8:00 PM", or "Done for today"; nil when there is no live match.
    static func todayLine(_ lookup: LiveShowLookup, zone: TimeZone) -> String? {
        switch lookup {
        case .noMatch:      return nil
        case .doneForToday: return "Done for today"
        case .times(let times):
            return "Today: " + times.map { label($0, in: zone) }.joined(separator: " · ")
        }
    }

    /// Live times as menu entries for Add to My Day.
    static func showtimes(from dates: [Date], zone: TimeZone) -> [HolidayShowtime] {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        return dates.map { date in
            let parts = calendar.dateComponents([.hour, .minute], from: date)
            return HolidayShowtime(hour: parts.hour ?? 0, minute: parts.minute ?? 0, label: label(date, in: zone))
        }
    }
}
