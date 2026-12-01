// StarRatingView.swift — Reusable 1–5 star rating control, in half steps.
//
// Usage:
//   Interactive:    StarRatingView(rating: $rating)
//   Display-only:  StarRatingView(rating: .constant(3.5), interactive: false)
//
// Tapping the left half of a star gives N − 0.5, the right half N; a rating is
// kept to the nearest half star.
//
// Accessibility: presents as a Slider to VoiceOver so ratings are still
// adjustable without tapping individual stars.

import SwiftUI

// MARK: - StarRatingView

/// Which SF Symbol a star shows for a rating: full, left half, or empty.
enum StarSymbol {
    static func name(star: Int, rating: Double) -> String {
        if rating >= Double(star) { return "star.fill" }
        if rating >= Double(star) - 0.5 { return "star.leadinghalf.filled" }
        return "star"
    }
}

struct StarRatingView: View {
    @Binding var rating: Double

    /// SF Symbol size for each star.
    var starFont: Font = .title2

    /// Fill colour for selected stars. Defaults to system yellow.
    var activeColor: Color = Color.yellow

    /// When false, tap gestures are ignored (display-only mode).
    var interactive: Bool = true

    @State private var widths: [Int: CGFloat] = [:]

    private func starWidth(for star: Int) -> CGFloat { widths[star] ?? 24 }

    var body: some View {
        HStack(spacing: AppSpacing.sm) {
            ForEach(1...5, id: \.self) { star in
                let symbol = StarSymbol.name(star: star, rating: rating)
                Image(systemName: symbol)
                    .font(starFont)
                    .foregroundStyle(symbol == "star" ? AppColor.textTertiary : activeColor)
                    .contentShape(Rectangle())
                    .onTapGesture { location in
                        guard interactive else { return }
                        AppHaptic.selection()
                        // The left half of a star is a half step; star 1 has none.
                        let isLeftHalf = location.x < starWidth(for: star) / 2
                        withAnimation(AppMotion.quick) {
                            rating = (isLeftHalf && star > 1) ? Double(star) - 0.5 : Double(star)
                        }
                    }
                    .background(GeometryReader { proxy in
                        Color.clear.preference(key: StarWidthKey.self, value: [star: proxy.size.width])
                    })
            }
        }
        .onPreferenceChange(StarWidthKey.self) { widths = $0 }
        // Accessibility: expose as a slider so VoiceOver users can swipe to adjust.
        .accessibilityRepresentation {
            Slider(
                value: Binding(
                    get: { rating },
                    set: { rating = RatingText.clampedHalfStep($0) }
                ),
                in: 1...5,
                step: 0.5
            )
            .accessibilityLabel("\(RatingText.stars(rating)) out of 5 stars")
        }
    }
}

private struct StarWidthKey: PreferenceKey {
    static let defaultValue: [Int: CGFloat] = [:]
    static func reduce(value: inout [Int: CGFloat], nextValue: () -> [Int: CGFloat]) {
        value.merge(nextValue()) { $1 }
    }
}
