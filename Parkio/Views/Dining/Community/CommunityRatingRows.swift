// CommunityRatingRows.swift — "My Rating" and "All Ratings", the one public
// rating a guest gives a restaurant, festival item or ride.
//
//   My Rating:   ☆☆☆☆☆      tap → a list of 0.0 – 5.0 in half steps
//   All Ratings: ★★★½☆  3.6 (12)
//
// Every rating is public: there is no separate private star any more. Picking a
// value from the list saves it straight away (CommunityRatingViewModel.choose),
// and "0.0 - No Rating" takes it back where the server allows that (festival
// items and rides; a restaurant rating can be changed but not removed).

import SwiftUI

struct CommunityRatingRows: View {

    let model: CommunityRatingViewModel
    let accentColor: Color

    @State private var isChoosing = false
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.sm) {
            if dynamicTypeSize.isAccessibilitySize {
                // Each label above its stars: side by side, the words were left with room
                // for one letter a line.
                VStack(alignment: .leading, spacing: AppSpacing.xs) {
                    rowLabel("My Rating:")
                    myRatingButton
                    rowLabel("All Ratings:")
                        .padding(.top, AppSpacing.xs)
                    allRatings
                }
            } else {
                Grid(alignment: .leading, horizontalSpacing: AppSpacing.sm, verticalSpacing: AppSpacing.xs) {
                    GridRow {
                        rowLabel("My Rating:").fixedSize()
                        myRatingButton
                    }
                    GridRow {
                        rowLabel("All Ratings:").fixedSize()
                        allRatings
                    }
                }
            }
            statusLine
        }
    }

    private func rowLabel(_ text: String) -> some View {
        Text(text)
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(AppColor.textPrimary)
            .accessibilityHidden(true)
    }

    // MARK: - My Rating

    private var isReady: Bool {
        switch model.load {
        case .idle, .loading: return false
        default:              return true
        }
    }

    private var myRatingButton: some View {
        Button {
            AppHaptic.light()
            isChoosing = true
        } label: {
            RatingStarStrip(rating: model.displayedOverall ?? 0, font: .title3, color: AppColor.starGold)
                .frame(minHeight: 44, alignment: .leading)
                .contentShape(Rectangle())
        }
        .buttonStyle(.borderless)
        .disabled(!isReady)
        .accessibilityLabel("My rating")
        .accessibilityValue(model.displayedOverall.map { "\(RatingText.stars($0)) out of 5" } ?? "not rated")
        .accessibilityHint("Shows a list of ratings to choose from")
        .accessibilityIdentifier("parkio.rating.mine")
        .popover(isPresented: $isChoosing) {
            RatingChoiceList(
                current: model.displayedOverall,
                noRatingEnabled: model.canChooseNoRating
            ) { choice in
                isChoosing = false
                Task { await model.choose(choice) }
            }
            .presentationCompactAdaptation(.popover)
        }
    }

    // MARK: - All Ratings

    @ViewBuilder
    private var allRatings: some View {
        switch model.load {
        case .rated(let aggregate):
            FlowRow(spacing: AppSpacing.xs) {
                RatingStarStrip(rating: Self.halfStep(aggregate.overallAverage), font: .subheadline,
                                color: AppColor.starGold)
                Text("\(Self.oneDecimal(aggregate.overallAverage)) (\(aggregate.ratingCount))")
                    .font(.subheadline)
                    .foregroundStyle(AppColor.textSecondary)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(
                "All ratings, \(Self.oneDecimal(aggregate.overallAverage)) out of 5, "
                + "from \(aggregate.ratingCount) \(aggregate.ratingCount == 1 ? "rating" : "ratings")"
            )
            .accessibilityIdentifier("parkio.rating.all")

        case .zero:
            FlowRow(spacing: AppSpacing.xs) {
                RatingStarStrip(rating: 0, font: .subheadline, color: AppColor.starGold)
                Text("No ratings yet")
                    .font(.subheadline)
                    .foregroundStyle(AppColor.textSecondary)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("All ratings, no ratings yet")
            .accessibilityIdentifier("parkio.rating.all")

        case .unavailable:
            // Never zero stars: unavailable is not the same as unrated.
            Text("Ratings aren't available right now")
                .font(.caption)
                .foregroundStyle(AppColor.textTertiary)
                .accessibilityIdentifier("parkio.rating.all")

        case .idle, .loading:
            Text("Loading…")
                .font(.caption)
                .foregroundStyle(AppColor.textTertiary)
                .accessibilityIdentifier("parkio.rating.all")
        }
    }

    // MARK: - Status

    @ViewBuilder
    private var statusLine: some View {
        if model.isSaving {
            Text("Saving…")
                .font(.caption)
                .foregroundStyle(AppColor.textSecondary)
        } else if model.form == .failure, let message = model.formErrorMessage {
            Text(message)
                .font(.caption)
                .foregroundStyle(AppColor.error)
                .fixedSize(horizontal: false, vertical: true)
        } else if let confirmation = model.confirmation {
            Text(confirmation.text)
                .font(.caption.weight(.semibold))
                .foregroundStyle(accentColor)
                .accessibilityIdentifier("parkio.community.confirmation")
        }
    }

    // MARK: - Formatting

    private static func halfStep(_ average: Double?) -> Double {
        ((average ?? 0) * 2).rounded() / 2
    }

    private static func oneDecimal(_ average: Double?) -> String {
        String(format: "%.1f", average ?? 0)
    }
}

// MARK: - Star strip

/// Five stars drawn for a value in half steps. Decoration only: the caller
/// gives the accessible label.
struct RatingStarStrip: View {
    let rating: Double
    var font: Font = .body
    var color: Color = AppColor.starGold

    var body: some View {
        HStack(spacing: 2) {
            ForEach(1...5, id: \.self) { star in
                Image(systemName: StarSymbol.name(star: star, rating: rating))
                    .font(font)
                    .foregroundStyle(rating >= Double(star) - 0.5 ? color : AppColor.textTertiary)
            }
        }
        // Pictures don't wrap or shrink: five at the largest text size are as wide as a small
        // iPhone's card, and beside a label they pushed the whole page past the screen's edge.
        .dynamicTypeSize(...DynamicTypeSize.accessibility3)
        .accessibilityHidden(true)
    }
}

// MARK: - The list of values

/// "0.0 - No Rating", then 0.5 … 5.0, each with its stars, and a checkmark on
/// the current value. Shown in a popover anchored to the My Rating stars.
struct RatingChoiceList: View {

    /// The value now shown as the guest's rating; nil when not rated.
    let current: Double?
    /// False for a rated restaurant: its rating can be changed but not removed.
    let noRatingEnabled: Bool
    let choose: (Double?) -> Void

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    static let values: [Double] = Array(stride(from: 0.5, through: 5.0, by: 0.5))

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                row(nil)
                ForEach(Self.values, id: \.self) { value in
                    row(value)
                }
            }
            .padding(.vertical, AppSpacing.sm)
        }
        .frame(width: dynamicTypeSize.isAccessibilitySize ? 340 : 300)
        // Flexible, not fixed: when the screen has less room than the whole list,
        // the list shrinks and scrolls from the top. A fixed height larger than
        // the popover was centred in it, which cut off "No Rating".
        .frame(minHeight: 0, idealHeight: 500, maxHeight: 500)
        .accessibilityIdentifier("parkio.rating.choices")
    }

    private func row(_ value: Double?) -> some View {
        let isCurrent = value == current
        let isDisabled = value == nil && !noRatingEnabled
        return Button {
            if !isCurrent { choose(value) }
        } label: {
            HStack(spacing: AppSpacing.sm) {
                Text(value.map { String(format: "%.1f", $0) } ?? "0.0")
                    .font(.body.monospacedDigit())
                    .foregroundStyle(AppColor.textPrimary)
                if !dynamicTypeSize.isAccessibilitySize {
                    Text("-")
                        .foregroundStyle(AppColor.textSecondary)
                }
                if let value {
                    RatingStarStrip(rating: value, font: .title3, color: AppColor.starGold)
                        // Decoration beside the number, which does grow: five larger
                        // stars would not fit the popover.
                        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                } else {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("No Rating")
                            .font(.body)
                            .foregroundStyle(AppColor.textPrimary)
                        if isDisabled {
                            Text("Restaurant ratings can be changed but not removed")
                                .font(.caption2)
                                .foregroundStyle(AppColor.textTertiary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
                Spacer(minLength: AppSpacing.sm)
                if isCurrent {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.title3)
                        .foregroundStyle(AppColor.success)
                        .accessibilityHidden(true)
                }
            }
            .padding(.horizontal, AppSpacing.md)
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        // The Button is already one accessible element; its label replaces the
        // text and star pictures inside it. (Wrapping it in a new element hid
        // the disabled state from VoiceOver and from UI tests.)
        .accessibilityLabel(value.map { "\(RatingText.stars($0)) stars" } ?? "No rating")
        .accessibilityHint(isDisabled ? "Restaurant ratings can be changed but not removed" : "")
        .accessibilityAddTraits(isCurrent ? [.isSelected] : [])
        .accessibilityIdentifier("parkio.rating.option\(value.map { RatingText.stars($0) } ?? "0")")
        .opacity(isDisabled ? 0.45 : 1)
        .disabled(isDisabled)
    }
}
