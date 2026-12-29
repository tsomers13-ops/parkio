// ColorContrastTests.swift — every colour that carries words, measured from its real
// values against the surfaces it is used on, in light and dark mode.

import SwiftUI
import XCTest
@testable import Parkio

final class ColorContrastTests: XCTestCase {

    private typealias RGB = [Double]

    private func rgb(_ color: Color, dark: Bool) -> RGB {
        let trait = UITraitCollection(userInterfaceStyle: dark ? .dark : .light)
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        UIColor(color).resolvedColor(with: trait).getRed(&r, green: &g, blue: &b, alpha: &a)
        XCTAssertEqual(a, 1, "a see-through colour can't be measured on its own")
        return [Double(r), Double(g), Double(b)]
    }

    private func luminance(_ c: RGB) -> Double {
        let l = c.map { $0 <= 0.04045 ? $0 / 12.92 : pow(($0 + 0.055) / 1.055, 2.4) }
        return 0.2126 * l[0] + 0.7152 * l[1] + 0.0722 * l[2]
    }

    /// WCAG contrast ratio, 1 to 21.
    private func contrast(_ a: RGB, _ b: RGB) -> Double {
        let (x, y) = (luminance(a), luminance(b))
        return (max(x, y) + 0.05) / (min(x, y) + 0.05)
    }

    private func tint(_ color: RGB, _ amount: Double, over base: RGB) -> RGB {
        zip(color, base).map { $0 * amount + $1 * (1 - amount) }
    }

    private func check(_ name: String, _ color: RGB, on surface: RGB, _ where_: String, atLeast target: Double,
                       file: StaticString = #filePath, line: UInt = #line) {
        let ratio = contrast(color, surface)
        XCTAssertGreaterThanOrEqual(ratio, target, "\(name) on \(where_) is \(String(format: "%.2f", ratio)):1",
                                    file: file, line: line)
    }

    func testTheRulerIsRight() {
        XCTAssertEqual(contrast([0, 0, 0], [1, 1, 1]), 21, accuracy: 0.01)
        // #767676 on white is the well-known edge of 4.5:1.
        XCTAssertEqual(contrast([0x76 / 255.0, 0x76 / 255.0, 0x76 / 255.0], [1, 1, 1]), 4.54, accuracy: 0.01)
    }

    func testTextIsReadableOnThePageAndOnCards() {
        for dark in [false, true] {
            for (name, color) in [("textPrimary", AppColor.textPrimary), ("textSecondary", AppColor.textSecondary),
                                  ("textTertiary", AppColor.textTertiary)] {
                for (place, surface) in [("background", AppColor.background), ("card", AppColor.card)] {
                    check(name, rgb(color, dark: dark), on: rgb(surface, dark: dark),
                          "\(place), \(dark ? "dark" : "light")", atLeast: 4.5)
                }
            }
            // Status pills are drawn on the skeleton grey.
            check("textSecondary", rgb(AppColor.textSecondary, dark: dark), on: rgb(AppColor.skeleton, dark: dark),
                  "skeleton, \(dark ? "dark" : "light")", atLeast: 4.5)
        }
    }

    func testStatusWaitAndTagColoursAreReadableOnTheirOwnTint() {
        var colors: [(String, Color)] = [
            ("brandPrimary", AppColor.brandPrimary), ("brandGoldDeep", AppColor.brandGoldDeep),
            ("success", AppColor.success), ("warning", AppColor.warning), ("error", AppColor.error),
            ("blue", AppColor.blue), ("purple", AppColor.purple), ("pink", AppColor.pink),
            ("brown", AppColor.brown), ("gray", AppColor.gray), ("indigo", AppColor.indigo),
            // By name: outside a view, Color.accentColor is the system blue.
            ("the app tint", Color("AccentColor")),
        ]
        // A ride takes the accent of the park, checked below.
        for type in MyDayItemType.allCases where type != .ride { colors.append(("the \(type.label) icon", type.color)) }
        for minutes in [5, 25, 40, 55, 90] { colors.append(("a \(minutes) minute wait", AppColor.waitColor(minutes: minutes))) }
        for dark in [false, true] {
            for (name, color) in colors {
                let c = rgb(color, dark: dark)
                for (place, surface) in [("background", AppColor.background), ("card", AppColor.card)] {
                    let base = rgb(surface, dark: dark), mode = dark ? "dark" : "light"
                    check(name, c, on: base, "\(place), \(mode)", atLeast: 4.5)
                    check(name, c, on: tint(c, 0.12, over: base), "its tint on \(place), \(mode)", atLeast: 4.5)
                }
            }
        }
    }

    /// The Best Next Ride card, the park chips and the buttons on them.
    func testEveryParksAccentIsReadableInBothModes() {
        for park in Park.allCases {
            for dark in [false, true] {
                let mode = dark ? "dark" : "light"
                let accent = rgb(park.accentColor, dark: dark), tinted = rgb(park.accentBackground, dark: dark)
                for (place, base) in [("background", rgb(AppColor.background, dark: dark)),
                                      ("card", rgb(AppColor.card, dark: dark)), ("the park's tinted card", tinted)] {
                    check("\(park.shortName) accent", accent, on: base, "\(place), \(mode)", atLeast: 4.5)
                    check("\(park.shortName) accent", accent, on: tint(accent, 0.11, over: base),
                          "its tint on \(place), \(mode)", atLeast: 4.5)
                }
                for (name, color) in [("textPrimary", AppColor.textPrimary), ("textSecondary", AppColor.textSecondary),
                                      ("success", AppColor.success), ("error", AppColor.error)] {
                    check(name, rgb(color, dark: dark), on: tinted, "\(park.shortName)'s tinted card, \(mode)", atLeast: 4.5)
                }
            }
        }
    }

    func testWhiteTextIsReadableOnEveryFill() {
        var fills: [(String, Color)] = [
            ("brandFill", AppColor.brandFill), ("accentFill", AppColor.accentFill),
            ("successFill", AppColor.successFill), ("pinkFill", AppColor.pinkFill),
        ]
        for park in Park.allCases { fills.append(("\(park.shortName) fill", park.accentFill)) }
        for type in MyDayItemType.allCases { fills.append(("\(type.label) fill", type.fill(accent: AppColor.accentFill))) }
        for (name, fill) in fills {
            let light = rgb(fill, dark: false)
            XCTAssertEqual(light, rgb(fill, dark: true), "\(name) must not change with the mode: the text on it is always white")
            check("white", [1, 1, 1], on: light, name, atLeast: 4.5)
        }
    }

    /// The chosen day is a large white number on a circle of the tint; the arrows are the tint on the card.
    func testCalendarsAreReadable() {
        var tints: [(String, Color)] = [("the app's calendar", AppColor.calendarTint)]
        for park in Park.allCases { tints.append(("\(park.shortName)'s calendar", park.calendarTint)) }
        for dark in [false, true] {
            for (name, color) in tints {
                let c = rgb(color, dark: dark), mode = dark ? "dark" : "light"
                check("white", [1, 1, 1], on: c, "\(name), \(mode)", atLeast: 3)
                check(name, c, on: rgb(AppColor.card, dark: dark), "card, \(mode)", atLeast: 3)
            }
        }
    }

    /// An empty bar is only its track, so its edge has to show how long it is.
    func testAnEmptyProgressBarIsVisible() {
        for dark in [false, true] {
            check("trackEdge", rgb(AppColor.trackEdge, dark: dark), on: rgb(AppColor.card, dark: dark),
                  "card, \(dark ? "dark" : "light")", atLeast: 3)
        }
    }

    func testStarsAreVisible() {
        for dark in [false, true] {
            for surface in [AppColor.background, AppColor.card] {
                check("starGold", rgb(AppColor.starGold, dark: dark), on: rgb(surface, dark: dark),
                      dark ? "dark" : "light", atLeast: 3)
            }
        }
    }
}
