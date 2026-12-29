// EpcotArts2027Menu.swift — what the booths of the 2027 EPCOT Festival of the Arts sell.
//
// Item names, booths, plant-based marks, prices and which drinks have alcohol follow Disney
// Parks Blog's full menus and Disney World's own menu pages, both read December 29, 2026.
// The Disney Food Blog's list of the same day was checked against them and matches. Disney
// had not published a price for the Norway Cart's bolle, or a festival map, so that price
// says so and no booth has a map number or a pin yet.
//
// Bottled water and other everyday drinks on those menus are left out. Do not change or
// reuse an id: what guests save lives under it for good.

import Foundation

enum EpcotArts2027 {

    /// The id its shared ratings are filed under on parkio.info.
    static let festivalID = "epcot-festival-of-the-arts-2027"

    /// The menu with each booth's country and each dish's description filled in from
    /// `boothCountries` and `itemDescriptions` (EpcotArts2027Details.swift).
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

    private static let menuData: [FestivalBooth] = [
        FestivalBooth(
            id: "arts27-opening-bites", area: "World Celebration", name: "Opening Bites",
            location: "CommuniCore Plaza", mapNumber: nil,
            note: nil, legacyName: nil,
            items: [
                FestivalItem(id: "arts27-opening-bites/savannah-fries", name: "Savannah Fries", price: "$5.99", isDrink: false, plantBased: true),
                FestivalItem(id: "arts27-opening-bites/soft-shell-crab-slider", name: "Soft-shell Crab Slider", price: "$7.99", isDrink: false),
                FestivalItem(id: "arts27-opening-bites/enchanted-rose", name: "Enchanted Rose", price: "$6.99", isDrink: false, onTrail: true),
                FestivalItem(id: "arts27-opening-bites/von-trapp-brewing-austrian-style-export-lager", name: "von Trapp Brewing Austrian-style Export Lager", price: "$6.25/$9.75", isDrink: true, alcohol: .always),
                FestivalItem(id: "arts27-opening-bites/barrel-of-monks-saison-of-love", name: "Barrel of Monks Saison of Love", price: "$6.25/$9.75", isDrink: true, alcohol: .always),
                FestivalItem(id: "arts27-opening-bites/southern-tier-brewing-company-salted-chocolate-pretzel-stout", name: "Southern Tier Brewing Company Salted Chocolate Pretzel Stout", price: "$6.25/$9.75", isDrink: true, alcohol: .always),
                FestivalItem(id: "arts27-opening-bites/beer-flight", name: "Beer Flight", price: "$13.50", isDrink: true, alcohol: .always),
                FestivalItem(id: "arts27-opening-bites/charles-heidsieck-brut-reserve-champagne", name: "Charles Heidsieck Brut Réserve Champagne", price: "$12.00", isDrink: true, alcohol: .always)
            ]
        ),
        FestivalBooth(
            id: "arts27-connections-eatery", area: "World Celebration", name: "Connections Eatery",
            location: nil, mapNumber: nil,
            note: nil, legacyName: nil,
            items: [
                FestivalItem(id: "arts27-connections-eatery/street-corn-pizza", name: "Street Corn Pizza", price: "$12.49", isDrink: false),
                FestivalItem(id: "arts27-connections-eatery/cotton-candy-baumkuchen", name: "Cotton Candy Baumkuchen", price: "$6.49", isDrink: false),
                FestivalItem(id: "arts27-connections-eatery/frozen-agua-de-kiwi-non-alcoholic", name: "Frozen Agua de Kiwi (non-alcoholic)", price: "$5.29", isDrink: true),
                FestivalItem(id: "arts27-connections-eatery/frozen-agua-de-kiwi-with-bacardi-superior-rum", name: "Frozen Agua de Kiwi with Bacardí Superior Rum", price: "$12.50", isDrink: true, alcohol: .always)
            ]
        ),
        FestivalBooth(
            id: "arts27-connections-cafe", area: "World Celebration", name: "Connections Café",
            location: nil, mapNumber: nil,
            note: nil, legacyName: nil,
            items: [
                FestivalItem(id: "arts27-connections-cafe/figment-mochi-doughnut", name: "Figment Mochi Doughnut", price: "$5.29", isDrink: false)
            ]
        ),
        FestivalBooth(
            id: "arts27-figments-inspiration-station", area: "World Celebration", name: "Figment's Inspiration Station at The Odyssey",
            location: nil, mapNumber: nil,
            note: "Also sells the Figment popcorn bucket with rainbow popcorn, $29.99, by mobile order only and while supplies last.", legacyName: nil,
            items: [
                FestivalItem(id: "arts27-figments-inspiration-station/figment-inspiration-pop", name: "Figment Inspiration Pop", price: "$5.99", isDrink: false, onTrail: true),
                FestivalItem(id: "arts27-figments-inspiration-station/popcorn-popcorn-chicken-and-waffles", name: "Popcorn, Popcorn Chicken and Waffles", price: "$6.99", isDrink: false, onTrail: true),
                FestivalItem(id: "arts27-figments-inspiration-station/figment-frozen-imagination-lemonade", name: "Figment Frozen Imagination Lemonade", price: "$5.29", isDrink: true),
                FestivalItem(id: "arts27-figments-inspiration-station/81bay-brewing-co-canvas-red-cream-ale", name: "81Bay Brewing Co. Canvas Red Cream Ale", price: "$6.25/$9.75", isDrink: true, alcohol: .always),
                FestivalItem(id: "arts27-figments-inspiration-station/keel-farms-margarita-hard-cider", name: "Keel Farms Margarita Hard Cider", price: "$6.25/$9.75", isDrink: true, alcohol: .always),
                FestivalItem(id: "arts27-figments-inspiration-station/sun-lab-brewing-orange-slice-hazy-ipa-with-orange-and-vanilla", name: "Sun Lab Brewing Orange Slice Hazy IPA with Orange & Vanilla", price: "$6.25/$9.75", isDrink: true, alcohol: .always),
                FestivalItem(id: "arts27-figments-inspiration-station/keel-farms-blueberry-hard-cider", name: "Keel Farms Blueberry Hard Cider", price: "$6.25/$9.75", isDrink: true, alcohol: .always),
                FestivalItem(id: "arts27-figments-inspiration-station/brewdog-brewing-company-mallow-laser-quest-pineapple-hazy-ipa", name: "BrewDog Brewing Company Mallow Laser Quest Pineapple Hazy IPA", price: "$6.25/$9.75", isDrink: true, alcohol: .always),
                FestivalItem(id: "arts27-figments-inspiration-station/intracoastal-brewing-company-berry-on-canvas-blackcurrant-hard-cider", name: "Intracoastal Brewing Company Berry on Canvas Blackcurrant Hard Cider", price: "$6.25/$9.75", isDrink: true, alcohol: .always),
                FestivalItem(id: "arts27-figments-inspiration-station/beer-flight", name: "Beer Flight", price: "$13.50", isDrink: true, alcohol: .always),
                FestivalItem(id: "arts27-figments-inspiration-station/hard-cider-flight", name: "Hard Cider Flight", price: "$12.75", isDrink: true, alcohol: .always)
            ]
        ),
        FestivalBooth(
            id: "arts27-pop-eats", area: "World Celebration", name: "Pop Eats!",
            location: "walkway between World Showcase and Imagination!", mapNumber: nil,
            note: nil, legacyName: nil,
            items: [
                FestivalItem(id: "arts27-pop-eats/grilled-cheese", name: "Grilled Cheese", price: "$6.49", isDrink: false),
                FestivalItem(id: "arts27-pop-eats/croque-monsieur-inspired-grilled-cheese", name: "Croque Monsieur-inspired Grilled Cheese", price: "$7.29", isDrink: false),
                FestivalItem(id: "arts27-pop-eats/gulf-stream-brewing-company-pixel-perfect-pilsner", name: "Gulf Stream Brewing Company Pixel Perfect Pilsner", price: "$6.25/$9.75", isDrink: true, alcohol: .always)
            ]
        ),
        FestivalBooth(
            id: "arts27-swirled-showcase", area: "World Celebration", name: "Swirled Showcase",
            location: "walkway between World Showcase and Imagination!", mapNumber: nil,
            note: nil, legacyName: nil,
            items: [
                FestivalItem(id: "arts27-swirled-showcase/imagination-cone", name: "Imagination Cone", price: "$6.99", isDrink: false),
                FestivalItem(id: "arts27-swirled-showcase/passion-fruit-orange-guava-sundae", name: "Passion Fruit-Orange-Guava Sundae", price: "$6.79", isDrink: false),
                FestivalItem(id: "arts27-swirled-showcase/soft-serve-in-a-waffle-cone", name: "Soft-serve in a Waffle Cone", price: "$6.29", isDrink: false),
                FestivalItem(id: "arts27-swirled-showcase/fruity-strawberry-liquid-nitrogen-mousse", name: "Fruity Strawberry Liquid Nitrogen Mousse", price: "$5.79", isDrink: false, onTrail: true)
            ]
        ),
        FestivalBooth(
            id: "arts27-the-craftsmans-courtyard", area: "World Celebration", name: "The Craftsman's Courtyard",
            location: "walkway between World Showcase and Imagination!", mapNumber: nil,
            note: nil, legacyName: nil,
            items: [
                FestivalItem(id: "arts27-the-craftsmans-courtyard/beef-wellington-inspired-croissant-supreme", name: "Beef Wellington-inspired Croissant Supreme", price: "$9.49", isDrink: false),
                FestivalItem(id: "arts27-the-craftsmans-courtyard/cast-iron-roasted-p-e-i-mussels", name: "Cast Iron-roasted P.E.I. Mussels", price: "$7.99", isDrink: false),
                FestivalItem(id: "arts27-the-craftsmans-courtyard/crooked-can-brewing-company-rye-alchemy-rye-ipa", name: "Crooked Can Brewing Company Rye Alchemy Rye IPA", price: "$6.25/$9.75", isDrink: true, alcohol: .always),
                FestivalItem(id: "arts27-the-craftsmans-courtyard/coffee-old-fashioned-cocktail", name: "Coffee Old Fashioned Cocktail", price: "$12.00", isDrink: true, alcohol: .always)
            ]
        ),
        FestivalBooth(
            id: "arts27-the-deconstructed-dish", area: "World Discovery", name: "The Deconstructed Dish",
            location: "near Test Track", mapNumber: nil,
            note: nil, legacyName: nil,
            items: [
                FestivalItem(id: "arts27-the-deconstructed-dish/deconstructed-blt", name: "Deconstructed BLT", price: "$7.49", isDrink: false),
                FestivalItem(id: "arts27-the-deconstructed-dish/deconstructed-key-lime-pie", name: "Deconstructed Key Lime Pie", price: "$5.29", isDrink: false, onTrail: true),
                FestivalItem(id: "arts27-the-deconstructed-dish/deconstructed-breakfast-milkshake-non-alcoholic", name: "Deconstructed Breakfast Milkshake (non-alcoholic)", price: "$5.29", isDrink: true),
                FestivalItem(id: "arts27-the-deconstructed-dish/deconstructed-breakfast-milkshake-with-whiskey", name: "Deconstructed Breakfast Milkshake with whiskey", price: "$12.50", isDrink: true, alcohol: .always),
                FestivalItem(id: "arts27-the-deconstructed-dish/wicked-weed-brewing-blank-canvas-wheat-ale", name: "Wicked Weed Brewing Blank Canvas Wheat Ale", price: "$6.25/$9.75", isDrink: true, alcohol: .always)
            ]
        ),
        FestivalBooth(
            id: "arts27-sunshine-seasons", area: "World Nature", name: "Sunshine Seasons",
            location: nil, mapNumber: nil,
            note: nil, legacyName: nil,
            items: [
                FestivalItem(id: "arts27-sunshine-seasons/chocolate-passion-fruit-mickey-shaped-macaron", name: "Chocolate-Passion Fruit Mickey-shaped Macaron", price: "$6.29", isDrink: false),
                FestivalItem(id: "arts27-sunshine-seasons/red-velvet-canvas-milkshake", name: "Red Velvet Canvas Milkshake", price: "$11.49", isDrink: true)
            ]
        ),
        FestivalBooth(
            id: "arts27-fictional-victuals", area: "World Showcase", name: "Fictional Victuals",
            location: "near Disney Traders", mapNumber: nil,
            note: nil, legacyName: nil,
            items: [
                FestivalItem(id: "arts27-fictional-victuals/chapter-1-enchanted-forest-wild-boar", name: "Chapter 1: Enchanted Forest Wild Boar", price: "$8.99", isDrink: false),
                FestivalItem(id: "arts27-fictional-victuals/chapter-2-cozy-and-rustic", name: "Chapter 2: Cozy and Rustic", price: "$5.99", isDrink: false),
                FestivalItem(id: "arts27-fictional-victuals/chapter-3-magic-mirror-on-the-plate", name: "Chapter 3: Magic Mirror on the Plate", price: "$6.49", isDrink: false),
                FestivalItem(id: "arts27-fictional-victuals/cauldrons-brew-non-alcoholic", name: "Cauldron's Brew (non-alcoholic)", price: "$5.49", isDrink: true),
                FestivalItem(id: "arts27-fictional-victuals/cauldrons-brew-with-360-red-delicious-apple-vodka", name: "Cauldron's Brew with 360 Red Delicious Apple Vodka", price: "$12.50", isDrink: true, alcohol: .always),
                FestivalItem(id: "arts27-fictional-victuals/3-daughters-brewing-the-abstract-apple-dry-hard-cider", name: "3 Daughters Brewing The Abstract Apple Dry Hard Cider", price: "$6.25/$9.75", isDrink: true, alcohol: .always)
            ]
        ),
        FestivalBooth(
            id: "arts27-cocina-creativa", area: "World Showcase", name: "Cocina Creativa",
            location: "Mexico", mapNumber: nil,
            note: nil, legacyName: nil,
            items: [
                FestivalItem(id: "arts27-cocina-creativa/giant-tostada-de-carne", name: "Giant Tostada de Carne", price: "$12.00", isDrink: false),
                FestivalItem(id: "arts27-cocina-creativa/taco-de-pato", name: "Taco de Pato", price: "$8.75", isDrink: false),
                FestivalItem(id: "arts27-cocina-creativa/paleta-de-maiz-con-cajeta", name: "Paleta de Maiz con Cajeta", price: "$7.00", isDrink: false),
                FestivalItem(id: "arts27-cocina-creativa/mexican-craft-beer", name: "Mexican Craft Beer", price: "$6.50/$11.75", isDrink: true, alcohol: .always),
                FestivalItem(id: "arts27-cocina-creativa/carrot-cake-margarita", name: "Carrot Cake Margarita", price: "$16.00", isDrink: true, alcohol: .always),
                FestivalItem(id: "arts27-cocina-creativa/crystal-blue-margarita", name: "Crystal Blue Margarita", price: "$16.75", isDrink: true, alcohol: .always)
            ]
        ),
        FestivalBooth(
            id: "arts27-norway-cart", area: "World Showcase", name: "Norway Cart",
            location: "Norway", mapNumber: nil,
            note: nil, legacyName: nil,
            items: [
                FestivalItem(id: "arts27-norway-cart/hazelnut-praline-bolle", name: "Hazelnut Praline Bolle", price: "Price not published yet", isDrink: false)
            ]
        ),
        FestivalBooth(
            id: "arts27-the-painted-panda", area: "World Showcase", name: "The Painted Panda",
            location: "China", mapNumber: nil,
            note: nil, legacyName: nil,
            items: [
                FestivalItem(id: "arts27-the-painted-panda/general-tsos-chicken-shumai", name: "General Tso's Chicken Shumai", price: "$10.75", isDrink: false),
                FestivalItem(id: "arts27-the-painted-panda/char-siu-pork-bun", name: "Char Siu Pork Bun", price: "$8.75", isDrink: false),
                FestivalItem(id: "arts27-the-painted-panda/hong-kong-style-french-toast", name: "Hong Kong-style French Toast", price: "$7.25", isDrink: false),
                FestivalItem(id: "arts27-the-painted-panda/mango-coco-bubble-milk-tea", name: "Mango-Coco Bubble Milk Tea", price: "$8.95", isDrink: true),
                FestivalItem(id: "arts27-the-painted-panda/crooked-can-brewing-company-dragonfruit-lager", name: "Crooked Can Brewing Company Dragonfruit Lager", price: "$6.00/$11.00", isDrink: true, alcohol: .always),
                FestivalItem(id: "arts27-the-painted-panda/silk-river-hard-lemonade", name: "Silk River Hard Lemonade", price: "$14.50", isDrink: true, alcohol: .always),
                FestivalItem(id: "arts27-the-painted-panda/south-of-the-blue-clouds", name: "South of the Blue Clouds", price: "$14.50", isDrink: true, alcohol: .always)
            ]
        ),
        FestivalBooth(
            id: "arts27-refreshment-outpost-hosted-by-coca-cola", area: "World Showcase", name: "Refreshment Outpost Hosted by Coca-Cola",
            location: "Amani Village", mapNumber: nil,
            note: nil, legacyName: nil,
            items: [
                FestivalItem(id: "arts27-refreshment-outpost-hosted-by-coca-cola/shakshuka", name: "Shakshuka", price: "$6.49", isDrink: false, plantBased: true),
                FestivalItem(id: "arts27-refreshment-outpost-hosted-by-coca-cola/boyd-and-blair-blood-orange-cosmo", name: "Boyd & Blair Blood Orange Cosmo", price: "$12.50", isDrink: true, alcohol: .always),
                FestivalItem(id: "arts27-refreshment-outpost-hosted-by-coca-cola/ace-premium-ciders-pear-and-vanilla-still-life-hard-cider", name: "Ace Premium Ciders Pear & Vanilla Still Life Hard Cider", price: "$13.25", isDrink: true, alcohol: .always),
                FestivalItem(id: "arts27-refreshment-outpost-hosted-by-coca-cola/3-daughters-brewing-color-theory-ipa", name: "3 Daughters Brewing Color Theory IPA", price: "$13.25", isDrink: true, alcohol: .always),
                FestivalItem(id: "arts27-refreshment-outpost-hosted-by-coca-cola/ivanhoe-park-brewing-co-canvas-and-grain-czech-style-pilsner", name: "Ivanhoe Park Brewing Co. Canvas & Grain Czech-style Pilsner", price: "$13.25", isDrink: true, alcohol: .always)
            ]
        ),
        FestivalBooth(
            id: "arts27-pastoral-palate", area: "World Showcase", name: "Pastoral Palate",
            location: "Germany", mapNumber: nil,
            note: nil, legacyName: nil,
            items: [
                FestivalItem(id: "arts27-pastoral-palate/red-wine-braised-beef-short-rib", name: "Red Wine-braised Beef Short Rib", price: "$9.49", isDrink: false),
                FestivalItem(id: "arts27-pastoral-palate/black-forest-cake", name: "Black Forest Cake", price: "$5.49", isDrink: false),
                FestivalItem(id: "arts27-pastoral-palate/civil-society-brewing-perspective-kolsch", name: "Civil Society Brewing Perspective Kölsch", price: "$6.25/$9.75", isDrink: true, alcohol: .always),
                FestivalItem(id: "arts27-pastoral-palate/frozen-rose", name: "Frozen Rosé", price: "$7.25", isDrink: true, alcohol: .always),
                FestivalItem(id: "arts27-pastoral-palate/hex-vom-dasenstein-pinot-noir", name: "Hex vom Dasenstein Pinot Noir", price: "$7.00", isDrink: true, alcohol: .always)
            ]
        ),
        FestivalBooth(
            id: "arts27-sommerfest", area: "World Showcase", name: "Sommerfest",
            location: "Germany", mapNumber: nil,
            note: nil, legacyName: nil,
            items: [
                FestivalItem(id: "arts27-sommerfest/leberkassemmel-und-paprika-chips", name: "Leberkässemmel und Paprika Chips", price: "$13.29", isDrink: false),
                FestivalItem(id: "arts27-sommerfest/symphony-of-joy", name: "Symphony of Joy", price: "$13.00", isDrink: true, alcohol: .always)
            ]
        ),
        FestivalBooth(
            id: "arts27-larte-di-mangiare", area: "World Showcase", name: "L'Arte di Mangiare",
            location: "Italy", mapNumber: nil,
            note: nil, legacyName: nil,
            items: [
                FestivalItem(id: "arts27-larte-di-mangiare/caprino-e-barbabietole", name: "Caprino e Barbabietole", price: "$8.00", isDrink: false),
                FestivalItem(id: "arts27-larte-di-mangiare/panzerotto-fritto", name: "Panzerotto Fritto", price: "$8.00", isDrink: false),
                FestivalItem(id: "arts27-larte-di-mangiare/cappuccino-cheesecake", name: "Cappuccino Cheesecake", price: "$5.00", isDrink: false),
                FestivalItem(id: "arts27-larte-di-mangiare/dolomiti-rossa-birra", name: "Dolomiti Rossa Birra", price: "$7.50/$14.00", isDrink: true, alcohol: .always),
                FestivalItem(id: "arts27-larte-di-mangiare/prosecco", name: "Prosecco", price: "$12.00", isDrink: true, alcohol: .always),
                FestivalItem(id: "arts27-larte-di-mangiare/saracco-moscato-dasti", name: "Saracco Moscato d'Asti", price: "$13.00", isDrink: true, alcohol: .always),
                FestivalItem(id: "arts27-larte-di-mangiare/frozen-italian-sangria", name: "Frozen Italian Sangria", price: "$14.00", isDrink: true, alcohol: .always),
                FestivalItem(id: "arts27-larte-di-mangiare/italian-inspired-blood-orange-margarita", name: "Italian-inspired Blood Orange Margarita", price: "$15.00", isDrink: true, alcohol: .always),
                FestivalItem(id: "arts27-larte-di-mangiare/fabrizia-limoncello-spritz", name: "Fabrizia Limoncello Spritz", price: "$14.00", isDrink: true, alcohol: .always)
            ]
        ),
        FestivalBooth(
            id: "arts27-regal-eagle-smokehouse", area: "World Showcase", name: "Regal Eagle Smokehouse",
            location: "The American Adventure", mapNumber: nil,
            note: nil, legacyName: nil,
            items: [
                FestivalItem(id: "arts27-regal-eagle-smokehouse/blueberry-blush", name: "Blueberry Blush", price: "$6.29", isDrink: true)
            ]
        ),
        FestivalBooth(
            id: "arts27-the-artists-table", area: "World Showcase", name: "The Artist's Table",
            location: "The American Adventure", mapNumber: nil,
            note: nil, legacyName: nil,
            items: [
                FestivalItem(id: "arts27-the-artists-table/peppercorn-crusted-striploin", name: "Peppercorn-crusted Striploin", price: "$9.99", isDrink: false),
                FestivalItem(id: "arts27-the-artists-table/dark-chocolate-torte", name: "Dark Chocolate Torte", price: "$6.49", isDrink: false),
                FestivalItem(id: "arts27-the-artists-table/crooked-can-brewing-company-la-saison-des-couleurs", name: "Crooked Can Brewing Company La Saison des Couleurs", price: "$6.25/$9.75", isDrink: true, alcohol: .always),
                FestivalItem(id: "arts27-the-artists-table/caymus-vineyards-cabernet-sauvignon", name: "Caymus Vineyards Cabernet Sauvignon", price: "$13.00", isDrink: true, alcohol: .always)
            ]
        ),
        FestivalBooth(
            id: "arts27-block-and-hans", area: "World Showcase", name: "Block & Hans",
            location: "The American Adventure", mapNumber: nil,
            note: nil, legacyName: nil,
            items: [
                FestivalItem(id: "arts27-block-and-hans/cotton-candy-dream", name: "Cotton Candy Dream", price: "$6.59", isDrink: true)
            ]
        ),
        FestivalBooth(
            id: "arts27-funnel-cake", area: "World Showcase", name: "Funnel Cake",
            location: "The American Adventure", mapNumber: nil,
            note: nil, legacyName: nil,
            items: [
                FestivalItem(id: "arts27-funnel-cake/cherry-cola-float-funnel-cake", name: "Cherry Cola Float Funnel Cake", price: "$12.50", isDrink: false)
            ]
        ),
        FestivalBooth(
            id: "arts27-goshiki", area: "World Showcase", name: "Goshiki",
            location: "Japan", mapNumber: nil,
            note: nil, legacyName: nil,
            items: [
                FestivalItem(id: "arts27-goshiki/kawaii-monster-sando", name: "Kawaii Monster Sando", price: "$9.75", isDrink: false),
                FestivalItem(id: "arts27-goshiki/sushi-doughnut", name: "Sushi Doughnut", price: "$8.75", isDrink: false),
                FestivalItem(id: "arts27-goshiki/wagyu-bun", name: "Wagyu Bun", price: "$10.00", isDrink: false),
                FestivalItem(id: "arts27-goshiki/fried-taiyaki", name: "Fried Taiyaki", price: "$7.75", isDrink: false),
                FestivalItem(id: "arts27-goshiki/ume-ginger-ale", name: "Ume Ginger Ale", price: "$7.00", isDrink: true),
                FestivalItem(id: "arts27-goshiki/brewlando-brewing-yuzu-ginger-tripel", name: "Brewlando Brewing Yuzu-Ginger Tripel", price: "$5.75/$9.75", isDrink: true, alcohol: .always),
                FestivalItem(id: "arts27-goshiki/masu-sake-premium", name: "Masu Sake Premium", price: "$17.00", isDrink: true, alcohol: .always),
                FestivalItem(id: "arts27-goshiki/fruit-sake-flight", name: "Fruit Sake Flight", price: "$19.75", isDrink: true, alcohol: .always),
                FestivalItem(id: "arts27-goshiki/yuzu-pineapple-punch", name: "Yuzu-Pineapple Punch", price: "$8.75", isDrink: true, alcohol: .always)
            ]
        ),
        FestivalBooth(
            id: "arts27-tangierine-cafe-flavors-of-the-medina", area: "World Showcase", name: "Tangierine Café: Flavors of the Medina",
            location: "Morocco", mapNumber: nil,
            note: nil, legacyName: nil,
            items: [
                FestivalItem(id: "arts27-tangierine-cafe-flavors-of-the-medina/batbout-maamar", name: "Batbout Ma'amar", price: "$6.99", isDrink: false),
                FestivalItem(id: "arts27-tangierine-cafe-flavors-of-the-medina/ras-el-hanout-cauliflower-bowl", name: "Ras el Hanout Cauliflower Bowl", price: "$6.49", isDrink: false, plantBased: true),
                FestivalItem(id: "arts27-tangierine-cafe-flavors-of-the-medina/chermoula-chicken-hummus-bowl", name: "Chermoula Chicken Hummus Bowl", price: "$6.99", isDrink: false),
                FestivalItem(id: "arts27-tangierine-cafe-flavors-of-the-medina/spiced-flank-steak-hummus-bowl", name: "Spiced Flank Steak Hummus Bowl", price: "$7.49", isDrink: false),
                FestivalItem(id: "arts27-tangierine-cafe-flavors-of-the-medina/country-boy-brewing-cranberry-hard-cider", name: "Country Boy Brewing Cranberry Hard Cider", price: "$6.25/$9.75", isDrink: true, alcohol: .always),
                FestivalItem(id: "arts27-tangierine-cafe-flavors-of-the-medina/keel-farms-color-theory-cran-blue-hard-cider", name: "Keel Farms Color Theory Cran-Blue Hard Cider", price: "$6.25/$9.75", isDrink: true, alcohol: .always),
                FestivalItem(id: "arts27-tangierine-cafe-flavors-of-the-medina/3-daughters-brewing-brush-it-off-hard-sangria-style-cider", name: "3 Daughters Brewing Brush It Off Hard Sangria-style Cider", price: "$6.25/$9.75", isDrink: true, alcohol: .always),
                FestivalItem(id: "arts27-tangierine-cafe-flavors-of-the-medina/hard-cider-flight", name: "Hard Cider Flight", price: "$13.50", isDrink: true, alcohol: .always)
            ]
        ),
        FestivalBooth(
            id: "arts27-vibrante-and-vivido", area: "World Showcase", name: "Vibrante & Vívido",
            location: "between Morocco and France", mapNumber: nil,
            note: nil, legacyName: nil,
            items: [
                FestivalItem(id: "arts27-vibrante-and-vivido/chorizo-and-potato-empanada", name: "Chorizo and Potato Empanada", price: "$6.99", isDrink: false, onTrail: true),
                FestivalItem(id: "arts27-vibrante-and-vivido/spicy-ajiaco-soup", name: "Spicy Ajiaco Soup", price: "$5.99", isDrink: false),
                FestivalItem(id: "arts27-vibrante-and-vivido/guava-and-cheese", name: "Guava and Cheese", price: "$5.29", isDrink: false),
                FestivalItem(id: "arts27-vibrante-and-vivido/layered-berry-pina-colada-smoothie-non-alcoholic", name: "Layered Berry-Piña Colada Smoothie (non-alcoholic)", price: "$5.49", isDrink: true),
                FestivalItem(id: "arts27-vibrante-and-vivido/layered-berry-pina-colada-smoothie-with-sailor-jerry-spiced-rum", name: "Layered Berry-Piña Colada Smoothie with Sailor Jerry Spiced Rum", price: "$14.75", isDrink: true, alcohol: .always),
                FestivalItem(id: "arts27-vibrante-and-vivido/intracoastal-brewing-company-abstract-tart-sour", name: "Intracoastal Brewing Company Abstract Tart Sour", price: "$6.25/$9.75", isDrink: true, alcohol: .always)
            ]
        ),
        FestivalBooth(
            id: "arts27-lart-de-la-cuisine-francaise", area: "World Showcase", name: "L'Art de la Cuisine Française",
            location: "France", mapNumber: nil,
            note: nil, legacyName: nil,
            items: [
                FestivalItem(id: "arts27-lart-de-la-cuisine-francaise/creme-de-brie-en-petit-pain", name: "Crème de Brie en Petit Pain", price: "$10.50", isDrink: false),
                FestivalItem(id: "arts27-lart-de-la-cuisine-francaise/gateau-de-crabe-bisque-de-homard-creme-citron-et-aneth", name: "Gâteau de Crabe, Bisque de Homard, Crème Citron et Aneth", price: "$11.95", isDrink: false),
                FestivalItem(id: "arts27-lart-de-la-cuisine-francaise/gateau-et-sable-au-citron-creme-fraiche-confiture-de-myrtilles-et-violette", name: "Gâteau et Sablé au Citron, Crème Fraîche, Confiture de Myrtilles et Violette", price: "$8.95", isDrink: false),
                FestivalItem(id: "arts27-lart-de-la-cuisine-francaise/belles-eaux-pinot-noir", name: "Belles Eaux Pinot Noir", price: "$7.50", isDrink: true, alcohol: .always),
                FestivalItem(id: "arts27-lart-de-la-cuisine-francaise/charles-lafitte-brut-rose-prestige", name: "Charles Lafitte Brut Rosé Prestige", price: "$9.95", isDrink: true, alcohol: .always),
                FestivalItem(id: "arts27-lart-de-la-cuisine-francaise/frozen-french-martini", name: "Frozen French Martini", price: "$15.95", isDrink: true, alcohol: .always)
            ]
        ),
        FestivalBooth(
            id: "arts27-uk-beer-cart", area: "World Showcase", name: "UK Beer Cart",
            location: "United Kingdom", mapNumber: nil,
            note: nil, legacyName: nil,
            items: [
                FestivalItem(id: "arts27-uk-beer-cart/honey-highball", name: "Honey Highball", price: "$19.00", isDrink: true, alcohol: .always)
            ]
        ),
        FestivalBooth(
            id: "arts27-canada-popcorn-cart", area: "World Showcase", name: "Canada Popcorn Cart",
            location: "Canada", mapNumber: nil,
            note: nil, legacyName: nil,
            items: [
                FestivalItem(id: "arts27-canada-popcorn-cart/coconut-lime-cooler-non-alcoholic", name: "Coconut-Lime Cooler (non-alcoholic)", price: "$5.29", isDrink: true),
                FestivalItem(id: "arts27-canada-popcorn-cart/coconut-lime-cooler-with-parrot-bay-coconut-rum", name: "Coconut-Lime Cooler with Parrot Bay Coconut Rum", price: "$11.75", isDrink: true, alcohol: .always)
            ]
        ),
        FestivalBooth(
            id: "arts27-gourmet-landscapes", area: "World Showcase", name: "Gourmet Landscapes",
            location: "Canada", mapNumber: nil,
            note: nil, legacyName: nil,
            items: [
                FestivalItem(id: "arts27-gourmet-landscapes/wild-mushroom-risotto", name: "Wild Mushroom Risotto", price: "$9.99", isDrink: false, plantBased: true),
                FestivalItem(id: "arts27-gourmet-landscapes/citrus-braised-beet-tartare", name: "Citrus-braised Beet Tartare", price: "$5.49", isDrink: false, plantBased: true, onTrail: true),
                FestivalItem(id: "arts27-gourmet-landscapes/collective-arts-sunset-range-amber-lager", name: "Collective Arts Sunset Range Amber Lager", price: "$6.25/$9.75", isDrink: true, alcohol: .always),
                FestivalItem(id: "arts27-gourmet-landscapes/schlumberger-klassik-brut", name: "Schlumberger Klassik Brut", price: "$9.00", isDrink: true, alcohol: .always),
                FestivalItem(id: "arts27-gourmet-landscapes/orin-swift-abstract-california-red-blend", name: "Orin Swift Abstract California Red Blend", price: "$9.00", isDrink: true, alcohol: .always),
                FestivalItem(id: "arts27-gourmet-landscapes/frozen-scotch-cocktail", name: "Frozen Scotch Cocktail", price: "$15.50", isDrink: true, alcohol: .always)
            ]
        ),
        FestivalBooth(
            id: "arts27-la-poutinerie-hosted-by-air-canada", area: "World Showcase", name: "La Poutinerie Hosted by Air Canada",
            location: "near Canada", mapNumber: nil,
            note: nil, legacyName: nil,
            items: [
                FestivalItem(id: "arts27-la-poutinerie-hosted-by-air-canada/japan-ginza-district", name: "Japan: Ginza District", price: "$11.99", isDrink: false),
                FestivalItem(id: "arts27-la-poutinerie-hosted-by-air-canada/northern-lavender-slushy-non-alcoholic", name: "Northern Lavender Slushy (non-alcoholic)", price: "$6.29", isDrink: true),
                FestivalItem(id: "arts27-la-poutinerie-hosted-by-air-canada/northern-lavender-mule", name: "Northern Lavender Mule", price: "$15.00", isDrink: true, alcohol: .always)
            ]
        ),
        FestivalBooth(
            id: "arts27-deco-delights", area: "World Showcase", name: "Deco Delights",
            location: "near Port of Entry", mapNumber: nil,
            note: nil, legacyName: nil,
            items: [
                FestivalItem(id: "arts27-deco-delights/sparkling-spectacle-gateau", name: "Sparkling Spectacle Gâteau", price: "$5.99", isDrink: false, onTrail: true),
                FestivalItem(id: "arts27-deco-delights/intracoastal-brewing-company-cocoa-and-canvas-dubai-style-brown-ale", name: "Intracoastal Brewing Company Cocoa & Canvas Dubai-style Brown Ale", price: "$13.25", isDrink: true, alcohol: .always),
                FestivalItem(id: "arts27-deco-delights/3-daughters-brewing-orchard-in-color-hard-cider", name: "3 Daughters Brewing Orchard in Color Hard Cider", price: "$13.25", isDrink: true, alcohol: .always),
                FestivalItem(id: "arts27-deco-delights/boyd-and-blair-espresso-martini", name: "Boyd & Blair Espresso Martini", price: "$12.50", isDrink: true, alcohol: .always)
            ]
        ),
        FestivalBooth(
            id: "arts27-joffreys-coffee-and-tea-company", area: "Throughout the Park", name: "Joffrey's Coffee & Tea Company",
            location: nil, mapNumber: nil,
            note: "A different drink at each of four Joffrey's locations: $7.49 non-alcoholic or $15.99 spirited.", legacyName: nil,
            items: [
                FestivalItem(id: "arts27-joffreys-coffee-and-tea-company/indigo-impression-latte@the-american-adventure", name: "Indigo Impression Latte", price: "$7.49 non-alcoholic or $15.99 with Baileys", isDrink: true, alcohol: .optional, servedAt: "The American Adventure"),
                FestivalItem(id: "arts27-joffreys-coffee-and-tea-company/violet-night-latte@near-disney-traders", name: "Violet Night Latte", price: "$7.49 non-alcoholic or $15.99 with Baileys", isDrink: true, alcohol: .optional, servedAt: "Near Disney Traders"),
                FestivalItem(id: "arts27-joffreys-coffee-and-tea-company/pastel-palette-matcha@between-united-kingdom-and-canada", name: "Pastel Palette Matcha", price: "$7.49 non-alcoholic or $15.99 with Grey Goose vodka", isDrink: true, alcohol: .optional, servedAt: "Between United Kingdom and Canada"),
                FestivalItem(id: "arts27-joffreys-coffee-and-tea-company/cocoa-canvas-cold-brew@near-guardians-of-the-galaxy-cosmic-rewind", name: "Cocoa Canvas Cold Brew", price: "$7.49 non-alcoholic or $15.99 with Kahlúa", isDrink: true, alcohol: .optional, servedAt: "Near Guardians of the Galaxy: Cosmic Rewind")
            ]
        )
    ]
}
