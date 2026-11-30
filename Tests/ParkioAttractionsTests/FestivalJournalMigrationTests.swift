import XCTest

@testable import Parkio

/// The move from the name-based keys used before the full menus
/// ("festival-2026|<booth>|<item>[|<location>]") onto the new item ids.
@MainActor
final class FestivalJournalMigrationTests: XCTestCase {

    /// Every key the tracker could have saved under before the full menus: the
    /// 116 items of the old data, frozen here because that data is gone.
    private let oldKeys: [String] = [
        "festival-2026|Experimental Prototype Cookies of Tomorrow|Prototype Cookie",
        "festival-2026|Experimental Prototype Cookies of Tomorrow|Salted Caramel Spaceship Earth Cookie",
        "festival-2026|Experimental Prototype Cookies of Tomorrow|Ginger-Molasses Cookie",
        "festival-2026|Experimental Prototype Cookies of Tomorrow|Jelly Doughnut Milkshake",
        "festival-2026|Experimental Prototype Cookies of Tomorrow|Hot Cocoa with whipped cream vodka",
        "festival-2026|Experimental Prototype Cookies of Tomorrow|Hot Cocoa (non-alcoholic)",
        "festival-2026|Season's Eatings|Reuben Croquettes",
        "festival-2026|Connections Café|Wreath Matcha Mochi Doughnut",
        "festival-2026|Connections Café|Cranberry-Oatmeal Cookie",
        "festival-2026|Connections Eatery|Sausage Pizza",
        "festival-2026|Connections Eatery|Mistletoe Margarita",
        "festival-2026|Holiday Hearth Desserts|Apple-Caramel Crumb Cake",
        "festival-2026|Holiday Hearth Desserts|Christmas Sugar Cookie",
        "festival-2026|Holiday Hearth Desserts|Frozen Caramel Hot Cocoa",
        "festival-2026|Holiday Hearth Desserts|Hot Cocoa with peppermint schnapps",
        "festival-2026|Holiday Hearth Desserts|Hot Cocoa (non-alcoholic)",
        "festival-2026|Refreshment Station Hosted by Coca-Cola|Frozen Crafted Soda with Coca-Cola",
        "festival-2026|Refreshment Station Hosted by Coca-Cola|Frozen Crafted Soda with Fanta Orange",
        "festival-2026|Sunshine Seasons|Mickey-shaped Caramel-Gingerbread Macaron",
        "festival-2026|Sunshine Seasons|Snickerdoodle Milkshake",
        "festival-2026|Chestnuts & Good Cheer Holiday Kitchen|Fire-roasted Chestnuts",
        "festival-2026|Chestnuts & Good Cheer Holiday Kitchen|Eggnog with Fireball or Skrewball",
        "festival-2026|Chestnuts & Good Cheer Holiday Kitchen|Eggnog (non-alcoholic)",
        "festival-2026|Las Posadas Holiday Kitchen|Empanada de Carnitas",
        "festival-2026|Las Posadas Holiday Kitchen|Taco Nochebuena",
        "festival-2026|Las Posadas Holiday Kitchen|Dulce de Leche-filled Churro",
        "festival-2026|Las Posadas Holiday Kitchen|Churro-Horchata Margarita",
        "festival-2026|Las Posadas Holiday Kitchen|Festive Margarita",
        "festival-2026|Norway Cart|Salted Chai Bolle",
        "festival-2026|Shanghai Holiday Kitchen|Beef Noodle Soup Bowl",
        "festival-2026|Shanghai Holiday Kitchen|BBQ Char Siu Pork Fried Rice",
        "festival-2026|Shanghai Holiday Kitchen|Vegetable Spring Rolls",
        "festival-2026|Shanghai Holiday Kitchen|Taro Bubble Milk Tea",
        "festival-2026|Shanghai Holiday Kitchen|Peach of Longevity",
        "festival-2026|Shanghai Holiday Kitchen|Phoenix Lantern",
        "festival-2026|Shanghai Holiday Kitchen|Lychee Martini",
        "festival-2026|Refreshment Outpost Hosted by Coca-Cola|Spiced Shrimp Stew",
        "festival-2026|Refreshment Outpost Hosted by Coca-Cola|DOLE Whip Raspberry",
        "festival-2026|Refreshment Outpost Hosted by Coca-Cola|Raspberry Sleigh sundae for Annual Passholders",
        "festival-2026|Bavaria|Pork Schnitzel",
        "festival-2026|Bavaria|Cheese Fondue",
        "festival-2026|Bavaria|Hazelnut Linzer Cookie",
        "festival-2026|Bavaria|Possmann Pure Hard Cider",
        "festival-2026|Bavaria|Weihenstephaner Kristallweissbier",
        "festival-2026|Bavaria|Regional Riesling",
        "festival-2026|Bavaria|Glühwein",
        "festival-2026|Tuscany Holiday Kitchen|Carbonara",
        "festival-2026|Tuscany Holiday Kitchen|Croquette di Patate",
        "festival-2026|Tuscany Holiday Kitchen|Biscotto all'Arancia e Pistacchio",
        "festival-2026|Tuscany Holiday Kitchen|Saracco Moscato d'Asti",
        "festival-2026|Tuscany Holiday Kitchen|Lambrusco Cloud",
        "festival-2026|Tuscany Holiday Kitchen|Italian-inspired Blood Orange Margarita",
        "festival-2026|Tuscany Holiday Kitchen|Italian White Sangria",
        "festival-2026|Regal Eagle Smokehouse|Chocolate-covered Cherry Shake",
        "festival-2026|Block and Hans|Frozen Merry Punch (non-alcoholic)",
        "festival-2026|Block and Hans|Frozen Merry Punch with Ole Smoky Blackberry Moonshine",
        "festival-2026|American Holiday Table|Carved Roasted Ham",
        "festival-2026|American Holiday Table|Slow-roasted Turkey",
        "festival-2026|American Holiday Table|Chocolate Cookie",
        "festival-2026|Funnel Cake|Hot Cocoa Funnel Cake",
        "festival-2026|Shi Wasu Holiday Kitchen|Miso Ramen",
        "festival-2026|Shi Wasu Holiday Kitchen|Strawberry-Chocolate Bun",
        "festival-2026|Shi Wasu Holiday Kitchen|Sushi Tree Roll",
        "festival-2026|Shi Wasu Holiday Kitchen|Toshikoshi Soba",
        "festival-2026|Shi Wasu Holiday Kitchen|Chocolate Nigori Sake",
        "festival-2026|Shi Wasu Holiday Kitchen|Yuzu Refresher",
        "festival-2026|Shi Wasu Holiday Kitchen|Japanese Punch",
        "festival-2026|Tangierine Café: Flavors of the Medina|Chorba",
        "festival-2026|Tangierine Café: Flavors of the Medina|Spiced Flank Steak Hummus Bowl",
        "festival-2026|Tangierine Café: Flavors of the Medina|Chermoula Chicken Hummus Bowl",
        "festival-2026|Tangierine Café: Flavors of the Medina|Ras el Hanout Cauliflower Bowl",
        "festival-2026|Tangierine Café: Flavors of the Medina|Sparkling Holiday Fig Cocktail",
        "festival-2026|L'Chaim! Holiday Kitchen|Brisket Nosh",
        "festival-2026|L'Chaim! Holiday Kitchen|Smoked Salmon Potato Latke",
        "festival-2026|L'Chaim! Holiday Kitchen|Potato Latkes",
        "festival-2026|L'Chaim! Holiday Kitchen|Mickey-shaped Almond Black and White Cookie",
        "festival-2026|L'Chaim! Holiday Kitchen|Raspberry-Walnut Rugelach",
        "festival-2026|L'Chaim! Holiday Kitchen|Frozen New York Whiskey Sour",
        "festival-2026|Le Marché de Noël Holiday Kitchen|Poulet Truffe",
        "festival-2026|Le Marché de Noël Holiday Kitchen|Salmon Burger",
        "festival-2026|Le Marché de Noël Holiday Kitchen|Macaron de Noël aux Épices",
        "festival-2026|Le Marché de Noël Holiday Kitchen|Frozen Hot Chocolate Martini",
        "festival-2026|Le Marché de Noël Holiday Kitchen|Vin Chaud",
        "festival-2026|Yukon Holiday Kitchen|Seared Salmon",
        "festival-2026|Yukon Holiday Kitchen|Beef Bourguignon",
        "festival-2026|Yukon Holiday Kitchen|Maple Leaf Shortbread Cookie",
        "festival-2026|Yukon Holiday Kitchen|Frozen Joffrey's Coffee",
        "festival-2026|Yukon Holiday Kitchen|81Bay Peanut Butter Banana Porter",
        "festival-2026|Yukon Holiday Kitchen|Playalinda Maple Cookie Blondie Ale",
        "festival-2026|Yukon Holiday Kitchen|Collective Arts Stranger Than Chocolate & Orange Stout",
        "festival-2026|Yukon Holiday Kitchen|Beer Flight",
        "festival-2026|Yukon Holiday Kitchen|Regional Icewine",
        "festival-2026|Yukon Holiday Kitchen|Regional Red Wine",
        "festival-2026|Holiday Sweets & Treats|Chocolate-Peppermint Shake",
        "festival-2026|Holiday Sweets & Treats|Hot Cocoa with Baileys, Buffalo Trace Bourbon Cream, or Skrewball",
        "festival-2026|Holiday Sweets & Treats|Festive Flight (three non-alcoholic hot cocoas)",
        "festival-2026|Holiday Sweets & Treats|Hot Cocoa (non-alcoholic)",
        "festival-2026|Swirled Showcase|Liquid Nitrogen Eggnog Cheesecake Mousse",
        "festival-2026|Swirled Showcase|Dubai-style Chocolate Liqueur Float",
        "festival-2026|Swirled Showcase|Yuletide Float",
        "festival-2026|Mele Kalikimaka Holiday Kitchen|Lomilomi Salmon",
        "festival-2026|Mele Kalikimaka Holiday Kitchen|Kālua Pork",
        "festival-2026|Mele Kalikimaka Holiday Kitchen|Coffee-Mocha Cookie",
        "festival-2026|Mele Kalikimaka Holiday Kitchen|Melon Breeze",
        "festival-2026|Diwali Holiday Kitchen|Pani Puri",
        "festival-2026|Diwali Holiday Kitchen|Chicken Biryani",
        "festival-2026|Diwali Holiday Kitchen|Mango Mousse Cup",
        "festival-2026|Diwali Holiday Kitchen|Thandai Milkshake",
        "festival-2026|Nochebuena Cocina|Rotisserie Lechón",
        "festival-2026|Nochebuena Cocina|Plancha-seared Corvina",
        "festival-2026|Nochebuena Cocina|Bauducco Chocottone",
        "festival-2026|Nochebuena Cocina|Pan de Jamón",
        "festival-2026|Nochebuena Cocina|Ponche Navideño",
        "festival-2026|Joffrey's Coffee & Tea Company|Mallow Drop Latte|The American Adventure",
        "festival-2026|Joffrey's Coffee & Tea Company|Sugar Sleigh Bells Latte|World Discovery",
        "festival-2026|Joffrey's Coffee & Tea Company|Candy Cane Latte|Near Disney Traders"
    ]

    /// The four items the Festival Passport doesn't list, dropped from the menu.
    private let removedKeys: Set<String> = [
        "festival-2026|Block and Hans|Frozen Merry Punch with Ole Smoky Blackberry Moonshine",
        "festival-2026|Yukon Holiday Kitchen|Regional Icewine",
        "festival-2026|Yukon Holiday Kitchen|Regional Red Wine",
        "festival-2026|Refreshment Outpost Hosted by Coca-Cola|Raspberry Sleigh sundae for Annual Passholders",
    ]

    private var newIDs: Set<String> {
        Set(EpcotHolidayFestival.booths.flatMap { $0.items.map(\.id) })
    }

    private func entry(_ tweak: (inout FestivalItemJournalEntry) -> Void) -> FestivalItemJournalEntry {
        var entry = FestivalItemJournalEntry()
        tweak(&entry)
        return entry
    }

    private func tempStore(defaults: UserDefaults, save: URL? = nil) -> (FestivalItemJournalStore, URL, URL) {
        let base = FileManager.default.temporaryDirectory.appending(path: "FestivalMigration-\(UUID().uuidString)")
        try? FileManager.default.createDirectory(at: base, withIntermediateDirectories: true)
        let saveURL = save ?? base.appending(path: "journal.json")
        let photos = base.appending(path: "photos", directoryHint: .isDirectory)
        return (FestivalItemJournalStore(saveURL: saveURL, photosDirectory: photos, defaults: defaults), saveURL, photos)
    }

    private func freshDefaults() -> UserDefaults {
        let name = "FestivalMigrationTests-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        defaults.removePersistentDomain(forName: name)
        return defaults
    }

    // MARK: The 116 old keys

    func testThereAreExactly116OldKeysAndTheyAreUnique() {
        XCTAssertEqual(oldKeys.count, 116)
        XCTAssertEqual(Set(oldKeys).count, 116)
    }

    func testEveryOldKeyLandsOnANewIDOrIsOneOfTheFourRemoved() {
        let mapping = FestivalJournalMigration.mapping()
        var landed = 0
        var removed: Set<String> = []
        for key in oldKeys {
            if let targets = mapping[key] {
                XCTAssertFalse(targets.isEmpty, key)
                for id in targets { XCTAssertTrue(newIDs.contains(id), "\(key) maps to unknown id \(id)") }
                landed += 1
            } else {
                removed.insert(key)
            }
        }
        XCTAssertEqual(removed, removedKeys, "exactly the four dropped items have no new id")
        XCTAssertEqual(landed, 112)
        XCTAssertEqual(landed + removed.count, 116)
    }

    func testEveryLegacyIDInTheMenuDataComesFromAnOldKey() {
        // No new item claims an old key that never existed.
        let mapping = FestivalJournalMigration.mapping()
        XCTAssertTrue(Set(mapping.keys).isSubset(of: Set(oldKeys)),
                      "unexpected legacy keys: \(Set(mapping.keys).subtracting(oldKeys))")
    }

    func testRenamedBoothsAndItemsAreMatchedByTheirOldNames() throws {
        let mapping = FestivalJournalMigration.mapping()
        let bavaria = try XCTUnwrap(EpcotHolidayFestival.booths.first { $0.name == "Bavaria Holiday Kitchen" })
        let gluhwein = try XCTUnwrap(bavaria.items.first { $0.name == "Glühwein" })
        XCTAssertEqual(mapping["festival-2026|Bavaria|Glühwein"], [gluhwein.id])

        let yukon = try XCTUnwrap(EpcotHolidayFestival.booths.first { $0.name == "Yukon Holiday Kitchen" })
        let porter = try XCTUnwrap(yukon.items.first { $0.legacyID?.hasPrefix("81Bay") == true })
        XCTAssertEqual(mapping["festival-2026|Yukon Holiday Kitchen|81Bay Peanut Butter Banana Porter"], [porter.id])

        let block = try XCTUnwrap(EpcotHolidayFestival.booths.first { $0.name == "Block & Hans" })
        let punch = try XCTUnwrap(block.items.first)
        XCTAssertEqual(mapping["festival-2026|Block and Hans|Frozen Merry Punch (non-alcoholic)"], [punch.id])
    }

    func testTheMovedLatteKeepsItsOldLocationInTheOldKey() throws {
        let mapping = FestivalJournalMigration.mapping()
        let joffreys = try XCTUnwrap(EpcotHolidayFestival.booths.first { $0.name == "Joffrey's Coffee & Tea Company" })
        let latte = try XCTUnwrap(joffreys.items.first { $0.name == "Sugar Sleigh Bells Latte" })
        // It used to be served at "World Discovery"; now near Guardians.
        XCTAssertEqual(mapping["festival-2026|Joffrey's Coffee & Tea Company|Sugar Sleigh Bells Latte|World Discovery"],
                       [latte.id])
    }

    // MARK: Migrating saved state

    func testSavedStateMovesToTheNewIDsAndTheOldKeysStayUntouched() throws {
        var saved: [String: FestivalItemJournalEntry] = [:]
        for key in oldKeys { saved[key] = entry { $0.tasted = true; $0.notes = key } }

        let migrated = FestivalJournalMigration.migrated(saved)
        let mapping = FestivalJournalMigration.mapping()
        for (oldKey, ids) in mapping {
            for id in ids { XCTAssertEqual(migrated[id], saved[oldKey], "\(oldKey) → \(id)") }
        }
        for key in oldKeys { XCTAssertEqual(migrated[key], saved[key], "\(key) was changed") }
        XCTAssertEqual(migrated.count, 116 + 112)
    }

    func testRemovedItemsKeepTheirSavedStateAndAreListedAsUnmatched() {
        var saved: [String: FestivalItemJournalEntry] = [:]
        for key in removedKeys { saved[key] = entry { $0.favorite = true } }
        let migrated = FestivalJournalMigration.migrated(saved)
        XCTAssertEqual(migrated, saved, "nothing to move, nothing lost")
        XCTAssertEqual(Set(FestivalJournalMigration.unmatched(saved)), removedKeys)
    }

    func testAnOldKeyThatStandsForSeveralNewItemsIsCopiedToEach() {
        let mapping = ["festival-2026|Booth|Hot Cocoa": ["new/a", "new/b", "new/c"]]
        let saved = ["festival-2026|Booth|Hot Cocoa": entry { $0.wished = true; $0.rating = 4 }]
        let migrated = FestivalJournalMigration.migrated(saved, mapping: mapping)
        for id in ["new/a", "new/b", "new/c"] { XCTAssertEqual(migrated[id], saved.values.first, id) }
        XCTAssertEqual(migrated.count, 4)
    }

    func testMigrationIsIdempotentAndNeverOverwritesNewState() throws {
        let key = try XCTUnwrap(oldKeys.first { $0.hasSuffix("|Glühwein") })
        let newID = try XCTUnwrap(FestivalJournalMigration.mapping()[key]?.first)
        var saved = [key: entry { $0.tasted = true }]

        let once = FestivalJournalMigration.migrated(saved)
        XCTAssertEqual(FestivalJournalMigration.migrated(once), once, "running twice changes nothing")

        // A newer entry already saved under the new id wins over the old one.
        saved[newID] = entry { $0.favorite = true }
        XCTAssertEqual(FestivalJournalMigration.migrated(saved)[newID], entry { $0.favorite = true })
    }

    // MARK: The store runs it once

    func testStoreMigratesOnFirstLaunchAndNeverAgain() throws {
        let key = try XCTUnwrap(oldKeys.first { $0.hasSuffix("|Glühwein") })
        let newID = try XCTUnwrap(FestivalJournalMigration.mapping()[key]?.first)
        let base = FileManager.default.temporaryDirectory.appending(path: "FestivalMigration-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: base, withIntermediateDirectories: true)
        let save = base.appending(path: "journal.json")
        try JSONEncoder().encode([key: entry { $0.tasted = true; $0.rating = 5 }]).write(to: save)
        let defaults = freshDefaults()

        let first = FestivalItemJournalStore(saveURL: save, photosDirectory: base.appending(path: "p"), defaults: defaults)
        XCTAssertTrue(first.entry(for: newID).tasted, "a Tasted item stays Tasted after the change")
        XCTAssertEqual(first.entry(for: newID).rating, 5)
        XCTAssertTrue(first.entry(for: key).tasted, "the old key is left in place")

        // The guest clears the item; a relaunch must not bring the old state back.
        first.toggleTasted(newID)
        first.setRating(5, for: newID)
        XCTAssertTrue(first.entry(for: newID).isEmpty)
        let second = FestivalItemJournalStore(saveURL: save, photosDirectory: base.appending(path: "p"), defaults: defaults)
        XCTAssertTrue(second.entry(for: newID).isEmpty)
    }

    func testAPhotoSharedByTwoItemsIsOnlyDeletedWhenNoItemUsesIt() throws {
        // After a migration one photo file can belong to several items.
        let base = FileManager.default.temporaryDirectory.appending(path: "FestivalMigration-\(UUID().uuidString)")
        let photos = base.appending(path: "photos", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: photos, withIntermediateDirectories: true)
        let file = "shared.jpg"
        try Data("x".utf8).write(to: photos.appending(path: file))
        let save = base.appending(path: "journal.json")
        let shared = entry { $0.photoFiles = [file] }
        try JSONEncoder().encode(["new/a": shared, "new/b": shared]).write(to: save)

        let defaults = freshDefaults()
        defaults.set(true, forKey: FestivalItemJournalStore.migratedFlagKey)   // skip the migration here
        let store = FestivalItemJournalStore(saveURL: save, photosDirectory: photos, defaults: defaults)

        store.removePhoto(file, for: "new/a")
        XCTAssertTrue(FileManager.default.fileExists(atPath: photos.appending(path: file).path),
                      "item b still shows this photo")
        XCTAssertEqual(store.entry(for: "new/b").photoFiles, [file])

        store.removePhoto(file, for: "new/b")
        XCTAssertFalse(FileManager.default.fileExists(atPath: photos.appending(path: file).path))
    }
}
