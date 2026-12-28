// FestivalMenu.swift — a festival's booths and what they sell.
//
// Every item and booth has an explicit stable `id`, so the same item name at two booths
// never collides and a guest's saved Wished / Tasted / Favorite state, notes and photos
// survive a change to the menu.
//
// These are not venues in the dining catalog: nothing here touches RideMasterData or
// DiningVenueKeys.

import Foundation

struct FestivalItem: Identifiable, Hashable, Sendable {
    enum Alcohol: Sendable { case none, always, optional }

    /// Stable id from the menu data; the key saved tracker state lives under.
    let id: String
    let name: String
    /// Price text exactly as written ("$6.25/$9.75" is 6 oz / 12 oz).
    let price: String
    let isDrink: Bool
    var plantBased: Bool = false
    /// Counts toward the festival's food trail (`Festival.trail`).
    var onTrail: Bool = false
    var alcohol: Alcohol = .none
    /// Where this item is served, when a booth has more than one location.
    var servedAt: String? = nil
    /// One short description of the dish (what is in it), shown under its name.
    var description: String? = nil
    /// The id the app computed for this item before the full menus
    /// ("name|servedAt"); nil for items that are new.
    var legacyID: String? = nil

    var isTwentyOnePlus: Bool { alcohol == .always }
}

struct FestivalBooth: Identifiable, Hashable, Sendable {
    /// Stable id from the menu data.
    let id: String
    let area: String
    let name: String
    let location: String?
    /// The booth's number on the official festival map; nil for carts and
    /// quick-service spots the map doesn't number.
    let mapNumber: Int?
    let note: String?
    /// The booth's name in the app before the full menus, when it changed.
    let legacyName: String?
    let items: [FestivalItem]
    /// The country or region the booth's food is from, when it has one. Shown as the main
    /// line above the booth name; the dessert, cookie, nut and drink booths have none.
    var country: String? = nil

    init(id: String, area: String, name: String, location: String?, mapNumber: Int?,
         note: String?, legacyName: String?, items: [FestivalItem], country: String? = nil) {
        self.id = id
        self.area = area
        self.name = name
        self.location = location
        self.mapNumber = mapNumber
        self.note = note
        self.legacyName = legacyName
        self.items = items
        self.country = country
    }

    /// The same booth with a subset of its items.
    func with(items: [FestivalItem]) -> FestivalBooth {
        FestivalBooth(id: id, area: area, name: name, location: location, mapNumber: mapNumber,
                             note: note, legacyName: legacyName, items: items, country: country)
    }

    /// What a heading says first: the country when there is one, else the booth name.
    var headline: String { country ?? name }

    /// "France, Le Marché de Noël Holiday Kitchen" when there is a country, else the name.
    var spokenName: String { country.map { "\($0), \(name)" } ?? name }

    /// The location, unless it only repeats the country ("Mexico" under Mexico).
    var locationBelowHeadline: String? {
        guard let location, !location.isEmpty else { return nil }
        if let country, Self.normalized(location) == Self.normalized(country) { return nil }
        return location
    }

    private static func normalized(_ text: String) -> String {
        text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
