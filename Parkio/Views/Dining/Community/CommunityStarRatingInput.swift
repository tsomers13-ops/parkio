// CommunityStarRatingInput.swift — 1–5 star input, in half steps, for a Community
// Rating dimension.
//
// Deliberately NOT the existing StarRatingView. That control represents itself
// to VoiceOver as a single unlabelled Slider ("3 out of 5 stars"), which is
// fine when a screen has exactly one of them — and useless here, where four
// would announce identically with nothing to say which is Taste and which is
// Value. Every value below carries its dimension in its own accessible name.
//
// Half steps, matching the backend: tapping the left half of star N gives
// N − 0.5, the right half gives N. The first star only gives 1 (there is no
// 0.5). No slider, no typing.

import SwiftUI

struct CommunityStarRatingInput: View {

    /// "Overall", "Taste", … — used in the visible label and, more importantly,
    /// in every value's accessibility label.
    let dimension: String

    /// nil means "not answered", which is a real state: optional dimensions are
    /// omitted from the submission rather than sent as zero.
    @Binding var value: Double?

    /// Optional dimensions say so, so nobody invents an opinion to proceed.
    var isOptional: Bool = false

    var accentColor: Color

    /// When set, each value gets the identifier "<prefix>star4.5" ("star5" for a
    /// whole value), so UI tests can pick an exact rating.
    var identifierPrefix: String? = nil

    private let stars = 1...5

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.sm) {

            AdaptiveStack(spacing: AppSpacing.sm, stackedSpacing: AppSpacing.xxs) {
                Text(dimension)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(AppColor.textPrimary)

                if isOptional {
                    Text("Optional")
                        .font(.caption)
                        .foregroundStyle(AppColor.textTertiary)
                }

                AdaptiveSpacer(minLength: AppSpacing.sm)

                // The value as text, so it is never carried by colour alone.
                Text(value.map { "\(RatingText.stars($0))/5" } ?? "Not rated")
                    .font(.caption)
                    .foregroundStyle(AppColor.textSecondary)
                    .accessibilityHidden(true)
            }

            HStack(spacing: AppSpacing.xs) {
                ForEach(stars, id: \.self) { star in
                    starCell(star)
                }
            }
            // One clear summary for the group, so a VoiceOver user can hear the
            // current answer without stepping through every value.
            .accessibilityElement(children: .contain)
            .accessibilityLabel(
                value.map { "\(dimension) rating: \(RatingText.stars($0)) out of 5" }
                    ?? "\(dimension) rating: not selected"
            )
        }
    }

    /// One star, 44 pt square, split into a left half (N − 0.5) and a right half
    /// (N). Star 1 is a single target, because there is no 0.5.
    private func starCell(_ star: Int) -> some View {
        let symbol = StarSymbol.name(star: star, rating: value ?? 0)
        return Image(systemName: symbol)
            .font(.title2)
            // Five of them have to share the row.
            .dynamicTypeSize(...DynamicTypeSize.accessibility2)
            .foregroundStyle(symbol == "star" ? AppColor.textTertiary : accentColor)
            .frame(minWidth: 44, minHeight: 44)
            .accessibilityHidden(true)
            .overlay {
                HStack(spacing: 0) {
                    if star > 1 { target(Double(star) - 0.5) }
                    target(Double(star))
                }
            }
    }

    private func target(_ rating: Double) -> some View {
        Button {
            AppHaptic.selection()
            withAnimation(AppMotion.quick) {
                // Tapping the current value clears it, which is the only way to
                // un-answer an optional dimension.
                value = (value == rating && isOptional) ? nil : rating
            }
        } label: {
            Color.clear.contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(dimension) rating: \(RatingText.stars(rating)) out of 5")
        .accessibilityAddTraits(value == rating ? [.isSelected] : [])
        .accessibilityIdentifier(identifierPrefix.map { "\($0)star\(RatingText.stars(rating))" } ?? "")
    }
}
