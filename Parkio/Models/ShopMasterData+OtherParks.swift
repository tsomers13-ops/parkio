// ShopMasterData+OtherParks.swift — shops at Disneyland, Disney California Adventure,
// Magic Kingdom and Animal Kingdom. EPCOT and Hollywood Studios are in ShopMasterData.swift.
//
// Checked December 31, 2026 against Disney's own shop directories and each shop's own page
// (name, land, opening hours, no closure notice). The directories leave some open shops
// out, so a missing entry there isn't proof; those shops carry a note saying what was used.
//
// Left out on purpose:
//   • Main Street Confectionery (Magic Kingdom) and South Seas Traders (Disneyland): already
//     in the app under Dining, and a place is never in both.
//   • Agrabah Bazaar (Magic Kingdom): a snack stand and seating area now.
//   • Big Al's (Magic Kingdom): closed for good in May 2026.
//   • Enchanted Chamber (Disneyland): not in Disney's directory, and nothing recent shows it open.
//   • Pressed coins, collectible medallions and mystery pin capsules: guides, not shops.
//
// Map pins: only where a source gives the shop its own coordinate. Everything else stays off
// the map; nothing is estimated.

import Foundation

extension ShopMasterData {

    // MARK: Disneyland

    static let disneyland: [MasterShop] = [

        // ── Main Street, U.S.A. ───────────────────────────────────────────
        MasterShop("20th Century Music Company", park: .disneyland, land: "Main Street, U.S.A.",
                   category: .specialty,
                   editorial: ShoppingMetadata(merchandiseFocus: ["Pins and lanyards", "Disney soundtracks"])),
        MasterShop("Candy Palace and Candy Kitchen", park: .disneyland, land: "Main Street, U.S.A.",
                   category: .foodConfectionery, tier: .notable,
                   editorial: ShoppingMetadata(notableFor: "Candy is made in a glass-walled kitchen you can watch from the shop.",
                                               merchandiseFocus: ["Candy", "Caramel apples", "Toffee"])),
        MasterShop("Crystal Arts", park: .disneyland, land: "Main Street, U.S.A.",
                   category: .specialty,
                   editorial: ShoppingMetadata(merchandiseFocus: ["Crystal and glass", "Engraving"])),
        MasterShop("Disney Showcase", park: .disneyland, land: "Main Street, U.S.A.",
                   category: .generalMerchandise,
                   editorial: ShoppingMetadata(merchandiseFocus: ["Seasonal apparel", "Souvenirs", "Custom T-shirts"])),
        MasterShop("Disneyana", park: .disneyland, land: "Main Street, U.S.A.",
                   category: .specialty, tier: .notable,
                   editorial: ShoppingMetadata(notableFor: "Gallery of original and limited-edition Disney art.",
                                               merchandiseFocus: ["Paintings and sculptures", "Character sketches"])),
        MasterShop("Emporium", park: .disneyland, land: "Main Street, U.S.A.",
                   category: .generalMerchandise,
                   editorial: ShoppingMetadata(merchandiseFocus: ["Ears and hats", "Apparel", "Toys and plush", "Pins"])),
        MasterShop("The Mad Hatter", park: .disneyland, land: "Main Street, U.S.A.",
                   category: .specialty,
                   editorial: ShoppingMetadata(merchandiseFocus: ["Mickey ears", "Hats"])),
        MasterShop("Main Street Magic Shop", park: .disneyland, land: "Main Street, U.S.A.",
                   category: .specialty,
                   editorial: ShoppingMetadata(merchandiseFocus: ["Magic tricks", "Playing cards", "Puzzles"])),
        MasterShop("New Century Jewelry", park: .disneyland, land: "Main Street, U.S.A.",
                   category: .specialty,
                   editorial: ShoppingMetadata(merchandiseFocus: ["Jewelry", "Handbags", "Watches"])),
        MasterShop("Plaza Point", park: .disneyland, land: "Main Street, U.S.A.",
                   category: .specialty, tier: .notable,
                   editorial: ShoppingMetadata(notableFor: "Holiday shop that is open all year.",
                                               merchandiseFocus: ["Ornaments", "Holiday decor"])),
        MasterShop("Silhouette Studio", park: .disneyland, land: "Main Street, U.S.A.",
                   category: .specialty, tier: .notable,
                   editorial: ShoppingMetadata(notableFor: "Portraits cut by hand, with a frame if you want one.",
                                               merchandiseFocus: ["Hand-cut silhouette portraits"])),

        // ── Adventureland ─────────────────────────────────────────────────
        // Not in Disney's shop directory. Its own page has it open, with hours, and Disney's
        // Adventureland page names it (December 2026).
        MasterShop("Adventureland Bazaar", park: .disneyland, land: "Adventureland",
                   category: .generalMerchandise,
                   editorial: ShoppingMetadata(merchandiseFocus: ["Apparel", "Accessories", "Gifts"])),

        // ── New Orleans Square ────────────────────────────────────────────
        MasterShop("Cristal d'Orleans", park: .disneyland, land: "New Orleans Square",
                   category: .specialty,
                   editorial: ShoppingMetadata(merchandiseFocus: ["Etched crystal", "Figurines", "Personalized glass"])),
        MasterShop("Eudora's Chic Boutique Featuring Tiana's Gourmet Secrets", park: .disneyland, land: "New Orleans Square",
                   category: .specialty,
                   editorial: ShoppingMetadata(merchandiseFocus: ["Housewares", "Apparel", "Art and gifts"])),
        MasterShop("La Mascarade d'Orleans", park: .disneyland, land: "New Orleans Square",
                   category: .specialty,
                   editorial: ShoppingMetadata(merchandiseFocus: ["Pandora jewelry", "Disney Parks charms"])),
        // Not mapped: Disney ties it to the Haunted Mansion but doesn't say it is in the same building.
        MasterShop("Madame Leota's Somewhere Beyond", park: .disneyland, land: "New Orleans Square",
                   category: .attractionMerchandise, tier: .notable,
                   editorial: ShoppingMetadata(notableFor: "Haunted Mansion shop.",
                                               merchandiseFocus: ["Haunted Mansion", "The Nightmare Before Christmas"])),
        MasterShop("Mlle. Antoinette's Parfumerie", park: .disneyland, land: "New Orleans Square",
                   category: .specialty,
                   editorial: ShoppingMetadata(merchandiseFocus: ["Perfume", "Cosmetics and skin care"])),
        MasterShop("Pieces of Eight", park: .disneyland, land: "New Orleans Square",
                   category: .specialty),
        // No page of its own. It was a seating area from March to July 2026 and is a shop again
        // (WDW News Today, July 2026). Disney's December 2026 merchandise page names it.
        MasterShop("Port Royal Curios & Curiosities", park: .disneyland, land: "New Orleans Square",
                   category: .specialty,
                   editorial: ShoppingMetadata(merchandiseFocus: ["Seasonal merchandise"])),

        // ── Bayou Country ─────────────────────────────────────────────────
        MasterShop("Louis' Critter Club", park: .disneyland, land: "Bayou Country",
                   category: .attractionMerchandise,
                   editorial: ShoppingMetadata(merchandiseFocus: ["Princess Tiana", "Apparel", "Home decor"])),
        MasterShop("Pooh Corner", park: .disneyland, land: "Bayou Country",
                   category: .specialty,
                   editorial: ShoppingMetadata(merchandiseFocus: ["Winnie the Pooh", "Fudge and caramel apples"])),
        MasterShop("Ray's Berets", park: .disneyland, land: "Bayou Country",
                   category: .specialty,
                   editorial: ShoppingMetadata(merchandiseFocus: ["Hats", "Apparel", "Toys"])),

        // ── Frontierland ──────────────────────────────────────────────────
        MasterShop("Pioneer Mercantile", park: .disneyland, land: "Frontierland",
                   category: .generalMerchandise,
                   editorial: ShoppingMetadata(merchandiseFocus: ["Western wear", "Souvenirs", "Bagged gemstones"])),
        MasterShop("Westward Ho Trading Company", park: .disneyland, land: "Frontierland",
                   category: .specialty,
                   editorial: ShoppingMetadata(merchandiseFocus: ["Pins", "Pin trading"])),

        // ── Fantasyland ───────────────────────────────────────────────────
        MasterShop("Bibbidi Bobbidi Boutique", park: .disneyland, land: "Fantasyland",
                   category: .specialty, tier: .destination,
                   editorial: ShoppingMetadata(notableFor: "Princess and knight makeovers for children.",
                                               merchandiseFocus: ["Makeovers", "Costumes"])),
        MasterShop("Fairy Tale Treasures", park: .disneyland, land: "Fantasyland",
                   category: .specialty,
                   editorial: ShoppingMetadata(merchandiseFocus: ["Disney Princess", "Frozen"])),
        MasterShop("\"it's a small world\" Toy Shop", park: .disneyland, land: "Fantasyland",
                   category: .attractionMerchandise,
                   editorial: ShoppingMetadata(merchandiseFocus: ["Toys and plush", "Ear headbands"])),
        MasterShop("The Mad Hatter", park: .disneyland, land: "Fantasyland",
                   category: .specialty,
                   editorial: ShoppingMetadata(merchandiseFocus: ["Mickey ears", "Tiaras", "Hats"])),
        // No page on Disney's site. The Disney Parks Blog named it as a place to buy a new collection
        // in April 2026, and no closure was found (December 2026).
        MasterShop("Merlin's Marvelous Miscellany", park: .disneyland, land: "Fantasyland",
                   category: .specialty),

        // ── Mickey's Toontown ─────────────────────────────────────────────
        // Not in Disney's shop directory. Its own page has it open, with hours (December 2026).
        MasterShop("EngineEar Souvenirs", park: .disneyland, land: "Mickey's Toontown",
                   category: .attractionMerchandise,
                   editorial: ShoppingMetadata(merchandiseFocus: ["Embroidery", "Personalized hats"])),

        // ── Tomorrowland ──────────────────────────────────────────────────
        MasterShop("Little Green Men Store Command", park: .disneyland, land: "Tomorrowland",
                   category: .specialty,
                   editorial: ShoppingMetadata(merchandiseFocus: ["Toy Story", "Kids' clothing"])),
        MasterShop("The Star Trader", park: .disneyland, land: "Tomorrowland",
                   category: .generalMerchandise,
                   editorial: ShoppingMetadata(merchandiseFocus: ["Star Wars", "Disneyland keepsakes", "Toys and plush"])),
        MasterShop("TomorrowLanding", park: .disneyland, land: "Tomorrowland",
                   category: .specialty,
                   editorial: ShoppingMetadata(merchandiseFocus: ["Pins", "Pin trading"])),

        // ── Star Wars: Galaxy's Edge ──────────────────────────────────────
        MasterShop("Black Spire Outfitters", park: .disneyland, land: "Star Wars: Galaxy's Edge",
                   category: .generalMerchandise,
                   editorial: ShoppingMetadata(merchandiseFocus: ["Robes", "Star Wars apparel"])),
        MasterShop("Black Spire Surplus", park: .disneyland, land: "Star Wars: Galaxy's Edge",
                   category: .specialty,
                   editorial: ShoppingMetadata(merchandiseFocus: ["Imperial and Rebel gear", "Helmets", "Jackets and patches"])),
        MasterShop("Creature Stall", park: .disneyland, land: "Star Wars: Galaxy's Edge",
                   category: .specialty,
                   editorial: ShoppingMetadata(merchandiseFocus: ["Creature toys"])),
        MasterShop("Dok-Ondar's Den of Antiquities", park: .disneyland, land: "Star Wars: Galaxy's Edge",
                   category: .specialty, tier: .destination,
                   editorial: ShoppingMetadata(notableFor: "Rotating collection of in-universe Star Wars artifacts and lightsabers.",
                                               merchandiseFocus: ["Legacy lightsabers", "Kyber crystals", "Collectibles"])),
        MasterShop("Droid Depot", park: .disneyland, land: "Star Wars: Galaxy's Edge",
                   category: .specialty, tier: .destination,
                   editorial: ShoppingMetadata(notableFor: "Build your own astromech droid.",
                                               merchandiseFocus: ["Custom droids", "Model kits", "Toys"])),
        MasterShop("Jewels of Bith", park: .disneyland, land: "Star Wars: Galaxy's Edge",
                   category: .specialty,
                   editorial: ShoppingMetadata(merchandiseFocus: ["Pins", "Accessories", "Apparel"])),
        // In Disney's shop directory and its 2026 Galaxy's Edge fact sheet; its own page gives no hours.
        MasterShop("Resistance Supply", park: .disneyland, land: "Star Wars: Galaxy's Edge",
                   category: .specialty,
                   editorial: ShoppingMetadata(merchandiseFocus: ["Resistance gear"])),
        MasterShop("Savi's Workshop - Handbuilt Lightsabers", park: .disneyland, land: "Star Wars: Galaxy's Edge",
                   category: .specialty, tier: .destination,
                   editorial: ShoppingMetadata(notableFor: "Build your own lightsaber; Disney strongly encourages booking ahead.",
                                               merchandiseFocus: ["Custom lightsabers", "Kyber crystals"])),
        MasterShop("Toydarian Toymaker", park: .disneyland, land: "Star Wars: Galaxy's Edge",
                   category: .specialty,
                   editorial: ShoppingMetadata(merchandiseFocus: ["Handmade toys", "Games"])),
    ]

    // MARK: Disney California Adventure

    static let californiaAdventure: [MasterShop] = [

        // ── Buena Vista Street ────────────────────────────────────────────
        MasterShop("Elias & Co.", park: .californiaAdventure, land: "Buena Vista Street",
                   category: .generalMerchandise,
                   editorial: ShoppingMetadata(merchandiseFocus: ["Apparel", "Jewelry", "Accessories"])),
        MasterShop("Julius Katz & Sons", park: .californiaAdventure, land: "Buena Vista Street",
                   category: .specialty,
                   editorial: ShoppingMetadata(merchandiseFocus: ["Home decor", "Kitchenware", "Pins"])),
        MasterShop("Kingswell Shop", park: .californiaAdventure, land: "Buena Vista Street",
                   category: .specialty,
                   editorial: ShoppingMetadata(merchandiseFocus: ["Embroidery", "Hats and ears", "Pet accessories"])),
        MasterShop("Oswald's", park: .californiaAdventure, land: "Buena Vista Street",
                   category: .generalMerchandise,
                   editorial: ShoppingMetadata(merchandiseFocus: ["Oswald the Lucky Rabbit", "Souvenirs", "Apparel"])),
        MasterShop("Trolley Treats", park: .californiaAdventure, land: "Buena Vista Street",
                   category: .foodConfectionery, tier: .notable,
                   editorial: ShoppingMetadata(notableFor: "Freshly made sweets.",
                                               merchandiseFocus: ["Fudge", "Toffee", "Caramel apples"])),

        // ── Hollywood Land ────────────────────────────────────────────────
        MasterShop("Gone Hollywood", park: .californiaAdventure, land: "Hollywood Land",
                   category: .generalMerchandise),
        MasterShop("Off the Page", park: .californiaAdventure, land: "Hollywood Land",
                   category: .specialty, tier: .notable,
                   editorial: ShoppingMetadata(notableFor: "Collectibles and animation art, with character art sketched live.",
                                               merchandiseFocus: ["Artwork", "Figurines", "Pins"])),
        // In Disney's shop directory with no page of its own, so no land or hours from Disney.
        // Land from Duchess of Disneyland (updated October 2026).
        MasterShop("Studio Store", park: .californiaAdventure, land: "Hollywood Land",
                   category: .generalMerchandise,
                   editorial: ShoppingMetadata(merchandiseFocus: ["Apparel", "Hats", "Toys"])),

        // ── Avengers Campus ───────────────────────────────────────────────
        // Not in Disney's shop directory. Its own page has it open, with hours, and Disney's
        // December 2026 merchandise page names it.
        MasterShop("Avengers Vault", park: .californiaAdventure, land: "Avengers Campus",
                   category: .specialty,
                   editorial: ShoppingMetadata(merchandiseFocus: ["Avengers replicas", "Marvel gear"])),
        MasterShop("Campus Supply Pod", park: .californiaAdventure, land: "Avengers Campus",
                   category: .specialty,
                   editorial: ShoppingMetadata(merchandiseFocus: ["Avengers Campus apparel", "Drinkware"])),
        // On the ground floor of Guardians of the Galaxy – Mission: BREAKOUT!
        MasterShop("The Collector's Warehouse", park: .californiaAdventure, land: "Avengers Campus",
                   category: .attractionMerchandise,
                   editorial: ShoppingMetadata(merchandiseFocus: ["Marvel apparel", "Comics", "Collectibles"])),
        MasterShop("WEB Suppliers", park: .californiaAdventure, land: "Avengers Campus",
                   category: .attractionMerchandise, tier: .notable,
                   editorial: ShoppingMetadata(notableFor: "Sells the Spider-Bots, which you can add upgrades to.",
                                               merchandiseFocus: ["Spider-Bots", "Web kits"])),

        // ── Cars Land ─────────────────────────────────────────────────────
        MasterShop("Radiator Springs Curios", park: .californiaAdventure, land: "Cars Land",
                   category: .specialty,
                   editorial: ShoppingMetadata(merchandiseFocus: ["Cars", "Route 66", "Pins"])),
        MasterShop("Ramone's House of Body Art", park: .californiaAdventure, land: "Cars Land",
                   category: .specialty,
                   editorial: ShoppingMetadata(merchandiseFocus: ["Car-culture apparel", "Artwork"])),
        MasterShop("Sarge's Surplus Hut", park: .californiaAdventure, land: "Cars Land",
                   category: .specialty,
                   editorial: ShoppingMetadata(merchandiseFocus: ["Cars toys", "Kids' apparel"])),

        // ── Pixar Pier ────────────────────────────────────────────────────
        // Not a candy shop now: Disney's page lists apparel, home decor, plush and toys.
        MasterShop("Bing Bong's Sweet Stuff", park: .californiaAdventure, land: "Pixar Pier",
                   category: .specialty,
                   editorial: ShoppingMetadata(merchandiseFocus: ["Pixar toys and plush", "Apparel", "Drinkware"])),
        MasterShop("Knick's Knacks", park: .californiaAdventure, land: "Pixar Pier",
                   category: .specialty,
                   editorial: ShoppingMetadata(merchandiseFocus: ["Pixar toys", "Apparel", "Hand-drawn character art"])),

        // ── Paradise Gardens Park ─────────────────────────────────────────
        MasterShop("Seaside Souvenirs", park: .californiaAdventure, land: "Paradise Gardens Park",
                   category: .generalMerchandise,
                   editorial: ShoppingMetadata(merchandiseFocus: ["Hats", "Sunglasses", "Toys"])),
        MasterShop("Sunglass Hut Kiosk", park: .californiaAdventure, land: "Paradise Gardens Park",
                   category: .specialty,
                   editorial: ShoppingMetadata(merchandiseFocus: ["Sunglasses"])),

        // ── Grizzly Peak ──────────────────────────────────────────────────
        MasterShop("Rushin' River Outfitters", park: .californiaAdventure, land: "Grizzly Peak",
                   category: .attractionMerchandise,
                   editorial: ShoppingMetadata(merchandiseFocus: ["Ponchos", "Outdoor apparel", "Hats"])),

        // ── San Fransokyo Square ──────────────────────────────────────────
        MasterShop("Pan-Pacific Pin Traders", park: .californiaAdventure, land: "San Fransokyo Square",
                   category: .specialty,
                   editorial: ShoppingMetadata(merchandiseFocus: ["Pins", "Pin trading"])),
        MasterShop("San Fransokyo Maker's Market", park: .californiaAdventure, land: "San Fransokyo Square",
                   category: .generalMerchandise,
                   editorial: ShoppingMetadata(merchandiseFocus: ["Gifts and mementos"])),

        // ── Performance Corridor ──────────────────────────────────────────
        MasterShop("Embarcadero Gifts", park: .californiaAdventure, land: "Performance Corridor",
                   category: .specialty,
                   editorial: ShoppingMetadata(merchandiseFocus: ["Pandora jewelry", "Apparel", "Accessories"])),
    ]

    // MARK: Magic Kingdom

    static let magicKingdom: [MasterShop] = [

        // ── Main Street, U.S.A. ───────────────────────────────────────────
        MasterShop("Box Office Gifts", park: .magicKingdom, land: "Main Street, U.S.A.",
                   category: .specialty,
                   editorial: ShoppingMetadata(merchandiseFocus: ["Art and collectibles", "PhotoPass"])),
        // Not in Disney's Magic Kingdom shop list. Its own page has it open, with hours (December 2026).
        MasterShop("Crystal Arts", park: .magicKingdom, land: "Main Street, U.S.A.",
                   category: .specialty),
        MasterShop("Curtain Call Collectibles", park: .magicKingdom, land: "Main Street, U.S.A.",
                   category: .generalMerchandise,
                   editorial: ShoppingMetadata(merchandiseFocus: ["Hats and ears", "Embroidery", "Toys and plush"])),
        MasterShop("Emporium", park: .magicKingdom, land: "Main Street, U.S.A.",
                   category: .generalMerchandise,
                   editorial: ShoppingMetadata(merchandiseFocus: ["Apparel", "Toys and plush", "Pins", "Candy"])),
        MasterShop("Harmony Barber Shop", park: .magicKingdom, land: "Main Street, U.S.A.",
                   category: .specialty, tier: .notable,
                   editorial: ShoppingMetadata(notableFor: "Working barber shop with a first haircut package.",
                                               merchandiseFocus: ["Haircuts", "My First Haircut package"])),
        MasterShop("Main Street Cinema", park: .magicKingdom, land: "Main Street, U.S.A.",
                   category: .generalMerchandise,
                   editorial: ShoppingMetadata(merchandiseFocus: ["Apparel", "Toys and plush", "Mickey ears"])),
        MasterShop("Uptown Jewelers", park: .magicKingdom, land: "Main Street, U.S.A.",
                   category: .specialty,
                   editorial: ShoppingMetadata(merchandiseFocus: ["Pandora charms", "Watches", "Figurines"])),

        // ── Adventureland ─────────────────────────────────────────────────
        MasterShop("Island Supply by Sunglass Hut", park: .magicKingdom, land: "Adventureland",
                   category: .specialty,
                   editorial: ShoppingMetadata(merchandiseFocus: ["Sunglasses"])),
        MasterShop("La Princesa de Cristal - Caribbean Plaza", park: .magicKingdom, land: "Adventureland",
                   category: .specialty,
                   editorial: ShoppingMetadata(merchandiseFocus: ["Crystal and blown glass", "Figurines"])),
        MasterShop("Plaza del Sol Caribe Bazaar", park: .magicKingdom, land: "Adventureland",
                   category: .specialty,
                   editorial: ShoppingMetadata(merchandiseFocus: ["Pirate gear", "Hats", "Candy"])),

        // ── Frontierland ──────────────────────────────────────────────────
        MasterShop("Critter Co-Op", park: .magicKingdom, land: "Frontierland",
                   category: .specialty,
                   editorial: ShoppingMetadata(merchandiseFocus: ["Tiana's Bayou Adventure", "Toys and plush"])),
        MasterShop("Frontier Trading Post", park: .magicKingdom, land: "Frontierland",
                   category: .specialty,
                   editorial: ShoppingMetadata(merchandiseFocus: ["Pins", "Pin trading"])),
        MasterShop("Prairie Outpost", park: .magicKingdom, land: "Frontierland",
                   category: .specialty,
                   editorial: ShoppingMetadata(merchandiseFocus: ["Hats"])),
        MasterShop("Tiana's Bayou General", park: .magicKingdom, land: "Frontierland",
                   category: .attractionMerchandise,
                   editorial: ShoppingMetadata(merchandiseFocus: ["Princess Tiana", "Toys and plush", "Treats"])),

        // ── Liberty Square ────────────────────────────────────────────────
        // Not mapped: Disney doesn't say it is in the Haunted Mansion's building.
        MasterShop("Memento Mori", park: .magicKingdom, land: "Liberty Square",
                   category: .attractionMerchandise, tier: .notable,
                   editorial: ShoppingMetadata(notableFor: "Haunted Mansion shop.",
                                               merchandiseFocus: ["Haunted Mansion"])),
        MasterShop("Ye Olde Christmas Shoppe", park: .magicKingdom, land: "Liberty Square",
                   category: .specialty, tier: .notable,
                   editorial: ShoppingMetadata(notableFor: "Holiday ornaments and decorations.",
                                               merchandiseFocus: ["Ornaments", "Stockings"])),

        // ── Fantasyland ───────────────────────────────────────────────────
        MasterShop("Bibbidi Bobbidi Boutique", park: .magicKingdom, land: "Fantasyland",
                   category: .specialty, tier: .destination,
                   editorial: ShoppingMetadata(notableFor: "Princess and knight makeovers for children.",
                                               merchandiseFocus: ["Makeovers", "Costumes"])),
        // Closed February to August 2026 for refurbishment, open again since August 21.
        MasterShop("Big Top Souvenirs", park: .magicKingdom, land: "Fantasyland",
                   category: .generalMerchandise,
                   editorial: ShoppingMetadata(merchandiseFocus: ["Souvenirs", "Kids' apparel", "Snacks and sweets"])),
        MasterShop("Bonjour! Village Gifts", park: .magicKingdom, land: "Fantasyland",
                   category: .specialty,
                   editorial: ShoppingMetadata(merchandiseFocus: ["Beauty and the Beast", "Glassware"])),
        // By the exit of Mickey's PhilharMagic.
        MasterShop("Fantasy Faire", park: .magicKingdom, land: "Fantasyland",
                   category: .attractionMerchandise,
                   editorial: ShoppingMetadata(merchandiseFocus: ["Hats and ears", "Apparel"])),
        // Next to The Many Adventures of Winnie the Pooh.
        MasterShop("Hundred Acre Goods", park: .magicKingdom, land: "Fantasyland",
                   category: .attractionMerchandise,
                   editorial: ShoppingMetadata(merchandiseFocus: ["Winnie the Pooh"])),
        MasterShop("Sir Mickey's", park: .magicKingdom, land: "Fantasyland",
                   category: .generalMerchandise,
                   editorial: ShoppingMetadata(merchandiseFocus: ["Apparel", "Costume pieces"])),

        // ── Tomorrowland ──────────────────────────────────────────────────
        MasterShop("Star Traders", park: .magicKingdom, land: "Tomorrowland",
                   category: .generalMerchandise,
                   editorial: ShoppingMetadata(merchandiseFocus: ["Apparel", "Souvenirs", "Pins"])),
        MasterShop("Store Command", park: .magicKingdom, land: "Tomorrowland",
                   category: .attractionMerchandise,
                   editorial: ShoppingMetadata(merchandiseFocus: ["Toy Story"])),
        MasterShop("Tomorrowland Launch Depot", park: .magicKingdom, land: "Tomorrowland",
                   category: .attractionMerchandise,
                   editorial: ShoppingMetadata(merchandiseFocus: ["TRON apparel", "Light-up accessories"])),
        MasterShop("Ursa's Major Minor Mart", park: .magicKingdom, land: "Tomorrowland",
                   category: .generalMerchandise,
                   editorial: ShoppingMetadata(merchandiseFocus: ["Mickey ears", "Pins", "Essentials"])),
    ]

    // MARK: Animal Kingdom

    static let animalKingdom: [MasterShop] = [

        // ── Main Entrance ─────────────────────────────────────────────────
        MasterShop("Garden Gate Gifts", park: .animalKingdom, land: "Main Entrance",
                   category: .generalMerchandise,
                   editorial: ShoppingMetadata(merchandiseFocus: ["MagicBand+", "Camera supplies", "PhotoPass"])),

        // ── Discovery Island ──────────────────────────────────────────────
        MasterShop("Discovery Trading Company", park: .animalKingdom, land: "Discovery Island",
                   category: .generalMerchandise,
                   editorial: ShoppingMetadata(merchandiseFocus: ["Disney characters", "Apparel"])),
        MasterShop("Island Mercantile", park: .animalKingdom, land: "Discovery Island",
                   category: .generalMerchandise,
                   editorial: ShoppingMetadata(merchandiseFocus: ["Apparel", "Hats"])),
        // Inside Discovery Trading Company; Disney lists the two apart.
        MasterShop("Riverside Depot", park: .animalKingdom, land: "Discovery Island",
                   category: .generalMerchandise,
                   editorial: ShoppingMetadata(merchandiseFocus: ["Toys", "Apparel", "Housewares"])),

        // ── Pandora ───────────────────────────────────────────────────────
        MasterShop("Colors of Mo'ara", park: .animalKingdom, land: "Pandora",
                   category: .specialty,
                   editorial: ShoppingMetadata(merchandiseFocus: ["Face painting", "Na'vi-style accessories"])),
        MasterShop("Windtraders", park: .animalKingdom, land: "Pandora",
                   category: .specialty, tier: .notable,
                   editorial: ShoppingMetadata(notableFor: "Avatar merchandise and Na'vi artifacts.",
                                               merchandiseFocus: ["Avatar", "Animal toys", "Science kits"])),

        // ── Africa ────────────────────────────────────────────────────────
        MasterShop("Africa Hub Cart", park: .animalKingdom, land: "Africa",
                   category: .generalMerchandise),
        MasterShop("Kilimanjaro Safaris Cart", park: .animalKingdom, land: "Africa",
                   category: .attractionMerchandise,
                   editorial: ShoppingMetadata(merchandiseFocus: ["Safari keepsakes", "Plush", "Pins"])),
        MasterShop("Mariya's Souvenirs", park: .animalKingdom, land: "Africa",
                   category: .specialty,
                   editorial: ShoppingMetadata(merchandiseFocus: ["The Lion King", "Toys", "Pins"])),
        MasterShop("Mombasa Marketplace", park: .animalKingdom, land: "Africa",
                   category: .specialty, tier: .notable,
                   editorial: ShoppingMetadata(notableFor: "Imported African art, crafts and wine.",
                                               merchandiseFocus: ["African crafts", "Wine", "Musical instruments"])),
        MasterShop("Ziwani Traders", park: .animalKingdom, land: "Africa",
                   category: .specialty,
                   editorial: ShoppingMetadata(merchandiseFocus: ["Animal plush", "Hats", "Ostrich eggs"])),
        // The coordinate is ThemeParks.wiki's own entity for this shop (it files it under restaurants).
        // Disney lists it as a shop, so it is here and not in Dining.
        MasterShop("Zuri's Sweets Shop", park: .animalKingdom, land: "Africa",
                   category: .foodConfectionery, map: 3,
                   entityId: "859a02c9-5d54-49fa-a85c-0a6318d4986b",
                   editorial: ShoppingMetadata(merchandiseFocus: ["Sweets"])),

        // ── Asia ──────────────────────────────────────────────────────────
        // Not mapped: Disney's page doesn't say it is Expedition Everest's exit shop.
        MasterShop("Serka Zong Bazaar", park: .animalKingdom, land: "Asia",
                   category: .attractionMerchandise,
                   editorial: ShoppingMetadata(merchandiseFocus: ["Yeti", "Himalayan goods"])),
    ]
}
