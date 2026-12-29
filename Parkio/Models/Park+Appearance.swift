//
//  Park+Appearance.swift
//  Parkio
//
//  Presentation-only members of `Park`, split out of Park.swift so the core
//  model stays Foundation-only and can be compiled by the macOS content
//  exporter (Tools/DiningExporter). App behavior is unchanged.
//

import SwiftUI

extension Park {
    /// Each park gets its own accent color — design system §3 (Phase 2).
    /// For words, icons and pale tints: readable on the page, a card, `accentBackground`
    /// and its own tint, in both modes (ColorContrastTests). White text goes on `accentFill`.
    var accentColor: Color {
        switch self {
        case .magicKingdom:        return Color(light: "#1C4CFC", dark: "#9AB0FF")  // Royal blue
        case .epcot:               return Color(light: "#096A97", dark: "#42BDF4")  // Sky blue
        case .hollywoodStudios:    return Color(light: "#BB1824", dark: "#F29BA1")  // Studio red
        case .animalKingdom:       return Color(light: "#2D6A4F", dark: "#71C39E")  // Forest green
        case .disneyland:          return Color(light: "#7635E7", dark: "#C3A5F7")  // Main Street violet
        case .californiaAdventure: return Color(light: "#B9310C", dark: "#F79A81")  // Pixar orange
        }
    }

    /// The accent for a calendar, whose chosen day is a white number on a circle of this
    /// colour. On a dark card it has to work under the number and as an arrow.
    var calendarTint: Color {
        switch self {
        case .magicKingdom:        return Color(light: "#1C4CFC", dark: "#557AFF")
        case .epcot:               return Color(light: "#096A97", dark: "#188DC2")
        case .hollywoodStudios:    return Color(light: "#BB1824", dark: "#E84C58")
        case .animalKingdom:       return Color(light: "#2D6A4F", dark: "#4B9172")
        case .disneyland:          return Color(light: "#7635E7", dark: "#9A67F1")
        case .californiaAdventure: return Color(light: "#B9310C", dark: "#E4542E")
        }
    }

    /// The same accent under white text (filled buttons, selected chips), in both modes.
    var accentFill: Color {
        switch self {
        case .magicKingdom:        return Color(hex: "#1F4FFF")
        case .epcot:               return Color(hex: "#0B7EB2")
        case .hollywoodStudios:    return Color(hex: "#E42735")
        case .animalKingdom:       return Color(hex: "#2D6A4F")
        case .disneyland:          return Color(hex: "#7C3AED")
        case .californiaAdventure: return Color(hex: "#DC390E")
        }
    }

    /// Soft tinted background for park-contextual surfaces.
    var accentBackground: Color {
        switch self {
        case .magicKingdom:        return Color(light: "#EEF2FF", dark: "#35373F")
        case .epcot:               return Color(light: "#E0F5FF", dark: "#2E383E")
        case .hollywoodStudios:    return Color(light: "#FEE8E9", dark: "#3C3537")
        case .animalKingdom:       return Color(light: "#E8F5EE", dark: "#323837")
        case .disneyland:          return Color(light: "#F0EEFF", dark: "#38363E")
        case .californiaAdventure: return Color(light: "#FFF0EB", dark: "#3C3535")
        }
    }
}

// MARK: - The park whose colours the app wears

private struct TintParkKey: EnvironmentKey {
    static let defaultValue: Park? = nil
}

extension EnvironmentValues {
    /// Set beside `.tint(park.accentColor)`. Views that draw with `Color.accentColor` take
    /// the matching fill from here, so a filled button stays in the park's colour too.
    var tintPark: Park? {
        get { self[TintParkKey.self] }
        set { self[TintParkKey.self] = newValue }
    }

    /// Goes under white text or a white icon.
    var accentFill: Color { tintPark?.accentFill ?? AppColor.accentFill }
    var calendarTint: Color { tintPark?.calendarTint ?? AppColor.calendarTint }
}
