// EpcotHolidays2026Menu.swift — the 2026 EPCOT Festival of the Holidays, taken out of the
// app after it ended on December 30, 2026.
//
// The festival is retired: no card, link, list, wish list, map chip or showtimes, on any
// date. Only the menu is left, and only so that what a guest saved during the festival
// (wishes, tasted, favorites, notes, photos and their shared rating, all kept under these
// item ids) still shows the name of the dish in Profile ▸ Past festivals, and so that
// lists and ratings saved by older versions can still be moved onto these ids
// (FestivalJournalMigration, FestivalSharedRatingsUpload, LeftoverPrivateRatingsUpload).
// Do not change or reuse an id.
//
// Item names, booths, plant-based marks and which drinks have alcohol follow the official
// 2026 Festival Passport. Prices are from the full menus by WDW News Today and BlogMickey.
// Source data: docs/festival-of-the-holidays-2026-menus.json in tsomers13-ops/Parkio-Website.
// `legacyName` / `legacyID` are the names the app used before the full menus.

import Foundation

extension Festival {

    static let epcotHolidays2026 = Festival(
        id: EpcotHolidays2026.festivalID,
        name: "Festival of the Holidays",
        symbol: "snowflake",
        firstDay: FestivalDay(2026, 11, 27),
        lastDay: FestivalDay(2026, 12, 30),
        isRetired: true,
        areas: Festival.epcotAreas,
        booths: EpcotHolidays2026.booths,
        trail: FestivalTrail(
            name: "Cookie Stroll",
            mark: "🍪",
            spokenMark: "Holiday Cookie Stroll item",
            summary: "Cookie Stroll: buy any five 🍪 items, then redeem your stamped passport at Holiday Sweets & Treats.",
            redemptionBoothID: "holiday-sweets-and-treats"
        )
    )
}

enum EpcotHolidays2026 {

    /// The id its shared ratings are filed under on parkio.info.
    static let festivalID = "epcot-festival-of-the-holidays-2026"

    /// The menu with each booth's country and each dish's description filled in from
    /// `boothCountries` and `itemDescriptions` (EpcotHolidays2026Details.swift).
    static let booths: [FestivalBooth] = menuData.map { booth in
        var booth = booth
        booth.country = boothCountries[booth.id]
        let items = booth.items.map { item -> FestivalItem in
            var item = item
            item.description = itemDescriptions[item.id]
            return item
        }
        return booth.with(items: items)
    }

    /// Every item id of the festival.
    static let itemIDs: Set<String> = Set(booths.flatMap { $0.items.map(\.id) })

    private static let menuData: [FestivalBooth] = [
        FestivalBooth(
            id: "experimental-prototype-cookies-of-tomorrow", area: "World Celebration", name: "Experimental Prototype Cookies of Tomorrow",
            location: "CommuniCore Hall", mapNumber: 22,
            note: nil, legacyName: nil,
            items: [
                FestivalItem(id: "experimental-prototype-cookies-of-tomorrow/prototype-cookie", name: "Prototype Cookie", price: "$4.99", isDrink: false, legacyID: "Prototype Cookie|"),
                FestivalItem(id: "experimental-prototype-cookies-of-tomorrow/salted-caramel-spaceship-earth-cookie", name: "Salted Caramel Spaceship Earth Cookie", price: "$5.49", isDrink: false, legacyID: "Salted Caramel Spaceship Earth Cookie|"),
                FestivalItem(id: "experimental-prototype-cookies-of-tomorrow/ginger-molasses-cookie", name: "Ginger-Molasses Cookie", price: "$3.79", isDrink: false, onTrail: true, legacyID: "Ginger-Molasses Cookie|"),
                FestivalItem(id: "experimental-prototype-cookies-of-tomorrow/jelly-doughnut-milkshake", name: "Jelly Doughnut Milkshake", price: "$5.79", isDrink: true, legacyID: "Jelly Doughnut Milkshake|"),
                FestivalItem(id: "experimental-prototype-cookies-of-tomorrow/hot-cocoa-non-alcoholic", name: "Hot Cocoa (non-alcoholic)", price: "$4.19", isDrink: true, legacyID: "Hot Cocoa (non-alcoholic)|"),
                FestivalItem(id: "experimental-prototype-cookies-of-tomorrow/hot-cocoa-with-whipped-cream-vodka", name: "Hot Cocoa with whipped cream vodka", price: "$12.25", isDrink: true, alcohol: .always, legacyID: "Hot Cocoa with whipped cream vodka|"),
                FestivalItem(id: "experimental-prototype-cookies-of-tomorrow/keel-farms-gingerbread-hard-cider", name: "Keel Farms Gingerbread Hard Cider", price: "$13.25", isDrink: true, alcohol: .always),
                FestivalItem(id: "experimental-prototype-cookies-of-tomorrow/intracoastal-brewing-company-blueberry-shortbread-cookie-blonde-stout", name: "Intracoastal Brewing Company Blueberry Shortbread Cookie Blonde Stout", price: "$13.25", isDrink: true, alcohol: .always)
            ]
        ),
        FestivalBooth(
            id: "seasons-eatings", area: "World Celebration", name: "Season's Eatings",
            location: "CommuniCore Plaza", mapNumber: 21,
            note: nil, legacyName: nil,
            items: [
                FestivalItem(id: "seasons-eatings/reuben-croquettes", name: "Reuben Croquettes", price: "$6.29", isDrink: false, legacyID: "Reuben Croquettes|"),
                FestivalItem(id: "seasons-eatings/holly-jolly-banh-mi", name: "Holly Jolly Bánh Mì", price: "$6.29", isDrink: false),
                FestivalItem(id: "seasons-eatings/cranberry-almond-frangipane-bar", name: "Cranberry-Almond Frangipane Bar", price: "$4.99", isDrink: false),
                FestivalItem(id: "seasons-eatings/coca-cola-fountain-drinks-and-powerade", name: "Coca-Cola fountain drinks and POWERADE", price: "$4.99 to $5.59", isDrink: true),
                FestivalItem(id: "seasons-eatings/great-lakes-brewing-co-christmas-ale", name: "Great Lakes Brewing Co Christmas Ale", price: "$6.25/$9.75", isDrink: true, alcohol: .always),
                FestivalItem(id: "seasons-eatings/keel-farms-pecan-pie-hard-cider", name: "Keel Farms Pecan Pie Hard Cider", price: "$6.25/$9.75", isDrink: true, alcohol: .always),
                FestivalItem(id: "seasons-eatings/southern-tier-brewing-company-black-forest-cake-imperial-stout", name: "Southern Tier Brewing Company Black Forest Cake Imperial Stout", price: "$6.25/$9.75", isDrink: true, alcohol: .always),
                FestivalItem(id: "seasons-eatings/beverage-flight", name: "Beverage Flight", price: "$13.50", isDrink: true, alcohol: .always),
                FestivalItem(id: "seasons-eatings/seasonal-white-wine", name: "Seasonal White Wine", price: "$7.50", isDrink: true, alcohol: .always),
                FestivalItem(id: "seasons-eatings/seasonal-red-wine", name: "Seasonal Red Wine", price: "$6.50", isDrink: true, alcohol: .always)
            ]
        ),
        FestivalBooth(
            id: "connections-cafe", area: "World Celebration", name: "Connections Café",
            location: nil, mapNumber: nil,
            note: nil, legacyName: nil,
            items: [
                FestivalItem(id: "connections-cafe/wreath-matcha-mochi-doughnut", name: "Wreath Matcha Mochi Doughnut", price: "$5.29", isDrink: false, legacyID: "Wreath Matcha Mochi Doughnut|"),
                FestivalItem(id: "connections-cafe/cranberry-oatmeal-cookie", name: "Cranberry-Oatmeal Cookie", price: "$4.79", isDrink: false, plantBased: true, onTrail: true, legacyID: "Cranberry-Oatmeal Cookie|")
            ]
        ),
        FestivalBooth(
            id: "connections-eatery", area: "World Celebration", name: "Connections Eatery",
            location: nil, mapNumber: nil,
            note: nil, legacyName: nil,
            items: [
                FestivalItem(id: "connections-eatery/sausage-pizza", name: "Sausage Pizza", price: "$12.99", isDrink: false, legacyID: "Sausage Pizza|"),
                FestivalItem(id: "connections-eatery/mistletoe-margarita", name: "Mistletoe Margarita", price: "$17", isDrink: true, alcohol: .always, legacyID: "Mistletoe Margarita|")
            ]
        ),
        FestivalBooth(
            id: "holiday-hearth-desserts", area: "World Celebration", name: "Holiday Hearth Desserts",
            location: "The Odyssey", mapNumber: 2,
            note: "Also sells the Figment Holiday Sweater popcorn bucket with jelly doughnut popcorn (limit two per person; no price published).", legacyName: nil,
            items: [
                FestivalItem(id: "holiday-hearth-desserts/apple-caramel-crumb-cake", name: "Apple-Caramel Crumb Cake", price: "$5.19", isDrink: false, legacyID: "Apple-Caramel Crumb Cake|"),
                FestivalItem(id: "holiday-hearth-desserts/christmas-sugar-cookie", name: "Christmas Sugar Cookie", price: "$3.79", isDrink: false, onTrail: true, legacyID: "Christmas Sugar Cookie|"),
                FestivalItem(id: "holiday-hearth-desserts/hot-chocolate-mousse-cup", name: "Hot Chocolate Mousse Cup", price: "$5.79", isDrink: false),
                FestivalItem(id: "holiday-hearth-desserts/milk-chocolate-minnie-bows-and-mickey-shaped-nonpareils", name: "Milk Chocolate Minnie Bows and Mickey-shaped Nonpareils", price: "$7.29", isDrink: false),
                FestivalItem(id: "holiday-hearth-desserts/peppermint-bark", name: "Peppermint Bark", price: "$9.99", isDrink: false),
                FestivalItem(id: "holiday-hearth-desserts/frozen-caramel-hot-cocoa", name: "Frozen Caramel Hot Cocoa", price: "$5.59", isDrink: true, legacyID: "Frozen Caramel Hot Cocoa|"),
                FestivalItem(id: "holiday-hearth-desserts/hot-cocoa-non-alcoholic", name: "Hot Cocoa (non-alcoholic)", price: "$4.19", isDrink: true, legacyID: "Hot Cocoa (non-alcoholic)|"),
                FestivalItem(id: "holiday-hearth-desserts/hot-cocoa-with-peppermint-schnapps", name: "Hot Cocoa with peppermint schnapps", price: "$12.50", isDrink: true, alcohol: .always, legacyID: "Hot Cocoa with peppermint schnapps|"),
                FestivalItem(id: "holiday-hearth-desserts/central-28-beer-company-no-snowsuit-required-smores-inspired-brown-ale", name: "Central 28 Beer Company No Snowsuit Required S'mores Inspired Brown Ale", price: "$6.25/$9.75", isDrink: true, alcohol: .always),
                FestivalItem(id: "holiday-hearth-desserts/crooked-can-brewing-company-christmas-cookie-ale", name: "Crooked Can Brewing Company Christmas Cookie Ale", price: "$6.25/$9.75", isDrink: true, alcohol: .always),
                FestivalItem(id: "holiday-hearth-desserts/wicked-weed-brewing-jack-frost-ipa", name: "Wicked Weed Brewing Jack Frost IPA", price: "$6.25/$9.75", isDrink: true, alcohol: .always),
                FestivalItem(id: "holiday-hearth-desserts/keel-farms-strawberry-snowflake-hard-cider", name: "Keel Farms Strawberry Snowflake Hard Cider", price: "$6.25/$9.75", isDrink: true, alcohol: .always),
                FestivalItem(id: "holiday-hearth-desserts/blakes-hard-cider-co-nocturna-hard-cider", name: "Blake's Hard Cider Co. Nocturna Hard Cider", price: "$6.25/$9.75", isDrink: true, alcohol: .always),
                FestivalItem(id: "holiday-hearth-desserts/3-daughters-brewing-jingle-juice-hard-cider", name: "3 Daughters Brewing Jingle Juice Hard Cider", price: "$6.25/$9.75", isDrink: true, alcohol: .always),
                FestivalItem(id: "holiday-hearth-desserts/beer-flight", name: "Beer Flight", price: "$13.50", isDrink: true, alcohol: .always),
                FestivalItem(id: "holiday-hearth-desserts/hard-cider-flight", name: "Hard Cider Flight", price: "$13.50", isDrink: true, alcohol: .always)
            ]
        ),
        FestivalBooth(
            id: "refreshment-station-hosted-by-coca-cola", area: "World Discovery", name: "Refreshment Station Hosted by Coca-Cola",
            location: nil, mapNumber: 1,
            note: nil, legacyName: nil,
            items: [
                FestivalItem(id: "refreshment-station-hosted-by-coca-cola/frozen-crafted-soda-with-coca-cola", name: "Frozen Crafted Soda with Coca-Cola", price: "$6.99", isDrink: true, legacyID: "Frozen Crafted Soda with Coca-Cola|"),
                FestivalItem(id: "refreshment-station-hosted-by-coca-cola/frozen-crafted-soda-with-fanta-orange", name: "Frozen Crafted Soda with Fanta Orange", price: "$6.99", isDrink: true, legacyID: "Frozen Crafted Soda with Fanta Orange|")
            ]
        ),
        FestivalBooth(
            id: "sunshine-seasons", area: "World Nature", name: "Sunshine Seasons",
            location: nil, mapNumber: nil,
            note: nil, legacyName: nil,
            items: [
                FestivalItem(id: "sunshine-seasons/mickey-shaped-caramel-gingerbread-macaron", name: "Mickey-shaped Caramel-Gingerbread Macaron", price: "$4.79", isDrink: false, legacyID: "Mickey-shaped Caramel-Gingerbread Macaron|"),
                FestivalItem(id: "sunshine-seasons/snickerdoodle-milkshake", name: "Snickerdoodle Milkshake", price: "$10.99", isDrink: true, legacyID: "Snickerdoodle Milkshake|")
            ]
        ),
        FestivalBooth(
            id: "chestnuts-and-good-cheer-holiday-kitchen", area: "World Showcase", name: "Chestnuts & Good Cheer Holiday Kitchen",
            location: "near Disney Traders", mapNumber: 3,
            note: nil, legacyName: nil,
            items: [
                FestivalItem(id: "chestnuts-and-good-cheer-holiday-kitchen/fire-roasted-chestnuts", name: "Fire-roasted Chestnuts", price: "$6.49", isDrink: false, plantBased: true, legacyID: "Fire-roasted Chestnuts|"),
                FestivalItem(id: "chestnuts-and-good-cheer-holiday-kitchen/cinnamon-glazed-cashews", name: "Cinnamon-glazed Cashews", price: "$5.99", isDrink: false, plantBased: true),
                FestivalItem(id: "chestnuts-and-good-cheer-holiday-kitchen/cinnamon-glazed-pecans", name: "Cinnamon-glazed Pecans", price: "$5.99", isDrink: false, plantBased: true),
                FestivalItem(id: "chestnuts-and-good-cheer-holiday-kitchen/eggnog-non-alcoholic", name: "Eggnog (non-alcoholic)", price: "$4.19", isDrink: true, legacyID: "Eggnog (non-alcoholic)|"),
                FestivalItem(id: "chestnuts-and-good-cheer-holiday-kitchen/eggnog-with-fireball-or-skrewball", name: "Eggnog with Fireball or Skrewball", price: "$12.25", isDrink: true, alcohol: .always, legacyID: "Eggnog with Fireball or Skrewball|"),
                FestivalItem(id: "chestnuts-and-good-cheer-holiday-kitchen/ivanhoe-park-brewing-co-toasted-pecan-porter", name: "Ivanhoe Park Brewing Co. Toasted Pecan Porter", price: "$6.25/$9.75", isDrink: true, alcohol: .always)
            ]
        ),
        FestivalBooth(
            id: "las-posadas-holiday-kitchen", area: "World Showcase", name: "Las Posadas Holiday Kitchen",
            location: "Mexico", mapNumber: 4,
            note: nil, legacyName: nil,
            items: [
                FestivalItem(id: "las-posadas-holiday-kitchen/empanada-de-carnitas", name: "Empanada de Carnitas", price: "$8.50", isDrink: false, legacyID: "Empanada de Carnitas|"),
                FestivalItem(id: "las-posadas-holiday-kitchen/taco-nochebuena", name: "Taco Nochebuena", price: "$8.75", isDrink: false, legacyID: "Taco Nochebuena|"),
                FestivalItem(id: "las-posadas-holiday-kitchen/dulce-de-leche-filled-churro", name: "Dulce de Leche-filled Churro", price: "$6.75", isDrink: false, legacyID: "Dulce de Leche-filled Churro|"),
                FestivalItem(id: "las-posadas-holiday-kitchen/holiday-cerveza", name: "Holiday Cerveza", price: "$7/$13", isDrink: true, alcohol: .always),
                FestivalItem(id: "las-posadas-holiday-kitchen/churro-horchata-margarita", name: "Churro-Horchata Margarita", price: "$14", isDrink: true, alcohol: .always, legacyID: "Churro-Horchata Margarita|"),
                FestivalItem(id: "las-posadas-holiday-kitchen/festive-margarita", name: "Festive Margarita", price: "$13.50", isDrink: true, alcohol: .always, legacyID: "Festive Margarita|")
            ]
        ),
        FestivalBooth(
            id: "norway-cart", area: "World Showcase", name: "Norway Cart",
            location: "Norway", mapNumber: nil,
            note: nil, legacyName: nil,
            items: [
                FestivalItem(id: "norway-cart/salted-chai-bolle", name: "Salted Chai Bolle", price: "$5.49", isDrink: false, legacyID: "Salted Chai Bolle|")
            ]
        ),
        FestivalBooth(
            id: "shanghai-holiday-kitchen", area: "World Showcase", name: "Shanghai Holiday Kitchen",
            location: "China", mapNumber: 5,
            note: nil, legacyName: nil,
            items: [
                FestivalItem(id: "shanghai-holiday-kitchen/beef-noodle-soup-bowl", name: "Beef Noodle Soup Bowl", price: "$9.75", isDrink: false, legacyID: "Beef Noodle Soup Bowl|"),
                FestivalItem(id: "shanghai-holiday-kitchen/bbq-char-siu-pork-fried-rice", name: "BBQ Char Siu Pork Fried Rice", price: "$9.50", isDrink: false, legacyID: "BBQ Char Siu Pork Fried Rice|"),
                FestivalItem(id: "shanghai-holiday-kitchen/vegetable-spring-rolls", name: "Vegetable Spring Rolls", price: "$6.25", isDrink: false, legacyID: "Vegetable Spring Rolls|"),
                FestivalItem(id: "shanghai-holiday-kitchen/taro-bubble-milk-tea", name: "Taro Bubble Milk Tea", price: "$8.75", isDrink: true, legacyID: "Taro Bubble Milk Tea|"),
                FestivalItem(id: "shanghai-holiday-kitchen/crooked-can-brewing-company-oolong-tea-white-ale", name: "Crooked Can Brewing Company Oolong Tea White Ale", price: "$6/$10.75", isDrink: true, alcohol: .always),
                FestivalItem(id: "shanghai-holiday-kitchen/peach-of-longevity", name: "Peach of Longevity", price: "$14.75", isDrink: true, alcohol: .always, legacyID: "Peach of Longevity|"),
                FestivalItem(id: "shanghai-holiday-kitchen/phoenix-lantern", name: "Phoenix Lantern", price: "$14.75", isDrink: true, alcohol: .always, legacyID: "Phoenix Lantern|"),
                FestivalItem(id: "shanghai-holiday-kitchen/lychee-martini", name: "Lychee Martini", price: "$14.50", isDrink: true, alcohol: .always, legacyID: "Lychee Martini|")
            ]
        ),
        FestivalBooth(
            id: "refreshment-outpost-hosted-by-coca-cola", area: "World Showcase", name: "Refreshment Outpost Hosted by Coca-Cola",
            location: "Outpost", mapNumber: 6,
            note: nil, legacyName: nil,
            items: [
                FestivalItem(id: "refreshment-outpost-hosted-by-coca-cola/spiced-shrimp-stew", name: "Spiced Shrimp Stew", price: "$7.19", isDrink: false, legacyID: "Spiced Shrimp Stew|"),
                FestivalItem(id: "refreshment-outpost-hosted-by-coca-cola/dole-whip-raspberry", name: "DOLE Whip Raspberry in a Waffle Cone", price: "$6.29", isDrink: false, plantBased: true, legacyID: "DOLE Whip Raspberry|"),
                FestivalItem(id: "refreshment-outpost-hosted-by-coca-cola/boyd-and-blair-chai-tea-mule", name: "Boyd & Blair Chai Tea Mule", price: "$12.50", isDrink: true, alcohol: .always),
                FestivalItem(id: "refreshment-outpost-hosted-by-coca-cola/sweetwater-brewing-company-festive-ale-winter-warmer", name: "SweetWater Brewing Company Festive Ale Winter Warmer", price: "$13.25", isDrink: true, alcohol: .always),
                FestivalItem(id: "refreshment-outpost-hosted-by-coca-cola/sixpoint-brewery-dubai-chocolate-stout", name: "Sixpoint Brewery Dubai Chocolate Stout", price: "$13.25", isDrink: true, alcohol: .always),
                FestivalItem(id: "refreshment-outpost-hosted-by-coca-cola/bold-rock-apple-crumble-hard-cider", name: "Bold Rock Apple Crumble Hard Cider", price: "$13.25", isDrink: true, alcohol: .always)
            ]
        ),
        FestivalBooth(
            id: "bavaria-holiday-kitchen", area: "World Showcase", name: "Bavaria Holiday Kitchen",
            location: "Germany", mapNumber: 7,
            note: nil, legacyName: "Bavaria",
            items: [
                FestivalItem(id: "bavaria-holiday-kitchen/pork-schnitzel", name: "Pork Schnitzel", price: "$6.99", isDrink: false, legacyID: "Pork Schnitzel|"),
                FestivalItem(id: "bavaria-holiday-kitchen/cheese-fondue", name: "Cheese Fondue", price: "$8.79", isDrink: false, legacyID: "Cheese Fondue|"),
                FestivalItem(id: "bavaria-holiday-kitchen/hazelnut-linzer-cookie", name: "Hazelnut Linzer Cookie", price: "$3.99", isDrink: false, onTrail: true, legacyID: "Hazelnut Linzer Cookie|"),
                FestivalItem(id: "bavaria-holiday-kitchen/possmann-pure-hard-cider", name: "Possmann Pure Hard Cider", price: "$6.25/$9.75", isDrink: true, alcohol: .always, legacyID: "Possmann Pure Hard Cider|"),
                FestivalItem(id: "bavaria-holiday-kitchen/weihenstephaner-kristallweissbier", name: "Weihenstephaner Kristallweissbier", price: "$6.25/$9.75", isDrink: true, alcohol: .always, legacyID: "Weihenstephaner Kristallweissbier|"),
                FestivalItem(id: "bavaria-holiday-kitchen/regional-riesling", name: "Regional Riesling", price: "$9", isDrink: true, alcohol: .always, legacyID: "Regional Riesling|"),
                FestivalItem(id: "bavaria-holiday-kitchen/gluhwein", name: "Glühwein", price: "$9.75", isDrink: true, alcohol: .always, legacyID: "Glühwein|")
            ]
        ),
        FestivalBooth(
            id: "sommerfest", area: "World Showcase", name: "Sommerfest",
            location: "Germany", mapNumber: nil,
            note: nil, legacyName: nil,
            items: [
                FestivalItem(id: "sommerfest/christmas-market-bratwurst", name: "Christmas Market Bratwurst", price: "$14.99", isDrink: false)
            ]
        ),
        FestivalBooth(
            id: "tuscany-holiday-kitchen", area: "World Showcase", name: "Tuscany Holiday Kitchen",
            location: "Italy", mapNumber: 8,
            note: nil, legacyName: nil,
            items: [
                FestivalItem(id: "tuscany-holiday-kitchen/carbonara", name: "Carbonara", price: "$8.75", isDrink: false, legacyID: "Carbonara|"),
                FestivalItem(id: "tuscany-holiday-kitchen/croquette-di-patate", name: "Croquette di Patate", price: "$7.50", isDrink: false, legacyID: "Croquette di Patate|"),
                FestivalItem(id: "tuscany-holiday-kitchen/biscotto-allarancia-e-pistacchio", name: "Biscotto all'Arancia e Pistacchio", price: "$5", isDrink: false, legacyID: "Biscotto all'Arancia e Pistacchio|"),
                FestivalItem(id: "tuscany-holiday-kitchen/peroni-pilsner", name: "Peroni Pilsner", price: "$6.50/$12", isDrink: true, alcohol: .always),
                FestivalItem(id: "tuscany-holiday-kitchen/prosecco", name: "Prosecco", price: "$12", isDrink: true, alcohol: .always),
                FestivalItem(id: "tuscany-holiday-kitchen/saracco-moscato-dasti", name: "Saracco Moscato d'Asti", price: "$13", isDrink: true, alcohol: .always, legacyID: "Saracco Moscato d'Asti|"),
                FestivalItem(id: "tuscany-holiday-kitchen/villa-matilde-greco-di-tufo", name: "Villa Matilde Greco di Tufo", price: "$13", isDrink: true, alcohol: .always),
                FestivalItem(id: "tuscany-holiday-kitchen/villa-matilde-aglianico", name: "Villa Matilde Aglianico", price: "$12", isDrink: true, alcohol: .always),
                FestivalItem(id: "tuscany-holiday-kitchen/lambrusco-cloud", name: "Lambrusco Cloud", price: "$16", isDrink: true, alcohol: .always, legacyID: "Lambrusco Cloud|"),
                FestivalItem(id: "tuscany-holiday-kitchen/italian-white-sangria", name: "Italian White Sangria", price: "$14", isDrink: true, alcohol: .always, legacyID: "Italian White Sangria|"),
                FestivalItem(id: "tuscany-holiday-kitchen/italian-inspired-blood-orange-margarita", name: "Italian-inspired Blood Orange Margarita", price: "$15", isDrink: true, alcohol: .always, legacyID: "Italian-inspired Blood Orange Margarita|")
            ]
        ),
        FestivalBooth(
            id: "regal-eagle-smokehouse", area: "World Showcase", name: "Regal Eagle Smokehouse",
            location: "The American Adventure", mapNumber: nil,
            note: nil, legacyName: nil,
            items: [
                FestivalItem(id: "regal-eagle-smokehouse/chocolate-covered-cherry-shake", name: "Chocolate-covered Cherry Shake", price: "$6.79", isDrink: true, legacyID: "Chocolate-covered Cherry Shake|")
            ]
        ),
        FestivalBooth(
            id: "block-and-hans", area: "World Showcase", name: "Block & Hans",
            location: "The American Adventure", mapNumber: nil,
            note: nil, legacyName: "Block and Hans",
            items: [
                FestivalItem(id: "block-and-hans/frozen-merry-punch-non-alcoholic", name: "Frozen Merry Punch (non-alcoholic)", price: "$6.29", isDrink: true, legacyID: "Frozen Merry Punch (non-alcoholic)|")
            ]
        ),
        FestivalBooth(
            id: "american-holiday-table", area: "World Showcase", name: "American Holiday Table",
            location: "The American Adventure", mapNumber: 9,
            note: nil, legacyName: nil,
            items: [
                FestivalItem(id: "american-holiday-table/carved-roasted-ham", name: "Carved Roasted Ham", price: "$7.29", isDrink: false, legacyID: "Carved Roasted Ham|"),
                FestivalItem(id: "american-holiday-table/slow-roasted-turkey", name: "Slow-roasted Turkey", price: "$6.99", isDrink: false, legacyID: "Slow-roasted Turkey|"),
                FestivalItem(id: "american-holiday-table/chocolate-cookie", name: "Chocolate Cookie", price: "$3.99", isDrink: false, onTrail: true, legacyID: "Chocolate Cookie|"),
                FestivalItem(id: "american-holiday-table/crooked-can-brewing-company-snowball-protocol-stout", name: "Crooked Can Brewing Company Snowball Protocol Stout", price: "$6.25/$9.75", isDrink: true, alcohol: .always),
                FestivalItem(id: "american-holiday-table/country-boy-brewing-mocha-latte-porter", name: "Country Boy Brewing Mocha Latte Porter", price: "$6.25/$9.75", isDrink: true, alcohol: .always),
                FestivalItem(id: "american-holiday-table/3-daughters-brewing-eggnog-white-porter", name: "3 Daughters Brewing Eggnog White Porter", price: "$6.25/$9.75", isDrink: true, alcohol: .always),
                FestivalItem(id: "american-holiday-table/beer-flight", name: "Beer Flight", price: "$13.50", isDrink: true, alcohol: .always)
            ]
        ),
        FestivalBooth(
            id: "funnel-cake", area: "World Showcase", name: "Funnel Cake",
            location: "The American Adventure", mapNumber: 10,
            note: nil, legacyName: nil,
            items: [
                FestivalItem(id: "funnel-cake/hot-cocoa-funnel-cake", name: "Hot Cocoa Funnel Cake", price: "$12.50", isDrink: false, legacyID: "Hot Cocoa Funnel Cake|")
            ]
        ),
        FestivalBooth(
            id: "shi-wasu-holiday-kitchen", area: "World Showcase", name: "Shi Wasu Holiday Kitchen",
            location: "Japan", mapNumber: 11,
            note: nil, legacyName: nil,
            items: [
                FestivalItem(id: "shi-wasu-holiday-kitchen/miso-ramen", name: "Miso Ramen", price: "$8.50", isDrink: false, legacyID: "Miso Ramen|"),
                FestivalItem(id: "shi-wasu-holiday-kitchen/toshikoshi-soba", name: "Toshikoshi Soba", price: "$8.50", isDrink: false, legacyID: "Toshikoshi Soba|"),
                FestivalItem(id: "shi-wasu-holiday-kitchen/sushi-tree-roll", name: "Sushi Tree Roll", price: "$7.75", isDrink: false, legacyID: "Sushi Tree Roll|"),
                FestivalItem(id: "shi-wasu-holiday-kitchen/strawberry-chocolate-bun", name: "Strawberry-Chocolate Bun", price: "$8", isDrink: false, legacyID: "Strawberry-Chocolate Bun|"),
                FestivalItem(id: "shi-wasu-holiday-kitchen/yuzu-refresher", name: "Yuzu Refresher", price: "$7", isDrink: true, legacyID: "Yuzu Refresher|"),
                FestivalItem(id: "shi-wasu-holiday-kitchen/japanese-punch", name: "Japanese Punch", price: "$8.25", isDrink: true, alcohol: .always, legacyID: "Japanese Punch|"),
                FestivalItem(id: "shi-wasu-holiday-kitchen/soba-beer-ale", name: "Soba Beer Ale", price: "$5.75/$9.75", isDrink: true, alcohol: .always),
                FestivalItem(id: "shi-wasu-holiday-kitchen/spicy-plum-sake", name: "Spicy Plum Sake", price: "$14.50", isDrink: true, alcohol: .always),
                FestivalItem(id: "shi-wasu-holiday-kitchen/chocolate-nigori-sake", name: "Chocolate Nigori Sake", price: "$14.50", isDrink: true, alcohol: .always, legacyID: "Chocolate Nigori Sake|")
            ]
        ),
        FestivalBooth(
            id: "tangierine-cafe-flavors-of-the-medina", area: "World Showcase", name: "Tangierine Café: Flavors of the Medina",
            location: "Morocco", mapNumber: 12,
            note: nil, legacyName: nil,
            items: [
                FestivalItem(id: "tangierine-cafe-flavors-of-the-medina/chorba", name: "Chorba", price: "$6.79", isDrink: false, legacyID: "Chorba|"),
                FestivalItem(id: "tangierine-cafe-flavors-of-the-medina/spiced-flank-steak-hummus-bowl", name: "Spiced Flank Steak Hummus Bowl", price: "$7.29", isDrink: false, legacyID: "Spiced Flank Steak Hummus Bowl|"),
                FestivalItem(id: "tangierine-cafe-flavors-of-the-medina/chermoula-chicken-hummus-bowl", name: "Chermoula Chicken Hummus Bowl", price: "$6.79", isDrink: false, legacyID: "Chermoula Chicken Hummus Bowl|"),
                FestivalItem(id: "tangierine-cafe-flavors-of-the-medina/ras-el-hanout-cauliflower-bowl", name: "Ras el Hanout Cauliflower Bowl", price: "$6.49", isDrink: false, plantBased: true, legacyID: "Ras el Hanout Cauliflower Bowl|"),
                FestivalItem(id: "tangierine-cafe-flavors-of-the-medina/coronado-brewing-co-vanilla-chai-hard-cider", name: "Coronado Brewing Co. Vanilla Chai Hard Cider", price: "$6.25/$9.75", isDrink: true, alcohol: .always),
                FestivalItem(id: "tangierine-cafe-flavors-of-the-medina/keel-farms-fig-and-cranberry-hard-cider", name: "Keel Farms Fig & Cranberry Hard Cider", price: "$6.25/$9.75", isDrink: true, alcohol: .always),
                FestivalItem(id: "tangierine-cafe-flavors-of-the-medina/b-nektar-spiced-poached-perry-hard-cider", name: "B. Nektar Spiced Poached Perry Hard Cider", price: "$6.25/$9.75", isDrink: true, alcohol: .always),
                FestivalItem(id: "tangierine-cafe-flavors-of-the-medina/hard-cider-flight", name: "Hard Cider Flight", price: "$13.50", isDrink: true, alcohol: .always),
                FestivalItem(id: "tangierine-cafe-flavors-of-the-medina/sparkling-holiday-fig-cocktail", name: "Sparkling Holiday Fig Cocktail", price: "$11.75", isDrink: true, alcohol: .always, legacyID: "Sparkling Holiday Fig Cocktail|")
            ]
        ),
        FestivalBooth(
            id: "lchaim-holiday-kitchen", area: "World Showcase", name: "L'Chaim! Holiday Kitchen",
            location: "between France and Morocco", mapNumber: 13,
            note: nil, legacyName: nil,
            items: [
                FestivalItem(id: "lchaim-holiday-kitchen/brisket-nosh", name: "Brisket Nosh", price: "$7.79", isDrink: false, legacyID: "Brisket Nosh|"),
                FestivalItem(id: "lchaim-holiday-kitchen/smoked-salmon-potato-latke", name: "Smoked Salmon Potato Latke", price: "$6.49", isDrink: false, legacyID: "Smoked Salmon Potato Latke|"),
                FestivalItem(id: "lchaim-holiday-kitchen/potato-latkes", name: "Potato Latkes", price: "$4.99", isDrink: false, plantBased: true, legacyID: "Potato Latkes|"),
                FestivalItem(id: "lchaim-holiday-kitchen/mickey-shaped-almond-black-and-white-cookie", name: "Mickey-shaped Almond Black and White Cookie", price: "$4.29", isDrink: false, onTrail: true, legacyID: "Mickey-shaped Almond Black and White Cookie|"),
                FestivalItem(id: "lchaim-holiday-kitchen/raspberry-walnut-rugelach", name: "Raspberry-Walnut Rugelach", price: "$4.29", isDrink: false, onTrail: true, legacyID: "Raspberry-Walnut Rugelach|"),
                FestivalItem(id: "lchaim-holiday-kitchen/brooklyn-brewery-black-chocolate-stout", name: "Brooklyn Brewery Black Chocolate Stout", price: "$6.25/$9.75", isDrink: true, alcohol: .always),
                FestivalItem(id: "lchaim-holiday-kitchen/frozen-new-york-whiskey-sour", name: "Frozen New York Whiskey Sour", price: "$12.75", isDrink: true, alcohol: .always, legacyID: "Frozen New York Whiskey Sour|")
            ]
        ),
        FestivalBooth(
            id: "le-marche-de-noel-holiday-kitchen", area: "World Showcase", name: "Le Marché de Noël Holiday Kitchen",
            location: "France", mapNumber: 14,
            note: nil, legacyName: nil,
            items: [
                FestivalItem(id: "le-marche-de-noel-holiday-kitchen/poulet-truffe-et-champignons", name: "Poulet Truffe et Champignons", price: "$9.95", isDrink: false, legacyID: "Poulet Truffe|"),
                FestivalItem(id: "le-marche-de-noel-holiday-kitchen/burger-de-saumon", name: "Burger de Saumon", price: "$9.95", isDrink: false, legacyID: "Salmon Burger|"),
                FestivalItem(id: "le-marche-de-noel-holiday-kitchen/macaron-de-noel-aux-epices", name: "Macaron de Noël aux Épices", price: "$9.50", isDrink: false, legacyID: "Macaron de Noël aux Épices|"),
                FestivalItem(id: "le-marche-de-noel-holiday-kitchen/maison-andel-cuvee-brut-rose-cremant-de-bourgogne", name: "Maison Andel Cuvée Brut Rosé, Crémant de Bourgogne", price: "$7.50", isDrink: true, alcohol: .always),
                FestivalItem(id: "le-marche-de-noel-holiday-kitchen/vin-chaud", name: "Vin Chaud French Mulled Wine", price: "$9.95", isDrink: true, alcohol: .always, legacyID: "Vin Chaud|"),
                FestivalItem(id: "le-marche-de-noel-holiday-kitchen/frozen-hot-chocolate-martini", name: "Frozen Hot Chocolate Martini", price: "$14.75", isDrink: true, alcohol: .always, legacyID: "Frozen Hot Chocolate Martini|")
            ]
        ),
        FestivalBooth(
            id: "uk-beer-cart", area: "World Showcase", name: "UK Beer Cart",
            location: "United Kingdom", mapNumber: nil,
            note: nil, legacyName: nil,
            items: [
                FestivalItem(id: "uk-beer-cart/christmas-cake-coffee", name: "Christmas Cake Coffee", price: "$18", isDrink: true, alcohol: .always)
            ]
        ),
        FestivalBooth(
            id: "yukon-holiday-kitchen", area: "World Showcase", name: "Yukon Holiday Kitchen",
            location: "Canada", mapNumber: 15,
            note: nil, legacyName: nil,
            items: [
                FestivalItem(id: "yukon-holiday-kitchen/seared-salmon", name: "Seared Salmon", price: "$7.79", isDrink: false, legacyID: "Seared Salmon|"),
                FestivalItem(id: "yukon-holiday-kitchen/beef-bourguignon", name: "Beef Bourguignon", price: "$7.99", isDrink: false, legacyID: "Beef Bourguignon|"),
                FestivalItem(id: "yukon-holiday-kitchen/maple-leaf-shortbread-cookie", name: "Maple Leaf Shortbread Cookie", price: "$4.29", isDrink: false, onTrail: true, legacyID: "Maple Leaf Shortbread Cookie|"),
                FestivalItem(id: "yukon-holiday-kitchen/frozen-joffreys-coffee", name: "Frozen Joffrey's Coffee", price: "$5.29 (non-alcoholic) or $14.75 (with maple whiskey)", isDrink: true, alcohol: .optional, legacyID: "Frozen Joffrey's Coffee|"),
                FestivalItem(id: "yukon-holiday-kitchen/81bay-brewing-co-peanut-butter-banana-porter", name: "81Bay Brewing Co. Peanut Butter Banana Porter", price: "$6.25/$9.75", isDrink: true, alcohol: .always, legacyID: "81Bay Peanut Butter Banana Porter|"),
                FestivalItem(id: "yukon-holiday-kitchen/playalinda-brewing-co-maple-cookie-blonde-ale", name: "Playalinda Brewing Co. Maple Cookie Blonde Ale", price: "$6.25/$9.75", isDrink: true, alcohol: .always, legacyID: "Playalinda Maple Cookie Blondie Ale|"),
                FestivalItem(id: "yukon-holiday-kitchen/collective-arts-brewing-stranger-than-chocolate-and-orange-stout", name: "Collective Arts Brewing Stranger Than Chocolate & Orange Stout", price: "$6.25/$9.75", isDrink: true, alcohol: .always, legacyID: "Collective Arts Stranger Than Chocolate & Orange Stout|"),
                FestivalItem(id: "yukon-holiday-kitchen/beer-flight", name: "Beer Flight", price: "$13.50", isDrink: true, alcohol: .always, legacyID: "Beer Flight|")
            ]
        ),
        FestivalBooth(
            id: "la-poutinerie-hosted-by-air-canada", area: "World Showcase", name: "La Poutinerie Hosted by Air Canada",
            location: "near Canada", mapNumber: nil,
            note: nil, legacyName: nil,
            items: [
                FestivalItem(id: "la-poutinerie-hosted-by-air-canada/english-pub-poutine", name: "English Pub Poutine", price: "$11.99", isDrink: false),
                FestivalItem(id: "la-poutinerie-hosted-by-air-canada/northern-crimson-slushy", name: "Northern Crimson Slushy", price: "$6.29", isDrink: true)
            ]
        ),
        FestivalBooth(
            id: "holiday-sweets-and-treats", area: "World Showcase", name: "Holiday Sweets & Treats",
            location: "near Port of Entry", mapNumber: 18,
            note: nil, legacyName: nil,
            items: [
                FestivalItem(id: "holiday-sweets-and-treats/chocolate-peppermint-soft-serve", name: "Chocolate-Peppermint Soft-serve", price: "$6.79", isDrink: false),
                FestivalItem(id: "holiday-sweets-and-treats/chocolate-peppermint-shake", name: "Chocolate-Peppermint Shake", price: "$12.50 (with whipped cream vodka) or $5.29 (non-alcoholic)", isDrink: true, alcohol: .optional, legacyID: "Chocolate-Peppermint Shake|"),
                FestivalItem(id: "holiday-sweets-and-treats/hot-cocoa-non-alcoholic", name: "Hot Cocoa (non-alcoholic)", price: "$4.19", isDrink: true, legacyID: "Hot Cocoa (non-alcoholic)|"),
                FestivalItem(id: "holiday-sweets-and-treats/hot-cocoa-with-baileys-buffalo-trace-bourbon-cream-or-skrewball", name: "Hot Cocoa with Baileys, Buffalo Trace Bourbon Cream, or Skrewball", price: "$12.25 to $15.50", isDrink: true, alcohol: .always, legacyID: "Hot Cocoa with Baileys, Buffalo Trace Bourbon Cream, or Skrewball|"),
                FestivalItem(id: "holiday-sweets-and-treats/festive-flight-three-non-alcoholic-hot-cocoas", name: "Festive Flight (three non-alcoholic hot cocoas)", price: "$6.79", isDrink: true, legacyID: "Festive Flight (three non-alcoholic hot cocoas)|"),
                FestivalItem(id: "holiday-sweets-and-treats/playalinda-brewing-co-eggnog-cheesecake-white-stout", name: "Playalinda Brewing Co. Eggnog Cheesecake White Stout", price: "$13.25", isDrink: true, alcohol: .always),
                FestivalItem(id: "holiday-sweets-and-treats/intracoastal-brewing-company-red-velvet-cake-cream-ale", name: "Intracoastal Brewing Company Red Velvet Cake Cream Ale", price: "$13.25", isDrink: true, alcohol: .always)
            ]
        ),
        FestivalBooth(
            id: "swirled-showcase", area: "World Showcase", name: "Swirled Showcase",
            location: "walkway between World Showcase and Imagination!", mapNumber: 16,
            note: nil, legacyName: nil,
            items: [
                FestivalItem(id: "swirled-showcase/liquid-nitrogen-eggnog-cheesecake-mousse", name: "Liquid Nitrogen Eggnog Cheesecake Mousse", price: "$5.79", isDrink: false, legacyID: "Liquid Nitrogen Eggnog Cheesecake Mousse|"),
                FestivalItem(id: "swirled-showcase/soft-serve-in-a-waffle-cone", name: "Soft-serve in a waffle cone", price: "$6.29", isDrink: false),
                FestivalItem(id: "swirled-showcase/soda-float", name: "Soda Float", price: "$6.79", isDrink: true),
                FestivalItem(id: "swirled-showcase/dubai-style-chocolate-liqueur-float", name: "Dubai-style Chocolate Liqueur Float", price: "$13.50", isDrink: true, alcohol: .always, legacyID: "Dubai-style Chocolate Liqueur Float|"),
                FestivalItem(id: "swirled-showcase/yuletide-float", name: "Yuletide Float", price: "$12.75", isDrink: true, alcohol: .always, legacyID: "Yuletide Float|")
            ]
        ),
        FestivalBooth(
            id: "mele-kalikimaka-holiday-kitchen", area: "World Showcase", name: "Mele Kalikimaka Holiday Kitchen",
            location: "walkway between World Showcase and Imagination!", mapNumber: 17,
            note: nil, legacyName: nil,
            items: [
                FestivalItem(id: "mele-kalikimaka-holiday-kitchen/lomilomi-salmon", name: "Lomilomi Salmon", price: "$6.79", isDrink: false, legacyID: "Lomilomi Salmon|"),
                FestivalItem(id: "mele-kalikimaka-holiday-kitchen/kalua-pork", name: "Kālua Pork", price: "$6.29", isDrink: false, legacyID: "Kālua Pork|"),
                FestivalItem(id: "mele-kalikimaka-holiday-kitchen/coffee-mocha-cookie", name: "Coffee-Mocha Cookie", price: "$3.99", isDrink: false, onTrail: true, legacyID: "Coffee-Mocha Cookie|"),
                FestivalItem(id: "mele-kalikimaka-holiday-kitchen/melon-breeze", name: "Melon Breeze", price: "$14.25", isDrink: true, alcohol: .always, legacyID: "Melon Breeze|"),
                FestivalItem(id: "mele-kalikimaka-holiday-kitchen/florida-orange-groves-winery-pog-sparkling-wine", name: "Florida Orange Groves Winery POG Sparkling Wine", price: "$12", isDrink: true, alcohol: .always),
                FestivalItem(id: "mele-kalikimaka-holiday-kitchen/civil-society-brewing-sticky-business-ipa", name: "Civil Society Brewing Sticky Business IPA", price: "$6.25/$9.75", isDrink: true, alcohol: .always)
            ]
        ),
        FestivalBooth(
            id: "diwali-holiday-kitchen", area: "World Showcase", name: "Diwali Holiday Kitchen",
            location: "walkway between World Showcase and Imagination!", mapNumber: 19,
            note: nil, legacyName: nil,
            items: [
                FestivalItem(id: "diwali-holiday-kitchen/pani-puri", name: "Pani Puri", price: "$5.99", isDrink: false, plantBased: true, legacyID: "Pani Puri|"),
                FestivalItem(id: "diwali-holiday-kitchen/chicken-biryani", name: "Chicken Biryani", price: "$6.49", isDrink: false, legacyID: "Chicken Biryani|"),
                FestivalItem(id: "diwali-holiday-kitchen/mango-mousse-cup", name: "Mango Mousse Cup", price: "$4.99", isDrink: false, plantBased: true, legacyID: "Mango Mousse Cup|"),
                FestivalItem(id: "diwali-holiday-kitchen/thandai-milkshake", name: "Thandai Milkshake", price: "$5.49", isDrink: true, legacyID: "Thandai Milkshake|")
            ]
        ),
        FestivalBooth(
            id: "nochebuena-cocina", area: "World Showcase", name: "Nochebuena Cocina",
            location: "walkway between World Showcase and Imagination!", mapNumber: 20,
            note: nil, legacyName: nil,
            items: [
                FestivalItem(id: "nochebuena-cocina/rotisserie-lechon", name: "Rotisserie Lechón", price: "$6.79", isDrink: false, legacyID: "Rotisserie Lechón|"),
                FestivalItem(id: "nochebuena-cocina/plancha-seared-corvina", name: "Plancha-seared Corvina", price: "$7.49", isDrink: false, legacyID: "Plancha-seared Corvina|"),
                FestivalItem(id: "nochebuena-cocina/bauducco-chocottone", name: "Bauducco Chocottone", price: "$5.49", isDrink: false, legacyID: "Bauducco Chocottone|"),
                FestivalItem(id: "nochebuena-cocina/pan-de-jamon", name: "Pan de Jamón", price: "$6.19", isDrink: false, legacyID: "Pan de Jamón|"),
                FestivalItem(id: "nochebuena-cocina/ponche-navideno", name: "Ponche Navideño", price: "$4.29", isDrink: true, legacyID: "Ponche Navideño|"),
                FestivalItem(id: "nochebuena-cocina/3-daughters-brewing-3-kings-cake-hard-cider", name: "3 Daughters Brewing 3 Kings Cake Hard Cider", price: "$6.25/$9.75", isDrink: true, alcohol: .always)
            ]
        ),
        FestivalBooth(
            id: "joffreys-coffee-and-tea-company", area: "Throughout the Park", name: "Joffrey's Coffee & Tea Company",
            location: nil, mapNumber: nil,
            note: "A different latte at each of four Joffrey's locations, hot or iced: $7.49 non-alcoholic or $15.99 spirited. The Festival Passport lists only the non-alcoholic lattes; the spirited prices are from the full menus.", legacyName: nil,
            items: [
                FestivalItem(id: "joffreys-coffee-and-tea-company/mallow-drop-latte@the-american-adventure", name: "Mallow Drop Latte", price: "$7.49 non-alcoholic or $15.99 with Baileys, hot or iced", isDrink: true, alcohol: .optional, servedAt: "The American Adventure", legacyID: "Mallow Drop Latte|The American Adventure"),
                FestivalItem(id: "joffreys-coffee-and-tea-company/sugar-sleigh-bells-latte@world-discovery", name: "Sugar Sleigh Bells Latte", price: "$7.49 non-alcoholic or $15.99 with Baileys, hot or iced", isDrink: true, alcohol: .optional, servedAt: "Near Guardians of the Galaxy: Cosmic Rewind", legacyID: "Sugar Sleigh Bells Latte|World Discovery"),
                FestivalItem(id: "joffreys-coffee-and-tea-company/candy-cane-latte@near-disney-traders", name: "Candy Cane Latte", price: "$7.49 non-alcoholic or $15.99 with Baileys, hot or iced", isDrink: true, alcohol: .optional, servedAt: "Near Disney Traders", legacyID: "Candy Cane Latte|Near Disney Traders"),
                FestivalItem(id: "joffreys-coffee-and-tea-company/berry-merry-snowball-latte@between-united-kingdom-and-canada", name: "Berry Merry Snowball Latte", price: "$7.49 non-alcoholic or $15.99 with Grey Goose vodka, hot or iced", isDrink: true, alcohol: .optional, servedAt: "Between United Kingdom and Canada")
            ]
        )
    ]
}
