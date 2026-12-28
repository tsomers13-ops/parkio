// FestivalItemType.swift — the three kinds of item on a festival menu, and
// the one place a booth's items are sorted into them. The festival list's booth
// cards and the map's booth sheet both use `booth.itemsByType`, so they cannot
// drift apart.

import Foundation

/// Food, drinks without alcohol (including drinks that come with an optional
/// spirited version) and drinks that always contain alcohol, in menu order.
enum FestivalItemType: CaseIterable, Hashable, Sendable {
    case food, drinks, alcohol

    var title: String {
        switch self {
        case .food:    return "Food"
        case .drinks:  return "Drinks"
        case .alcohol: return "Drinks with alcohol"
        }
    }

    /// Only the alcohol group carries a 21+ tag on its heading.
    var isTwentyOnePlus: Bool { self == .alcohol }

    var identifier: String {
        switch self {
        case .food:    return "food"
        case .drinks:  return "drinks"
        case .alcohol: return "alcohol"
        }
    }
}

struct FestivalItemGroup: Identifiable, Equatable, Sendable {
    let type: FestivalItemType
    let items: [FestivalItem]

    var id: String { type.identifier }
}

extension FestivalItem {
    /// Drinks with `.none` or `.optional` alcohol are "Drinks" (so a non-alcoholic
    /// drink with a spirited version stays there and keeps its "21+ option" tag);
    /// only `.always` is "Drinks with alcohol". Anything that isn't a drink is food.
    var type: FestivalItemType {
        guard isDrink else { return .food }
        return alcohol == .always ? .alcohol : .drinks
    }
}

extension FestivalBooth {
    /// The booth's items under Food, Drinks and Drinks with alcohol, in that order.
    /// Items keep the menu's order inside a group and empty groups are left out.
    var itemsByType: [FestivalItemGroup] {
        FestivalItemType.allCases.compactMap { type in
            let matching = items.filter { $0.type == type }
            return matching.isEmpty ? nil : FestivalItemGroup(type: type, items: matching)
        }
    }
}
