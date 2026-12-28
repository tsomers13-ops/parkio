// FestivalShowtimes.swift — turns the guide's showtime text into times
// that can go on My Day, and builds the My Day items for festival shows and
// food booths.
//
// The copied guide text is never edited. Times are read out of it:
//   • "11:05 a.m., 12:00, 12:50, 2:35, 3:40, 5:15 p.m."  (a.m./p.m. only on some)
//   • "at 4:45 p.m., 6:30 p.m., and 8 p.m. in the America Gardens Theatre"
//   • "from 11:30 a.m. to 3:15 p.m. and from 4:10 p.m. to 6:45 p.m." (windows)
// Festival items on My Day carry a `festivalKey` naming their festival, so they
// are not added twice and leave Today once that festival is over (Orlando time).

import Foundation

struct FestivalShowtime: Identifiable, Hashable, Sendable {
    let hour: Int      // 0–23
    let minute: Int
    /// What the menu shows: "11:05 AM", or "11:30 AM – 3:15 PM" for a window.
    let label: String

    var id: String { "\(hour):\(minute)" }
}

enum FestivalShowtimes {

    // MARK: - Parsing

    private struct Token {
        let hour12: Int
        let minute: Int
        let meridiem: Bool?     // true = p.m., false = a.m., nil = not written
    }

    /// A time needs a colon or a written a.m./p.m. — that keeps "50-piece",
    /// "2026" and "Dec 24" out.
    private static let pattern = try! NSRegularExpression(
        pattern: #"(?<![\d:])(\d{1,2})(?::(\d{2}))?\s*(a\.m\.|p\.m\.)?(?![\d:])"#
    )

    private static func tokens(in text: String) -> [Token] {
        let range = NSRange(text.startIndex..., in: text)
        return pattern.matches(in: text, range: range).compactMap { match in
            func group(_ i: Int) -> String? {
                Range(match.range(at: i), in: text).map { String(text[$0]) }
            }
            let hasColon = group(2) != nil
            let meridiem = group(3).map { $0 == "p.m." }
            guard hasColon || meridiem != nil, let hour = group(1).flatMap(Int.init),
                  (1...12).contains(hour)
            else { return nil }
            return Token(hour12: hour, minute: group(2).flatMap(Int.init) ?? 0, meridiem: meridiem)
        }
    }

    private static func minutesOfDay(hour12: Int, minute: Int, pm: Bool) -> Int {
        ((hour12 % 12) + (pm ? 12 : 0)) * 60 + minute
    }

    /// The 24-hour minute for every token. Where a.m./p.m. isn't written it is
    /// the latest reading that does not pass the next time in the list
    /// ("12:00, 1:00, 4:00 p.m." → 12:00 PM, 1:00 PM, 4:00 PM).
    private static func resolved(_ tokens: [Token]) -> [Int] {
        var result = [Int](repeating: 0, count: tokens.count)
        var next: Int? = nil
        for index in tokens.indices.reversed() {
            let token = tokens[index]
            let value: Int
            if let pm = token.meridiem {
                value = minutesOfDay(hour12: token.hour12, minute: token.minute, pm: pm)
            } else {
                let am = minutesOfDay(hour12: token.hour12, minute: token.minute, pm: false)
                let pm = minutesOfDay(hour12: token.hour12, minute: token.minute, pm: true)
                if let next {
                    value = [pm, am].first { $0 <= next } ?? am
                } else {
                    value = pm   // a trailing time with nothing written: a daytime show
                }
            }
            result[index] = value
            next = value
        }
        return result
    }

    private static func label(_ minutes: Int) -> String {
        let hour = minutes / 60, minute = minutes % 60
        let h12 = hour % 12 == 0 ? 12 : hour % 12
        return String(format: "%d:%02d %@", h12, minute, hour < 12 ? "AM" : "PM")
    }

    /// Every showtime in `text`, in order.
    static func showtimes(in text: String) -> [FestivalShowtime] {
        resolved(tokens(in: text)).map {
            FestivalShowtime(hour: $0 / 60, minute: $0 % 60, label: label($0))
        }
    }

    /// Showtimes for a show described as windows ("from 11:30 a.m. to 3:15 p.m.
    /// and from 4:10 p.m. to 6:45 p.m."): one entry per window, at its start.
    static func windows(in text: String) -> [FestivalShowtime] {
        let times = resolved(tokens(in: text))
        return stride(from: 0, to: times.count - 1, by: 2).map { i in
            FestivalShowtime(hour: times[i] / 60, minute: times[i] % 60,
                            label: "\(label(times[i])) – \(label(times[i + 1]))")
        }
    }

    // MARK: - Which showtimes each show has

    /// Showtimes for a row of the entertainment list, or `[]` for rows that
    /// aren't shows (the performers of a lineup).
    static func showtimes(for row: FestivalShowRow) -> [FestivalShowtime] {
        guard !row.isPerformer else { return [] }
        return row.timesAreWindows ? windows(in: row.text) : showtimes(in: row.text)
    }

    /// Showtimes for a section whose times are written in its description: one
    /// with no rows, or one whose rows are the performers of a lineup.
    static func showtimes(for section: FestivalShowSection) -> [FestivalShowtime] {
        guard section.rows.isEmpty || section.lineup != nil, let intro = section.intro else { return [] }
        return showtimes(in: intro)
    }

    // MARK: - My Day keys

    private static let keyPrefix = "festival:"

    /// "festival:<festival id>:show:<title>|<hour>:<minute>"
    static func showKey(_ title: String, _ time: FestivalShowtime, in festival: Festival) -> String {
        "\(keyPrefix)\(festival.id):show:\(title)|\(time.id)"
    }

    /// "festival:<festival id>:booth:<booth id>"
    static func boothKey(_ booth: FestivalBooth, in festival: Festival) -> String {
        "\(keyPrefix)\(festival.id):booth:\(booth.id)"
    }

    /// The festival a My Day key belongs to. Keys saved up to version 1.0.9 name no
    /// festival ("festival:show:…", "festival:booth:…"); only the 2026 Festival of
    /// the Holidays existed then.
    static func festivalID(forKey key: String) -> String? {
        guard key.hasPrefix(keyPrefix) else { return nil }
        let rest = key.dropFirst(keyPrefix.count)
        if rest.hasPrefix("show:") || rest.hasPrefix("booth:") { return EpcotHolidays2026.festivalID }
        return rest.split(separator: ":", maxSplits: 1).first.map(String.init)
    }

    // MARK: - My Day items

    /// Today's Orlando date at the showtime.
    static func date(for time: FestivalShowtime, on day: Date = Date()) -> Date? {
        let calendar = Festival.orlando
        var parts = calendar.dateComponents([.year, .month, .day], from: day)
        parts.hour = time.hour
        parts.minute = time.minute
        return calendar.date(from: parts)
    }

    static func showItem(title: String, location: String?, detail: String?,
                         time: FestivalShowtime, in festival: Festival, on day: Date = Date()) -> MyDayItem {
        var item = MyDayItem(title: title, type: .show, land: location ?? festival.name,
                             parkId: festival.park.backendId)
        item.detail = detail
        item.scheduledTime = date(for: time, on: day)
        item.festivalKey = showKey(title, time, in: festival)
        return item
    }

    static func boothItem(_ booth: FestivalBooth, in festival: Festival) -> MyDayItem {
        var item = MyDayItem(title: booth.name, type: .food, land: booth.location ?? booth.area,
                             parkId: festival.park.backendId)
        item.detail = "\(festival.name) · \(booth.area)"
        item.festivalKey = boothKey(booth, in: festival)
        return item
    }
}
