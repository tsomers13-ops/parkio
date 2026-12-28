// SampleFestival.swift — a complete festival to build and test the festival screens with
// when no real one is on. DEBUG only: none of this is in the App Store app.
//
// It is the 2026 Festival of the Holidays as the app last showed it: the retired menu
// (EpcotHolidays2026Menu.swift) plus its shows, narrators, map numbers and pins, which now
// live only here. It has every kind of thing a festival can have, so the unit and UI tests
// cover the screens all year.
//
// To look at it on a phone or simulator, add `-parkio-sample-festival` to the scheme's Run
// arguments (Product ▸ Scheme ▸ Edit Scheme ▸ Run ▸ Arguments). It is then on today.
//
// Show names, locations, dates and times are as the Parkio guide wrote them (parkio.info,
// slug epcot-holiday-showtimes). Pins marked `exact: false` are estimates from the 2026
// festival map board; do not reuse them for a real festival.

#if DEBUG
import Foundation

extension Festival {

    static let sample: Festival = {
        var festival = Festival.epcotHolidays2026
        festival.isRetired = false
        festival.menuNote = "Menus and prices are from WDW News Today's guide to all food and beverages at the 2026 EPCOT Festival of the Holidays, and can change. Where an item has two prices, they are small/large for beer and cider; otherwise non-alcoholic/spirited."
        festival.entertainment = sampleShows
        festival.showSpots = sampleSpots
        festival.boothPlacements = sampleBoothPlacements
        festival.showPlacements = sampleShowPlacements
        return festival
    }()

    /// The same festival with its dates moved so that it is on: from a week before `date`
    /// to a week after it. The dates inside its shows are not moved.
    func running(around date: Date) -> Festival {
        func day(_ offset: Int) -> FestivalDay {
            FestivalDay(orlandoDayOf: Festival.orlando.date(byAdding: .day, value: offset, to: date) ?? date)
        }
        var festival = self
        festival.firstDay = day(-7)
        festival.lastDay = day(7)
        return festival
    }

    private static func dates2026(_ month: Int, _ day: Int, _ lastMonth: Int, _ lastDay: Int) -> FestivalDates {
        FestivalDates(FestivalDay(2026, month, day), FestivalDay(2026, lastMonth, lastDay))
    }

    // MARK: Shows

    private static let sampleShows: [FestivalShowSection] = [
        FestivalShowSection(
            title: "Candlelight Processional",
            intro: "A retelling of the Christmas story with a celebrity narrator, massed choir, 50-piece orchestra, herald trumpets, and the Voices of Liberty. Performed nightly at 4:45 p.m., 6:30 p.m., and 8 p.m. in the America Gardens Theatre. Showtimes are slightly earlier than previous years.",
            rowsHeading: "Narrators by date:",
            rows: [
            FestivalShowRow(label: "Nov. 27-28", text: "Jordan Fisher", dates: dates2026(11, 27, 11, 28), isPerformer: true),
            FestivalShowRow(label: "Nov. 29-Dec. 1", text: "Gary Sinise", dates: dates2026(11, 29, 12, 1), isPerformer: true),
            FestivalShowRow(label: "Dec. 2-3", text: "Benjamin Bratt", dates: dates2026(12, 2, 12, 3), isPerformer: true),
            FestivalShowRow(label: "Dec. 4-5", text: "Whoopi Goldberg", dates: dates2026(12, 4, 12, 5), isPerformer: true),
            FestivalShowRow(label: "Dec. 6-7", text: "Robin Roberts", dates: dates2026(12, 6, 12, 7), isPerformer: true),
            FestivalShowRow(label: "Dec. 8-9", text: "Jason Kelce", dates: dates2026(12, 8, 12, 9), isPerformer: true),
            FestivalShowRow(label: "Dec. 10-12", text: "Neil Patrick Harris", dates: dates2026(12, 10, 12, 12), isPerformer: true),
            FestivalShowRow(label: "Dec. 13-14", text: "Josh Groban", dates: dates2026(12, 13, 12, 14), isPerformer: true),
            FestivalShowRow(label: "Dec. 15-16", text: "Lauren Daigle", dates: dates2026(12, 15, 12, 16), isPerformer: true),
            FestivalShowRow(label: "Dec. 17-19", text: "Ralph Macchio", dates: dates2026(12, 17, 12, 19), isPerformer: true),
            FestivalShowRow(label: "Dec. 20-21", text: "Henry Winkler", dates: dates2026(12, 20, 12, 21), isPerformer: true),
            FestivalShowRow(label: "Dec. 22-23", text: "Lacey Chabert", dates: dates2026(12, 22, 12, 23), isPerformer: true),
            FestivalShowRow(label: "Dec. 24-25", text: "Jodi Benson", dates: dates2026(12, 24, 12, 25), isPerformer: true),
            FestivalShowRow(label: "Dec. 26-27", text: "Simu Liu", dates: dates2026(12, 26, 12, 27), isPerformer: true),
            FestivalShowRow(label: "Dec. 28-30", text: "Eva Longoria", dates: dates2026(12, 28, 12, 30), isPerformer: true)
            ],
            note: "Narrators can change. Check Disney's festival page the day before you go.",
            queueNote: "Dining package: enter the queue closest to Japan, no later than 15 minutes before showtime. Standby: enter the queue closest to Italy.",
            lineup: FestivalLineup(tonightLabel: "Tonight's narrator", homeLabel: "Tonight's Candlelight narrator", detailLabel: "Narrator"),
            location: "America Gardens Theatre",
            liveName: "Candlelight Processional at EPCOT International Festival of the Holidays"
        ),
        FestivalShowSection(
            title: "JOYFUL!",
            intro: "A musical tribute to Christmas and Kwanzaa with gospel, R&B, and holiday songs. Daily at CommuniCore Plaza Stage from November 27 to December 30, 2026, at 2 p.m., 3:05 p.m., 4:10 p.m., and 5:10 p.m.",
            rowsHeading: nil,
            rows: [],
            note: nil,
            location: "CommuniCore Plaza Stage",
            liveName: "JOYFUL! A Celebration of the Season"
        ),
        FestivalShowSection(
            title: "Voices of Liberty as Dickens Carolers",
            intro: "Classic holiday songs from the Voices of Liberty, dressed as Dickens Carolers in traditional Victorian costumes, at 11:30 a.m., 12:15 p.m., 1 p.m., 1:45 p.m., 2:30 p.m., 3:15 p.m., and 4 p.m.",
            rowsHeading: nil,
            rows: [],
            note: nil,
            liveName: "Voices of Liberty - Voices of the Season"
        ),
        FestivalShowSection(
            title: "Holiday storytellers",
            intro: nil,
            rowsHeading: "Showtimes by pavilion:",
            rows: [
            FestivalShowRow(label: "Mexico, Las Posadas Celebration (Sunday to Thursday, no shows Friday or Saturday)", text: "11:05 a.m., 12:00, 12:50, 2:35, 3:40, 5:15 p.m.", location: "Mexico",
                            liveName: "Mexico Pavilion – Las Posadas Celebration"),
            FestivalShowRow(label: "Norway, A Mischievous Magical Barn Santa (daily)", text: "11:40 a.m., 12:30, 1:25, 2:15, 3:10, 4:55, 5:45, 6:30 p.m.", location: "Norway",
                            liveName: "Norway Pavilion – A Mischievous Magical Barn Santa"),
            FestivalShowRow(label: "China, Chinese Lion Dancer (daily through Dec 25)", text: "12:00, 1:00, 2:00, 3:00, 4:00 p.m.", dates: dates2026(11, 27, 12, 25), location: "China",
                            liveName: "China Pavilion – Chinese Lion Dancer"),
            FestivalShowRow(label: "Germany, Adventskalender", text: "12:40, 1:30, 2:35, 3:55, 5:00, 6:05 p.m.", location: "Germany"),
            FestivalShowRow(label: "Italy, La Befana (daily)", text: "11:30 a.m., 12:15, 1:00, 1:55, 3:30, 4:15, 5:00, 5:40 p.m.", location: "Italy",
                            liveName: "Italy Pavilion – La Befana"),
            FestivalShowRow(label: "Japan, Daruma Storyteller", text: "10:45 a.m., 11:45, 12:45, 1:35, 2:35, 4:15, 5:00, 5:50 p.m.", location: "Japan",
                            liveName: "Japan Pavilion – Daruma Storyteller"),
            FestivalShowRow(label: "Between Morocco and France, Hanukkah Storyteller", text: "12:00, 1:00, 1:50, 2:50, 3:45, 5:05, 5:45, 6:25 p.m.", location: "Between Morocco and France",
                            liveName: "Between Morocco & France Pavilions – Hanukkah Storyteller"),
            FestivalShowRow(label: "France, Père Noël (daily)", text: "10:00, 11:05 a.m., 12:10, 12:50, 2:20, 3:25, 4:30, 5:15 p.m.", location: "France",
                            liveName: "France Pavilion – Père Noël"),
            FestivalShowRow(label: "United Kingdom, Father Christmas", text: "11:45 a.m., 12:30, 1:20, 2:05, 3:50, 4:45, 5:35, 6:30 p.m.", location: "United Kingdom",
                            liveName: "United Kingdom Pavilion – Father Christmas"),
            FestivalShowRow(label: "Canada, Canadian Holiday Voyageurs (musical performances, daily in the afternoons)", text: "3:25, 4:35, 5:35, 6:40, 7:40, 8:40 p.m.", location: "Canada",
                            liveName: "Canada Pavilion – Canadian Holiday Voyageurs")
            ],
            note: "Germany's times are the November schedule. December times haven't been posted yet, but they're expected to be the same or similar."
        ),
        FestivalShowSection(
            title: "Meet Santa",
            intro: nil,
            rowsHeading: nil,
            rows: [
            FestivalShowRow(label: "Santa Claus in CommuniCore Hall", text: "Daily through December 24 at 10 a.m., 11:30 a.m., 1 p.m., 2:30 p.m., and 4 p.m.", dates: dates2026(11, 27, 12, 24), location: "CommuniCore Hall",
                            liveName: "See Santa Claus in Communicore Hall"),
            FestivalShowRow(label: "Goofy as Santa in The Odyssey Pavilion", text: "Daily for the whole festival, through December 30, from 11:30 a.m. to 3:15 p.m. and from 4:10 p.m. to 6:45 p.m.", timesAreWindows: true, location: "The Odyssey Pavilion")
            ],
            note: nil
        ),
        FestivalShowSection(
            title: "More to do at the festival",
            intro: nil,
            rowsHeading: nil,
            rows: [
            FestivalShowRow(label: "Olaf's Holiday Tradition Expedition", text: "Scavenger hunt: buy a map at select merchandise locations, redeem the finished map for a mystery keepsake, while supplies last."),
            FestivalShowRow(label: "Living with the Land: Glimmering Greenhouses", text: "Holiday light displays on the boat ride. Check the My Disney Experience app for hours."),
            FestivalShowRow(label: "Celebration Countdown presented by Citizen", text: "CommuniCore Hall, around Gingerbread Spaceship Earth."),
            FestivalShowRow(label: "Festive Fragrances presented by Scentsy", text: "Walkway between World Showcase and the Imagination! Pavilion.")
            ],
            note: nil
        )

    ]

    // MARK: Map

    private static let sampleSpots: [FestivalShowSpot] = [
        FestivalShowSpot(letter: "A", name: "Goofy as Santa Greeting", location: "The Odyssey",
                         source: .row(labelPrefix: "Goofy as Santa")),
        FestivalShowSpot(letter: "B", name: "Las Posadas Celebration", location: "Mexico",
                         source: .row(labelPrefix: "Mexico")),
        FestivalShowSpot(letter: "C", name: "A Mischievous, Magical Barn Santa", location: "Norway",
                         source: .row(labelPrefix: "Norway")),
        FestivalShowSpot(letter: "D", name: "Chinese Lion Dancer/Si-Zhu Trio", location: "China",
                         source: .row(labelPrefix: "China")),
        FestivalShowSpot(letter: "E", name: "Micha's Adventskalender Puppetry", location: "Germany",
                         source: .row(labelPrefix: "Germany")),
        FestivalShowSpot(letter: "F", name: "La Befana", location: "Italy",
                         source: .row(labelPrefix: "Italy")),
        FestivalShowSpot(letter: "G", name: "Candlelight Processional", location: "America Gardens Theatre",
                         source: .section(title: "Candlelight Processional")),
        FestivalShowSpot(letter: "H", name: "Daruma Storyteller", location: "Japan",
                         source: .row(labelPrefix: "Japan")),
        FestivalShowSpot(letter: "I", name: "Hanukkah Storyteller", location: "between Morocco and France",
                         source: .row(labelPrefix: "Between Morocco and France")),
        FestivalShowSpot(letter: "J", name: "Père Noël", location: "France",
                         source: .row(labelPrefix: "France")),
        FestivalShowSpot(letter: "K", name: "Father Christmas", location: "United Kingdom",
                         source: .row(labelPrefix: "United Kingdom")),
        FestivalShowSpot(letter: "L", name: "Canadian Holiday Voyageurs", location: "Canada",
                         source: .row(labelPrefix: "Canada")),
        FestivalShowSpot(letter: "M", name: "JOYFUL! A Celebration of the Season", location: "CommuniCore Plaza Stage",
                         source: .section(title: "JOYFUL!")),
        FestivalShowSpot(letter: "N", name: "Santa Claus Greeting", location: "CommuniCore Hall",
                         source: .row(labelPrefix: "Santa Claus"))
    ]

    /// Anchors used more than once.
    private static let entrance = ["La Poutinerie", "San Angel Inn Restaurante"]       // World Showcase entrance plaza
    private static let communiCore = ["GEO-82", "Guest Relations — World Celebration"]  // CommuniCore Hall / Plaza

    private static let sampleBoothPlacements: [String: FestivalPlacement] = [
        // 1 … 3: World Discovery, The Odyssey, World Showcase entrance (Mexico side)
        "refreshment-station-hosted-by-coca-cola": FestivalPlacement(anchors: ["Mission: SPACE Cargo Bay"], north: 30),
        "holiday-hearth-desserts":                 FestivalPlacement(anchors: ["First Aid — Odyssey Center"]),
        "chestnuts-and-good-cheer-holiday-kitchen": FestivalPlacement(anchors: entrance, lerp: 0.5, east: 40),
        // 4 … 15: around World Showcase, Mexico clockwise to Canada
        "las-posadas-holiday-kitchen":             FestivalPlacement(anchors: ["San Angel Inn Restaurante"], north: 6, east: 14),
        "shanghai-holiday-kitchen":                FestivalPlacement(anchors: ["Nine Dragons Restaurant"], east: 14),
        "refreshment-outpost-hosted-by-coca-cola": FestivalPlacement(anchors: ["Refreshment Outpost"], exact: true),
        "bavaria-holiday-kitchen":                 FestivalPlacement(anchors: ["Biergarten Restaurant"], north: 28, east: 6),
        "tuscany-holiday-kitchen":                 FestivalPlacement(anchors: ["Tutto Italia Ristorante"]),
        "american-holiday-table":                  FestivalPlacement(anchors: ["The American Adventure"], north: 14),
        "funnel-cake":                             FestivalPlacement(anchors: ["The American Adventure"], north: 14, east: -34),   // toward Japan
        "shi-wasu-holiday-kitchen":                FestivalPlacement(anchors: ["Katsura Grill"], north: 14),
        "tangierine-cafe-flavors-of-the-medina":   FestivalPlacement(anchors: ["Tangierine Café: Flavors of the Medina"], exact: true),
        "lchaim-holiday-kitchen":                  FestivalPlacement(anchors: ["Tangierine Café: Flavors of the Medina", "Chefs de France"], lerp: 0.5),   // between Morocco and France
        "le-marche-de-noel-holiday-kitchen":       FestivalPlacement(anchors: ["Chefs de France"], north: 10, east: -4),
        "yukon-holiday-kitchen":                   FestivalPlacement(anchors: ["Le Cellier Steakhouse"], north: 12),
        // 16 … 18: World Showcase entrance, Canada side
        "swirled-showcase":                        FestivalPlacement(anchors: entrance, lerp: 0.5, east: -20),
        "mele-kalikimaka-holiday-kitchen":         FestivalPlacement(anchors: entrance, lerp: 0.5, east: -50),
        "holiday-sweets-and-treats":               FestivalPlacement(anchors: entrance, lerp: 0.5, east: -80),
        // 19, 20: down the walkway toward Imagination!
        "diwali-holiday-kitchen":                  FestivalPlacement(anchors: ["La Poutinerie", "Journey Into Imagination With Figment"], lerp: 0.40),
        "nochebuena-cocina":                       FestivalPlacement(anchors: ["La Poutinerie", "Journey Into Imagination With Figment"], lerp: 0.70),
        // 21, 22: CommuniCore
        "seasons-eatings":                         FestivalPlacement(anchors: communiCore, lerp: 0.5, north: 20),
        "experimental-prototype-cookies-of-tomorrow": FestivalPlacement(anchors: ["Guest Relations — World Celebration"], north: -10),
        // Booths the board doesn't number
        "connections-cafe":                        FestivalPlacement(anchors: ["Connections Eatery"], east: 30),
        "connections-eatery":                      FestivalPlacement(anchors: ["Connections Eatery"], exact: true),
        "sunshine-seasons":                        FestivalPlacement(anchors: ["Sunshine Seasons"], exact: true),
        "norway-cart":                             FestivalPlacement(anchors: ["Akershus Royal Banquet Hall"], north: -12, east: -24),
        "sommerfest":                              FestivalPlacement(anchors: ["Sommerfest"], exact: true),
        "regal-eagle-smokehouse":                  FestivalPlacement(anchors: ["Regal Eagle Smokehouse: Craft Drafts & Barbecue"], exact: true),
        "block-and-hans":                          FestivalPlacement(anchors: ["Block & Hans"], exact: true),
        "uk-beer-cart":                            FestivalPlacement(anchors: ["UK Beer Cart"], exact: true),
        "la-poutinerie-hosted-by-air-canada":      FestivalPlacement(anchors: ["La Poutinerie"], exact: true),
        "joffreys-coffee-and-tea-company":         FestivalPlacement(anchors: entrance, lerp: 0.5, north: -30, east: -5),   // four locations; one pin at the entrance
    ]

    private static let sampleShowPlacements: [String: FestivalPlacement] = [
        "A": FestivalPlacement(anchors: ["First Aid — Odyssey Center"], east: 34),                       // Goofy, The Odyssey
        "B": FestivalPlacement(anchors: ["San Angel Inn Restaurante"], north: -14, east: -18),           // Mexico
        "C": FestivalPlacement(anchors: ["Akershus Royal Banquet Hall"], north: 20, east: -24),                // Norway
        "D": FestivalPlacement(anchors: ["Nine Dragons Restaurant"], east: -24),                         // China
        "E": FestivalPlacement(anchors: ["Biergarten Restaurant"], north: 8, east: -34),                // Germany
        "F": FestivalPlacement(anchors: ["Tutto Italia Ristorante"], north: 34),                         // Italy
        "G": FestivalPlacement(anchors: ["The American Adventure"], north: 42),                          // America Gardens Theatre
        "H": FestivalPlacement(anchors: ["Takumi-Tei"], north: 22),                                      // Japan
        "I": FestivalPlacement(anchors: ["Tangierine Café: Flavors of the Medina", "Chefs de France"], lerp: 0.5, north: 20, east: 36),
        "J": FestivalPlacement(anchors: ["Chefs de France"], north: -8, east: 32),                       // France
        "K": FestivalPlacement(anchors: ["Rose & Crown Pub"], east: 40),                                 // United Kingdom
        "L": FestivalPlacement(anchors: ["Le Cellier Steakhouse"], north: -18, east: 18),                // Canada
        "M": FestivalPlacement(anchors: communiCore, lerp: 0.5, north: -8, east: -20),                   // CommuniCore Plaza Stage
        "N": FestivalPlacement(anchors: ["Guest Relations — World Celebration"], east: 36),              // CommuniCore Hall
    ]
}
#endif
