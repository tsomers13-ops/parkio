// EpcotHolidayEntertainment.swift — EPCOT Festival of the Holidays 2026 shows.
//
// Source: the Parkio guide "EPCOT Festival of the Holidays 2026 showtimes"
// (tsomers13-ops/Parkio-Website, lib/guide.ts, slug epcot-holiday-showtimes;
// live at parkio.info/guide/epcot-holiday-showtimes). Show names, locations,
// dates and times are copied as written there, including the two notes the
// guide attaches (narrators can change; Germany's times are the November
// schedule).
//
// Shown on the festival screen above the booths and hidden with the food
// after December 30, 2026 (EpcotHolidayFestival.isActive).

import Foundation

struct HolidayShowRow: Identifiable, Hashable, Sendable {
    /// What the row is about (a date range, a pavilion, a meet-and-greet).
    let label: String
    /// The narrator, or the times, exactly as written in the guide.
    let text: String

    var id: String { label }
}

struct HolidayShowSection: Identifiable, Hashable, Sendable {
    let title: String
    /// The guide's description, with times and location where it gives them.
    let intro: String?
    /// Heading the guide puts above the rows ("Narrators by date:").
    let rowsHeading: String?
    let rows: [HolidayShowRow]
    /// A caution the guide attaches to this section.
    let note: String?
    /// Where to queue, from the Festival Passport (Candlelight Processional).
    var queueNote: String? = nil

    var id: String { title }
}

extension EpcotHolidayFestival {

    static let entertainment: [HolidayShowSection] = [
        HolidayShowSection(
            title: "Candlelight Processional",
            intro: "A retelling of the Christmas story with a celebrity narrator, massed choir, 50-piece orchestra, herald trumpets, and the Voices of Liberty. Performed nightly at 4:45 p.m., 6:30 p.m., and 8 p.m. in the America Gardens Theatre. Showtimes are slightly earlier than previous years.",
            rowsHeading: "Narrators by date:",
            rows: [
            HolidayShowRow(label: "Nov. 27-28", text: "Jordan Fisher"),
            HolidayShowRow(label: "Nov. 29-Dec. 1", text: "Gary Sinise"),
            HolidayShowRow(label: "Dec. 2-3", text: "Benjamin Bratt"),
            HolidayShowRow(label: "Dec. 4-5", text: "Whoopi Goldberg"),
            HolidayShowRow(label: "Dec. 6-7", text: "Robin Roberts"),
            HolidayShowRow(label: "Dec. 8-9", text: "Jason Kelce"),
            HolidayShowRow(label: "Dec. 10-12", text: "Neil Patrick Harris"),
            HolidayShowRow(label: "Dec. 13-14", text: "Josh Groban"),
            HolidayShowRow(label: "Dec. 15-16", text: "Lauren Daigle"),
            HolidayShowRow(label: "Dec. 17-19", text: "Ralph Macchio"),
            HolidayShowRow(label: "Dec. 20-21", text: "Henry Winkler"),
            HolidayShowRow(label: "Dec. 22-23", text: "Lacey Chabert"),
            HolidayShowRow(label: "Dec. 24-25", text: "Jodi Benson"),
            HolidayShowRow(label: "Dec. 26-27", text: "Simu Liu"),
            HolidayShowRow(label: "Dec. 28-30", text: "Eva Longoria")
            ],
            note: "Narrators can change. Check Disney's festival page the day before you go.",
            queueNote: "Dining package: enter the queue closest to Japan, no later than 15 minutes before showtime. Standby: enter the queue closest to Italy."
        ),
        HolidayShowSection(
            title: "JOYFUL!",
            intro: "A musical tribute to Christmas and Kwanzaa with gospel, R&B, and holiday songs. Daily at CommuniCore Plaza Stage from November 27 to December 30, 2026, at 2 p.m., 3:05 p.m., 4:10 p.m., and 5:10 p.m.",
            rowsHeading: nil,
            rows: [],
            note: nil
        ),
        HolidayShowSection(
            title: "Voices of Liberty as Dickens Carolers",
            intro: "Classic holiday songs from the Voices of Liberty, dressed as Dickens Carolers in traditional Victorian costumes, at 11:30 a.m., 12:15 p.m., 1 p.m., 1:45 p.m., 2:30 p.m., 3:15 p.m., and 4 p.m.",
            rowsHeading: nil,
            rows: [],
            note: nil
        ),
        HolidayShowSection(
            title: "Holiday storytellers",
            intro: nil,
            rowsHeading: "Showtimes by pavilion:",
            rows: [
            HolidayShowRow(label: "Mexico, Las Posadas Celebration (Sunday to Thursday, no shows Friday or Saturday)", text: "11:05 a.m., 12:00, 12:50, 2:35, 3:40, 5:15 p.m."),
            HolidayShowRow(label: "Norway, A Mischievous Magical Barn Santa (daily)", text: "11:40 a.m., 12:30, 1:25, 2:15, 3:10, 4:55, 5:45, 6:30 p.m."),
            HolidayShowRow(label: "China, Chinese Lion Dancer (daily through Dec 25)", text: "12:00, 1:00, 2:00, 3:00, 4:00 p.m."),
            HolidayShowRow(label: "Germany, Adventskalender", text: "12:40, 1:30, 2:35, 3:55, 5:00, 6:05 p.m."),
            HolidayShowRow(label: "Italy, La Befana (daily)", text: "11:30 a.m., 12:15, 1:00, 1:55, 3:30, 4:15, 5:00, 5:40 p.m."),
            HolidayShowRow(label: "Japan, Daruma Storyteller", text: "10:45 a.m., 11:45, 12:45, 1:35, 2:35, 4:15, 5:00, 5:50 p.m."),
            HolidayShowRow(label: "Between Morocco and France, Hanukkah Storyteller", text: "12:00, 1:00, 1:50, 2:50, 3:45, 5:05, 5:45, 6:25 p.m."),
            HolidayShowRow(label: "France, Père Noël (daily)", text: "10:00, 11:05 a.m., 12:10, 12:50, 2:20, 3:25, 4:30, 5:15 p.m."),
            HolidayShowRow(label: "United Kingdom, Father Christmas", text: "11:45 a.m., 12:30, 1:20, 2:05, 3:50, 4:45, 5:35, 6:30 p.m."),
            HolidayShowRow(label: "Canada, Canadian Holiday Voyageurs (musical performances, daily in the afternoons)", text: "3:25, 4:35, 5:35, 6:40, 7:40, 8:40 p.m.")
            ],
            note: "Germany's times are the November schedule. December times haven't been posted yet, but they're expected to be the same or similar."
        ),
        HolidayShowSection(
            title: "Meet Santa",
            intro: nil,
            rowsHeading: nil,
            rows: [
            HolidayShowRow(label: "Santa Claus in CommuniCore Hall", text: "Daily through December 24 at 10 a.m., 11:30 a.m., 1 p.m., 2:30 p.m., and 4 p.m."),
            HolidayShowRow(label: "Goofy as Santa in The Odyssey Pavilion", text: "Daily for the whole festival, through December 30, from 11:30 a.m. to 3:15 p.m. and from 4:10 p.m. to 6:45 p.m.")
            ],
            note: nil
        ),
        HolidayShowSection(
            title: "More to do at the festival",
            intro: nil,
            rowsHeading: nil,
            rows: [
            HolidayShowRow(label: "Olaf's Holiday Tradition Expedition", text: "Scavenger hunt: buy a map at select merchandise locations, redeem the finished map for a mystery keepsake, while supplies last."),
            HolidayShowRow(label: "Living with the Land: Glimmering Greenhouses", text: "Holiday light displays on the boat ride. Check the My Disney Experience app for hours."),
            HolidayShowRow(label: "Celebration Countdown presented by Citizen", text: "CommuniCore Hall, around Gingerbread Spaceship Earth."),
            HolidayShowRow(label: "Festive Fragrances presented by Scentsy", text: "Walkway between World Showcase and the Imagination! Pavilion.")
            ],
            note: nil
        )

    ]
}
