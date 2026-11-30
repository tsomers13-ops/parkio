// EpcotHolidayShowtimes.swift — turns the guide's showtime text into times
// that can go on My Day, and builds the My Day items for festival shows and
// food booths.
//
// The copied guide text is never edited. Times are read out of it:
//   • "11:05 a.m., 12:00, 12:50, 2:35, 3:40, 5:15 p.m."  (a.m./p.m. only on some)
//   • "at 4:45 p.m., 6:30 p.m., and 8 p.m. in the America Gardens Theatre"
//   • "from 11:30 a.m. to 3:15 p.m. and from 4:10 p.m. to 6:45 p.m." (windows)
// Festival items on My Day carry a `festivalKey` so they are not added twice
// and are dropped after December 30, 2026 (Orlando time).

import Foundation

struct HolidayShowtime: Identifiable, Hashable, Sendable {
    let hour: Int      // 0–23
    let minute: Int
    /// What the menu shows: "11:05 AM", or "11:30 AM – 3:15 PM" for a window.
    let label: String

    var id: String { "\(hour):\(minute)" }
}

enum EpcotHolidayShowtimes {

    static let festivalLand = "Festival of the Holidays"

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
    static func showtimes(in text: String) -> [HolidayShowtime] {
        resolved(tokens(in: text)).map {
            HolidayShowtime(hour: $0 / 60, minute: $0 % 60, label: label($0))
        }
    }

    /// Showtimes for a show described as windows ("from 11:30 a.m. to 3:15 p.m.
    /// and from 4:10 p.m. to 6:45 p.m."): one entry per window, at its start.
    static func windows(in text: String) -> [HolidayShowtime] {
        let times = resolved(tokens(in: text))
        return stride(from: 0, to: times.count - 1, by: 2).map { i in
            HolidayShowtime(hour: times[i] / 60, minute: times[i] % 60,
                            label: "\(label(times[i])) – \(label(times[i + 1]))")
        }
    }

    // MARK: - Which showtimes each show has

    /// Showtimes for a row of the entertainment list, or `[]` for rows that
    /// aren't shows (the Candlelight narrator rows).
    static func showtimes(for row: HolidayShowRow) -> [HolidayShowtime] {
        guard !EpcotHolidayFestival.isNarratorRow(row) else { return [] }
        return row.label.hasPrefix("Goofy as Santa") ? windows(in: row.text) : showtimes(in: row.text)
    }

    /// Showtimes for a section whose times are written in its description
    /// (Candlelight Processional, JOYFUL!, the Dickens Carolers).
    static func showtimes(for section: HolidayShowSection) -> [HolidayShowtime] {
        guard section.rows.isEmpty || section.title == EpcotHolidayFestival.candlelightTitle,
              let intro = section.intro
        else { return [] }
        return showtimes(in: intro)
    }

    // MARK: - My Day items

    /// Where a show is, as the guide writes it: the theatre or stage named in
    /// its description, the pavilion at the start of a storyteller's label.
    static func location(forShowTitled title: String) -> String? {
        switch title {
        case EpcotHolidayFestival.candlelightTitle:      return "America Gardens Theatre"
        case "JOYFUL!":                                  return "CommuniCore Plaza Stage"
        case "Voices of Liberty as Dickens Carolers":    return nil   // the guide gives no location
        case "Santa Claus in CommuniCore Hall":          return "CommuniCore Hall"
        case "Goofy as Santa in The Odyssey Pavilion":   return "The Odyssey Pavilion"
        default:
            // "Mexico, Las Posadas Celebration (…)" → "Mexico"
            return title.components(separatedBy: ", ").first
        }
    }

    static func showKey(_ title: String, _ time: HolidayShowtime) -> String {
        "festival:show:\(title)|\(time.id)"
    }

    static func boothKey(_ booth: HolidayFestivalBooth) -> String {
        "festival:booth:\(booth.name)"
    }

    /// Today's Orlando date at the showtime.
    static func date(for time: HolidayShowtime, on day: Date = Date()) -> Date? {
        let calendar = EpcotHolidayFestival.orlando
        var parts = calendar.dateComponents([.year, .month, .day], from: day)
        parts.hour = time.hour
        parts.minute = time.minute
        return calendar.date(from: parts)
    }

    static func showItem(title: String, location: String?, detail: String?,
                         time: HolidayShowtime, on day: Date = Date()) -> MyDayItem {
        var item = MyDayItem(title: title, type: .show, land: location ?? festivalLand, parkId: "epcot")
        item.detail = detail
        item.scheduledTime = date(for: time, on: day)
        item.festivalKey = showKey(title, time)
        return item
    }

    static func boothItem(_ booth: HolidayFestivalBooth) -> MyDayItem {
        var item = MyDayItem(title: booth.name, type: .food, land: booth.location ?? booth.area, parkId: "epcot")
        item.detail = "\(festivalLand) · \(booth.area)"
        item.festivalKey = boothKey(booth)
        return item
    }
}
