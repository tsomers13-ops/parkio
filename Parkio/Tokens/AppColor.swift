// AppColor.swift — Design token layer
// All hex values live here. No hex anywhere else in the project.
//
// Dark Mode
// ─────────
// Every surface and text token now has a Light and a Dark variant.
// The adaptive Color(light:dark:) initialiser uses UIColor's dynamicProvider
// so the correct value is resolved at render time, reacting to both the
// system setting and any .preferredColorScheme() override applied at the root.
//
// Colours that carry words or a meaningful icon come in two values, one per mode, so
// they can be read on the page, on a card and on their own pale tint in both. The
// vivid originals live on as `…Fill`, for shapes: buttons under white text, map pins,
// the wait legend.
//
// Contrast (WCAG), checked by ColorContrastTests
// ──────────────────────────────────────────────
//   text and status colours: at least 4.5:1 on background, card and a 12% tint of themselves
//   white on a `…Fill` that takes white text: at least 4.5:1
//   stars, and icons that mean something: at least 3:1
//   decoration (chevrons, hairlines): no target, nothing depends on it

import SwiftUI
import UIKit

// MARK: - UIColor hex helper (private — only used to build adaptive tokens below)

private extension UIColor {
    convenience init(hex: String) {
        let hex = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: hex).scanHexInt64(&int)
        let a, r, g, b: UInt64
        switch hex.count {
        case 3:  (a, r, g, b) = (255, (int >> 8) * 17, (int >> 4 & 0xF) * 17, (int & 0xF) * 17)
        case 6:  (a, r, g, b) = (255, int >> 16, int >> 8 & 0xFF, int & 0xFF)
        case 8:  (a, r, g, b) = (int >> 24, int >> 16 & 0xFF, int >> 8 & 0xFF, int & 0xFF)
        default: (a, r, g, b) = (255, 0, 0, 0)
        }
        self.init(
            red:   Double(r) / 255,
            green: Double(g) / 255,
            blue:  Double(b) / 255,
            alpha: Double(a) / 255
        )
    }
}

// MARK: - Color initialisers

extension Color {
    /// Hex initialiser — preserved for the waitColor inline literal below.
    init(hex: String) {
        self.init(UIColor(hex: hex))
    }

    /// This colour with `amount` of another in it (0 to 1), in sRGB.
    func mixed(with other: Color, by amount: Double) -> Color {
        func rgb(_ color: Color, _ trait: UITraitCollection) -> [CGFloat] {
            var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
            UIColor(color).resolvedColor(with: trait).getRed(&r, green: &g, blue: &b, alpha: &a)
            return [r, g, b, a]
        }
        return Color(UIColor { trait in
            let a = rgb(self, trait), b = rgb(other, trait), t = CGFloat(amount)
            return UIColor(red: a[0] + (b[0] - a[0]) * t, green: a[1] + (b[1] - a[1]) * t,
                           blue: a[2] + (b[2] - a[2]) * t, alpha: a[3])
        })
    }

    /// Adaptive initialiser. The UIColor dynamicProvider resolves the hex at
    /// render time, responding correctly to .preferredColorScheme() overrides
    /// as well as the device-level setting.
    init(light: String, dark: String) {
        self.init(UIColor { trait in
            trait.userInterfaceStyle == .dark
                ? UIColor(hex: dark)
                : UIColor(hex: light)
        })
    }
}

// MARK: - Token namespace

enum AppColor {

    // ── Brand ──────────────────────────────────────────────────────────────────

    /// Brand blue for words and icons.
    static let brandPrimary  = Color(light: "#1C4DFF", dark: "#8AA3FF")
    /// Brand blue under white text, in both modes.
    static let brandFill     = Color(hex: "#1F4FFF")
    /// The app tint (the AccentColor asset) under white text, in both modes.
    static let accentFill    = Color(hex: "#1C59BA")
    static let brandGold     = Color(hex: "#FFC83D")   // decorative only
    /// Gold for words: price signs, Lightning Lane labels.
    static let brandGoldDeep = Color(light: "#835F08", dark: "#E8A90E")
    /// Gold for rating stars, which are shapes and can stay brighter than words.
    static let starGold      = Color(light: "#B8860B", dark: "#E8A90E")

    // ── Surfaces ───────────────────────────────────────────────────────────────
    // Light: warm-cream page / pure-white card / system-grey skeleton loader
    // Dark : iOS standard dark base / elevated surface / subtly lighter surface

    static let background = Color(light: "#FFF8E7", dark: "#1C1C1E")
    static let card       = Color(light: "#FFFFFF", dark: "#2C2C2E")
    static let skeleton   = Color(light: "#E5E5EA", dark: "#3A3A3C")
    /// The unfilled part of a progress bar.
    static let track      = Color(light: "#E5E5EA", dark: "#545458")
    /// The line around it, which shows how long the bar is while it is still empty.
    static let trackEdge  = Color(light: "#8E8E93", dark: "#8E8E93")

    // ── Text ───────────────────────────────────────────────────────────────────

    static let textPrimary   = Color(light: "#1C1C1E", dark: "#F2F2F7")
    /// Also readable on `skeleton`, which status pills use.
    static let textSecondary = Color(light: "#66666B", dark: "#A6A6AB")
    static let textTertiary  = Color(light: "#717176", dark: "#98989D")
    /// Chevrons and other marks nobody needs to read. Never for words.
    static let decoration    = Color(light: "#AEAEB2", dark: "#7C7C80")

    // ── Status: words and icons ────────────────────────────────────────────────
    static let success    = Color(light: "#1E7434", dark: "#34C759")
    static let warning    = Color(light: "#915800", dark: "#FF9F0A")   // amber — offline / stale
    static let error      = Color(light: "#C50B00", dark: "#FF8078")   // semantic name
    static let alert      = error                                      // legacy alias → prefer error
    static let waitOrange = Color(light: "#AC4400", dark: "#FF8A3D")

    // ── Tags and icons in the system colours ───────────────────────────────────
    static let blue   = Color(light: "#0061CB", dark: "#5DAAFF")
    static let purple = Color(light: "#9728D0", dark: "#CC90EA")
    static let pink   = Color(light: "#C50026", dark: "#FF7C95")
    static let brown  = Color(light: "#796246", dark: "#BAA487")
    static let gray   = Color(light: "#65656A", dark: "#A7A7AA")
    static let indigo = Color(light: "#5856D6", dark: "#A3A1FF")

    /// The app tint for a calendar, whose chosen day is a white number on a circle of this
    /// colour: dark enough for the number and light enough for the arrows on a dark card.
    static let calendarTint = Color(light: "#1C59BA", dark: "#5184D5")

    /// Map pins with a white symbol and no wait to show, in both modes.
    static let pinGray     = Color(hex: "#6E6E73")
    /// Map pins for a closed ride, in both modes.
    static let pinClosed   = Color(hex: "#8E8E93")
    /// Green under white text, in both modes.
    static let successFill = Color(hex: "#1E7434")
    /// Amber under dark text, in both modes.
    static let warningFill = Color(hex: "#FF9F0A")
    /// Pink under white text, in both modes.
    static let pinkFill    = Color(hex: "#C50026")

    // ── Wait band colours (§10) ────────────────────────────────────────────────

    /// For the wait written out as words or numbers.
    static func waitColor(minutes: Int) -> Color {
        switch minutes {
        case 0...15:  return success
        case 16...30: return Color(light: "#855F00", dark: "#FFC83D")
        case 31...45: return waitOrange
        case 46...60: return Color(light: "#BA3200", dark: "#FF8254")
        default:      return error
        }
    }

    /// The vivid band colours, for shapes: map pins and the wait legend.
    static func waitFill(minutes: Int) -> Color {
        switch minutes {
        case 0...15:  return Color(hex: "#34C759")
        case 16...30: return brandGold
        case 31...45: return Color(hex: "#FF8A3D")
        case 46...60: return Color(hex: "#FF6B35")
        default:      return Color(hex: "#FF453A")
        }
    }

    static func waitLabel(minutes: Int) -> String {
        switch minutes {
        case 0...15:  return "Short"
        case 16...30: return "Moderate"
        case 31...45: return "Long"
        case 46...60: return "Very long"
        default:      return "Extreme"
        }
    }
}
