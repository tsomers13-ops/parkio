// EpcotHolidayFestival.swift — EPCOT Festival of the Holidays 2026 food and drink.
//
// Source: the Parkio guide "EPCOT Festival of the Holidays 2026 food and drink
// menu" (tsomers13-ops/Parkio-Website, lib/guide.ts, slug
// epcot-holiday-food-and-drink; live at parkio.info/guide/epcot-holiday-food-and-drink).
// Booth names, item names and prices are copied as written there. Menus and
// prices come from WDW News Today's guide and can change.
//
// This is its own list of festival booths. It is not attached to any venue in
// the dining catalog and has no ratings, so nothing here touches
// RideMasterData, DiningVenueKeys or the community-ratings service.
//
// Left out on purpose: UK Beer Cart and La Poutinerie ("No holiday items
// listed" in the guide).
//
// 21+ is set only where an item's name says alcohol, plus the items the
// product owner named (Yuletide Float, Lambrusco Cloud, Sparkling Holiday Fig
// Cocktail, Dubai-style Chocolate Liqueur Float). `.optional` means a
// non-alcoholic item that also comes spirited. Peach of Longevity, Phoenix
// Lantern and Melon Breeze are deliberately NOT marked: the guide does not say
// they contain alcohol.
//
// Everything disappears after December 30, 2026 (see `isActive`).

import Foundation

struct HolidayFestivalItem: Identifiable, Hashable, Sendable {
    enum Alcohol: Sendable { case none, always, optional }

    let name: String
    /// Price text exactly as written in the guide (e.g. "$6.29/$9.75",
    /// "$12.25 to $15.50", "$5.29 (non-alcoholic) or $14.75 (with maple whiskey)").
    let price: String
    let isDrink: Bool
    var plantBased: Bool = false
    var alcohol: Alcohol = .none
    /// Where this item is served, when a booth has more than one location.
    var servedAt: String? = nil

    var id: String { name + "|" + (servedAt ?? "") }
    var isTwentyOnePlus: Bool { alcohol == .always }
}

struct HolidayFestivalBooth: Identifiable, Hashable, Sendable {
    let area: String
    let name: String
    let location: String?
    let note: String?
    let items: [HolidayFestivalItem]

    var id: String { name }
}

enum EpcotHolidayFestival {

    /// Last day of the festival: December 30, 2026 (Orlando time).
    static let lastDay = DateComponents(year: 2026, month: 12, day: 30)

    private static var orlando: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/New_York") ?? .current
        return calendar
    }

    /// True through the end of December 30, 2026, Orlando time.
    static func isActive(on date: Date = Date()) -> Bool {
        guard let last = orlando.date(from: lastDay),
              let firstHiddenDay = orlando.date(byAdding: .day, value: 1, to: last)
        else { return false }
        return date < firstHiddenDay
    }

    /// Area headings in the order the guide lists them.
    static let areas: [String] = [
        "World Celebration", "World Discovery", "World Nature",
        "World Showcase", "Throughout the Park",
    ]

    static func booths(in area: String) -> [HolidayFestivalBooth] {
        booths.filter { $0.area == area }
    }

    static let booths: [HolidayFestivalBooth] = [
        HolidayFestivalBooth(
            area: "World Celebration", name: "Experimental Prototype Cookies of Tomorrow", location: "CommuniCore Hall",
            note: nil,
            items: [
            HolidayFestivalItem(name: "Prototype Cookie", price: "$4.99", isDrink: false),
            HolidayFestivalItem(name: "Salted Caramel Spaceship Earth Cookie", price: "$5.49", isDrink: false),
            HolidayFestivalItem(name: "Ginger-Molasses Cookie", price: "$3.79", isDrink: false),
            HolidayFestivalItem(name: "Jelly Doughnut Milkshake", price: "$5.79", isDrink: true),
            HolidayFestivalItem(name: "Hot Cocoa with whipped cream vodka", price: "$12.25", isDrink: true, alcohol: .always),
            HolidayFestivalItem(name: "Hot Cocoa (non-alcoholic)", price: "$4.19", isDrink: true)
            ]
        ),
        HolidayFestivalBooth(
            area: "World Celebration", name: "Season's Eatings", location: "CommuniCore Plaza",
            note: nil,
            items: [
            HolidayFestivalItem(name: "Reuben Croquettes", price: "$6.29", isDrink: false)
            ]
        ),
        HolidayFestivalBooth(
            area: "World Celebration", name: "Connections Café", location: nil,
            note: nil,
            items: [
            HolidayFestivalItem(name: "Wreath Matcha Mochi Doughnut", price: "$5.29", isDrink: false),
            HolidayFestivalItem(name: "Cranberry-Oatmeal Cookie", price: "$4.79", isDrink: false, plantBased: true)
            ]
        ),
        HolidayFestivalBooth(
            area: "World Celebration", name: "Connections Eatery", location: nil,
            note: nil,
            items: [
            HolidayFestivalItem(name: "Sausage Pizza", price: "$12.99", isDrink: false),
            HolidayFestivalItem(name: "Mistletoe Margarita", price: "$17", isDrink: true, alcohol: .always)
            ]
        ),
        HolidayFestivalBooth(
            area: "World Celebration", name: "Holiday Hearth Desserts", location: "The Odyssey",
            note: nil,
            items: [
            HolidayFestivalItem(name: "Apple-Caramel Crumb Cake", price: "$5.19", isDrink: false),
            HolidayFestivalItem(name: "Christmas Sugar Cookie", price: "$3.79", isDrink: false),
            HolidayFestivalItem(name: "Frozen Caramel Hot Cocoa", price: "$5.59", isDrink: true),
            HolidayFestivalItem(name: "Hot Cocoa with peppermint schnapps", price: "$12.50", isDrink: true, alcohol: .always),
            HolidayFestivalItem(name: "Hot Cocoa (non-alcoholic)", price: "$4.19", isDrink: true)
            ]
        ),
        HolidayFestivalBooth(
            area: "World Discovery", name: "Refreshment Station Hosted by Coca-Cola", location: nil,
            note: nil,
            items: [
            HolidayFestivalItem(name: "Frozen Crafted Soda with Coca-Cola", price: "$6.99", isDrink: true),
            HolidayFestivalItem(name: "Frozen Crafted Soda with Fanta Orange", price: "$6.99", isDrink: true)
            ]
        ),
        HolidayFestivalBooth(
            area: "World Nature", name: "Sunshine Seasons", location: nil,
            note: nil,
            items: [
            HolidayFestivalItem(name: "Mickey-shaped Caramel-Gingerbread Macaron", price: "$4.79", isDrink: false),
            HolidayFestivalItem(name: "Snickerdoodle Milkshake", price: "$10.99", isDrink: true)
            ]
        ),
        HolidayFestivalBooth(
            area: "World Showcase", name: "Chestnuts & Good Cheer Holiday Kitchen", location: "near Disney Traders",
            note: nil,
            items: [
            HolidayFestivalItem(name: "Fire-roasted Chestnuts", price: "$6.49", isDrink: false),
            HolidayFestivalItem(name: "Eggnog with Fireball or Skrewball", price: "$12.25", isDrink: true, alcohol: .always),
            HolidayFestivalItem(name: "Eggnog (non-alcoholic)", price: "$4.19", isDrink: true)
            ]
        ),
        HolidayFestivalBooth(
            area: "World Showcase", name: "Las Posadas Holiday Kitchen", location: "Mexico",
            note: nil,
            items: [
            HolidayFestivalItem(name: "Empanada de Carnitas", price: "$8.50", isDrink: false),
            HolidayFestivalItem(name: "Taco Nochebuena", price: "$8.75", isDrink: false),
            HolidayFestivalItem(name: "Dulce de Leche-filled Churro", price: "$6.75", isDrink: false),
            HolidayFestivalItem(name: "Churro-Horchata Margarita", price: "$14", isDrink: true, alcohol: .always),
            HolidayFestivalItem(name: "Festive Margarita", price: "$13.50", isDrink: true, alcohol: .always)
            ]
        ),
        HolidayFestivalBooth(
            area: "World Showcase", name: "Norway Cart", location: nil,
            note: nil,
            items: [
            HolidayFestivalItem(name: "Salted Chai Bolle", price: "$5.49", isDrink: false)
            ]
        ),
        HolidayFestivalBooth(
            area: "World Showcase", name: "Shanghai Holiday Kitchen", location: "China",
            note: nil,
            items: [
            HolidayFestivalItem(name: "Beef Noodle Soup Bowl", price: "$9.75", isDrink: false),
            HolidayFestivalItem(name: "BBQ Char Siu Pork Fried Rice", price: "$9.50", isDrink: false),
            HolidayFestivalItem(name: "Vegetable Spring Rolls", price: "$6.25", isDrink: false),
            HolidayFestivalItem(name: "Taro Bubble Milk Tea", price: "$8.75", isDrink: true),
            HolidayFestivalItem(name: "Peach of Longevity", price: "$14.75", isDrink: true),
            HolidayFestivalItem(name: "Phoenix Lantern", price: "$14.75", isDrink: true),
            HolidayFestivalItem(name: "Lychee Martini", price: "$14.50", isDrink: true, alcohol: .always)
            ]
        ),
        HolidayFestivalBooth(
            area: "World Showcase", name: "Refreshment Outpost Hosted by Coca-Cola", location: "Outpost",
            note: nil,
            items: [
            HolidayFestivalItem(name: "Spiced Shrimp Stew", price: "$7.19", isDrink: false),
            HolidayFestivalItem(name: "DOLE Whip Raspberry", price: "$6.29", isDrink: false),
            HolidayFestivalItem(name: "Raspberry Sleigh sundae for Annual Passholders", price: "$7.99", isDrink: false)
            ]
        ),
        HolidayFestivalBooth(
            area: "World Showcase", name: "Bavaria", location: "Germany",
            note: nil,
            items: [
            HolidayFestivalItem(name: "Pork Schnitzel", price: "$6.99", isDrink: false),
            HolidayFestivalItem(name: "Cheese Fondue", price: "$8.79", isDrink: false),
            HolidayFestivalItem(name: "Hazelnut Linzer Cookie", price: "$3.99", isDrink: false),
            HolidayFestivalItem(name: "Possmann Pure Hard Cider", price: "$6.29/$9.75", isDrink: true, alcohol: .always),
            HolidayFestivalItem(name: "Weihenstephaner Kristallweissbier", price: "$6.29/$9.75", isDrink: true, alcohol: .always),
            HolidayFestivalItem(name: "Regional Riesling", price: "$9", isDrink: true, alcohol: .always),
            HolidayFestivalItem(name: "Glühwein", price: "$9.75", isDrink: true, alcohol: .always)
            ]
        ),
        HolidayFestivalBooth(
            area: "World Showcase", name: "Tuscany Holiday Kitchen", location: "Italy",
            note: nil,
            items: [
            HolidayFestivalItem(name: "Carbonara", price: "$8.75", isDrink: false),
            HolidayFestivalItem(name: "Croquette di Patate", price: "$7.50", isDrink: false),
            HolidayFestivalItem(name: "Biscotto all'Arancia e Pistacchio", price: "$5", isDrink: false),
            HolidayFestivalItem(name: "Saracco Moscato d'Asti", price: "$13", isDrink: true, alcohol: .always),
            HolidayFestivalItem(name: "Lambrusco Cloud", price: "$16", isDrink: true, alcohol: .always),
            HolidayFestivalItem(name: "Italian-inspired Blood Orange Margarita", price: "$15", isDrink: true, alcohol: .always),
            HolidayFestivalItem(name: "Italian White Sangria", price: "$14", isDrink: true, alcohol: .always)
            ]
        ),
        HolidayFestivalBooth(
            area: "World Showcase", name: "Regal Eagle Smokehouse", location: "The American Adventure",
            note: nil,
            items: [
            HolidayFestivalItem(name: "Chocolate-covered Cherry Shake", price: "$6.79", isDrink: true)
            ]
        ),
        HolidayFestivalBooth(
            area: "World Showcase", name: "Block and Hans", location: "The American Adventure",
            note: nil,
            items: [
            HolidayFestivalItem(name: "Frozen Merry Punch (non-alcoholic)", price: "$6.29", isDrink: true),
            HolidayFestivalItem(name: "Frozen Merry Punch with Ole Smoky Blackberry Moonshine", price: "$18", isDrink: true, alcohol: .always)
            ]
        ),
        HolidayFestivalBooth(
            area: "World Showcase", name: "American Holiday Table", location: "The American Adventure",
            note: nil,
            items: [
            HolidayFestivalItem(name: "Carved Roasted Ham", price: "$7.29", isDrink: false),
            HolidayFestivalItem(name: "Slow-roasted Turkey", price: "$6.99", isDrink: false),
            HolidayFestivalItem(name: "Chocolate Cookie", price: "$3.99", isDrink: false)
            ]
        ),
        HolidayFestivalBooth(
            area: "World Showcase", name: "Funnel Cake", location: "The American Adventure",
            note: nil,
            items: [
            HolidayFestivalItem(name: "Hot Cocoa Funnel Cake", price: "$12.50", isDrink: false)
            ]
        ),
        HolidayFestivalBooth(
            area: "World Showcase", name: "Shi Wasu Holiday Kitchen", location: "Japan",
            note: nil,
            items: [
            HolidayFestivalItem(name: "Miso Ramen", price: "$8.50", isDrink: false),
            HolidayFestivalItem(name: "Strawberry-Chocolate Bun", price: "$8", isDrink: false),
            HolidayFestivalItem(name: "Sushi Tree Roll", price: "$7.75", isDrink: false),
            HolidayFestivalItem(name: "Toshikoshi Soba", price: "$8.50", isDrink: false),
            HolidayFestivalItem(name: "Chocolate Nigori Sake", price: "$14.50", isDrink: true, alcohol: .always),
            HolidayFestivalItem(name: "Yuzu Refresher", price: "$7", isDrink: true),
            HolidayFestivalItem(name: "Japanese Punch", price: "$8.25", isDrink: true)
            ]
        ),
        HolidayFestivalBooth(
            area: "World Showcase", name: "Tangierine Café: Flavors of the Medina", location: "Morocco",
            note: nil,
            items: [
            HolidayFestivalItem(name: "Chorba", price: "$6.79", isDrink: false),
            HolidayFestivalItem(name: "Spiced Flank Steak Hummus Bowl", price: "$7.29", isDrink: false),
            HolidayFestivalItem(name: "Chermoula Chicken Hummus Bowl", price: "$6.79", isDrink: false),
            HolidayFestivalItem(name: "Ras el Hanout Cauliflower Bowl", price: "$6.49", isDrink: false),
            HolidayFestivalItem(name: "Sparkling Holiday Fig Cocktail", price: "$11.75", isDrink: true, alcohol: .always)
            ]
        ),
        HolidayFestivalBooth(
            area: "World Showcase", name: "L'Chaim! Holiday Kitchen", location: "between France and Morocco",
            note: nil,
            items: [
            HolidayFestivalItem(name: "Brisket Nosh", price: "$7.79", isDrink: false),
            HolidayFestivalItem(name: "Smoked Salmon Potato Latke", price: "$6.49", isDrink: false),
            HolidayFestivalItem(name: "Potato Latkes", price: "$4.99", isDrink: false),
            HolidayFestivalItem(name: "Mickey-shaped Almond Black and White Cookie", price: "$4.29", isDrink: false),
            HolidayFestivalItem(name: "Raspberry-Walnut Rugelach", price: "$4.29", isDrink: false),
            HolidayFestivalItem(name: "Frozen New York Whiskey Sour", price: "$12.75", isDrink: true, alcohol: .always)
            ]
        ),
        HolidayFestivalBooth(
            area: "World Showcase", name: "Le Marché de Noël Holiday Kitchen", location: "France",
            note: nil,
            items: [
            HolidayFestivalItem(name: "Poulet Truffe", price: "$9.95", isDrink: false),
            HolidayFestivalItem(name: "Salmon Burger", price: "$9.95", isDrink: false),
            HolidayFestivalItem(name: "Macaron de Noël aux Épices", price: "$9.50", isDrink: false),
            HolidayFestivalItem(name: "Frozen Hot Chocolate Martini", price: "$14.75", isDrink: true, alcohol: .always),
            HolidayFestivalItem(name: "Vin Chaud", price: "$9.95", isDrink: true, alcohol: .always)
            ]
        ),
        HolidayFestivalBooth(
            area: "World Showcase", name: "Yukon Holiday Kitchen", location: "Canada",
            note: nil,
            items: [
            HolidayFestivalItem(name: "Seared Salmon", price: "$7.79", isDrink: false),
            HolidayFestivalItem(name: "Beef Bourguignon", price: "$7.99", isDrink: false),
            HolidayFestivalItem(name: "Maple Leaf Shortbread Cookie", price: "$4.29", isDrink: false),
            HolidayFestivalItem(name: "Frozen Joffrey's Coffee", price: "$5.29 (non-alcoholic) or $14.75 (with maple whiskey)", isDrink: true, alcohol: .optional),
            HolidayFestivalItem(name: "81Bay Peanut Butter Banana Porter", price: "$6.25/$9.75", isDrink: true, alcohol: .always),
            HolidayFestivalItem(name: "Playalinda Maple Cookie Blondie Ale", price: "$6.25/$9.75", isDrink: true, alcohol: .always),
            HolidayFestivalItem(name: "Collective Arts Stranger Than Chocolate & Orange Stout", price: "$6.25/$9.75", isDrink: true, alcohol: .always),
            HolidayFestivalItem(name: "Beer Flight", price: "$13.50", isDrink: true, alcohol: .always),
            HolidayFestivalItem(name: "Regional Icewine", price: "$17.50", isDrink: true, alcohol: .always),
            HolidayFestivalItem(name: "Regional Red Wine", price: "$9.50", isDrink: true, alcohol: .always)
            ]
        ),
        HolidayFestivalBooth(
            area: "World Showcase", name: "Holiday Sweets & Treats", location: "near Port of Entry",
            note: nil,
            items: [
            HolidayFestivalItem(name: "Chocolate-Peppermint Shake", price: "$12.50 (with whipped cream vodka) or $5.29 (non-alcoholic)", isDrink: true, alcohol: .optional),
            HolidayFestivalItem(name: "Hot Cocoa with Baileys, Buffalo Trace Bourbon Cream, or Skrewball", price: "$12.25 to $15.50", isDrink: true, alcohol: .always),
            HolidayFestivalItem(name: "Festive Flight (three non-alcoholic hot cocoas)", price: "$6.79", isDrink: true),
            HolidayFestivalItem(name: "Hot Cocoa (non-alcoholic)", price: "$4.19", isDrink: true)
            ]
        ),
        HolidayFestivalBooth(
            area: "World Showcase", name: "Swirled Showcase", location: "walkway between World Showcase and Imagination!",
            note: nil,
            items: [
            HolidayFestivalItem(name: "Liquid Nitrogen Eggnog Cheesecake Mousse", price: "$5.79", isDrink: false),
            HolidayFestivalItem(name: "Dubai-style Chocolate Liqueur Float", price: "$13.50", isDrink: true, alcohol: .always),
            HolidayFestivalItem(name: "Yuletide Float", price: "$12.75", isDrink: true, alcohol: .always)
            ]
        ),
        HolidayFestivalBooth(
            area: "World Showcase", name: "Mele Kalikimaka Holiday Kitchen", location: "same walkway",
            note: nil,
            items: [
            HolidayFestivalItem(name: "Lomilomi Salmon", price: "$6.79", isDrink: false),
            HolidayFestivalItem(name: "Kālua Pork", price: "$6.29", isDrink: false),
            HolidayFestivalItem(name: "Coffee-Mocha Cookie", price: "$3.99", isDrink: false),
            HolidayFestivalItem(name: "Melon Breeze", price: "$14.25", isDrink: true)
            ]
        ),
        HolidayFestivalBooth(
            area: "World Showcase", name: "Diwali Holiday Kitchen", location: "same walkway",
            note: nil,
            items: [
            HolidayFestivalItem(name: "Pani Puri", price: "$5.99", isDrink: false),
            HolidayFestivalItem(name: "Chicken Biryani", price: "$6.49", isDrink: false),
            HolidayFestivalItem(name: "Mango Mousse Cup", price: "$4.99", isDrink: false),
            HolidayFestivalItem(name: "Thandai Milkshake", price: "$5.49", isDrink: true)
            ]
        ),
        HolidayFestivalBooth(
            area: "World Showcase", name: "Nochebuena Cocina", location: "same walkway",
            note: nil,
            items: [
            HolidayFestivalItem(name: "Rotisserie Lechón", price: "$6.79", isDrink: false),
            HolidayFestivalItem(name: "Plancha-seared Corvina", price: "$7.49", isDrink: false),
            HolidayFestivalItem(name: "Bauducco Chocottone", price: "$5.49", isDrink: false),
            HolidayFestivalItem(name: "Pan de Jamón", price: "$6.19", isDrink: false),
            HolidayFestivalItem(name: "Ponche Navideño", price: "$4.29", isDrink: true)
            ]
        ),
        HolidayFestivalBooth(
            area: "Throughout the Park", name: "Joffrey's Coffee & Tea Company", location: nil,
            note: "Joffrey's Coffee & Tea Company has a different latte at each of three locations. Each latte is $7.49 non-alcoholic or $15.99 with Baileys, hot or iced.",
            items: [
            HolidayFestivalItem(name: "Mallow Drop Latte", price: "$7.49 non-alcoholic or $15.99 with Baileys, hot or iced", isDrink: true, alcohol: .optional, servedAt: "The American Adventure"),
            HolidayFestivalItem(name: "Sugar Sleigh Bells Latte", price: "$7.49 non-alcoholic or $15.99 with Baileys, hot or iced", isDrink: true, alcohol: .optional, servedAt: "World Discovery"),
            HolidayFestivalItem(name: "Candy Cane Latte", price: "$7.49 non-alcoholic or $15.99 with Baileys, hot or iced", isDrink: true, alcohol: .optional, servedAt: "Near Disney Traders")
            ]
        )
    ]
}
