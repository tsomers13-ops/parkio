// AppLayout.swift — Design token layer
// The layout pieces that keep a screen usable at the accessibility text sizes
// and a small button easy to hit. None of them changes anything at the default size.

import SwiftUI

// MARK: - AdaptiveStack

/// Side by side; one under the other, from the leading edge, at the accessibility text
/// sizes, where two columns leave room for a few letters each.
struct AdaptiveStack<Content: View>: View {
    var alignment: VerticalAlignment = .center
    var spacing: CGFloat = AppSpacing.sm
    /// Between the pieces once they are stacked.
    var stackedSpacing: CGFloat? = nil
    @ViewBuilder let content: () -> Content

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: stackedSpacing ?? spacing))
            : AnyLayout(HStackLayout(alignment: alignment, spacing: spacing))
        layout { content() }
    }
}

/// The gap in an `AdaptiveStack` that pushes the next piece to the far edge. Gone once
/// the pieces are stacked, where it would only add height.
struct AdaptiveSpacer: View {
    var minLength: CGFloat? = nil

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        if !dynamicTypeSize.isAccessibilitySize { Spacer(minLength: minLength) }
    }
}

// MARK: - FlowRow

/// A row of pills or tags that carries on in the next line when the width runs out.
/// A pill wider than the whole row gets the row's width, so its text can wrap.
struct FlowRow: Layout {
    var spacing: CGFloat = AppSpacing.sm
    var lineSpacing: CGFloat = AppSpacing.xs

    private struct Line {
        var items: [(index: Int, size: CGSize)] = []
        var width: CGFloat = 0
        var height: CGFloat = 0
    }

    private func lines(in width: CGFloat, _ subviews: Subviews) -> [Line] {
        var lines = [Line()]
        for index in subviews.indices {
            let ideal = subviews[index].sizeThatFits(.unspecified)
            let size = ideal.width > width
                ? subviews[index].sizeThatFits(ProposedViewSize(width: width, height: nil))
                : ideal
            // Views that draw nothing take no space.
            if size.width == 0 { continue }
            let last = lines.count - 1
            if !lines[last].items.isEmpty, lines[last].width + spacing + size.width > width {
                lines.append(Line(items: [(index, size)], width: size.width, height: size.height))
            } else {
                lines[last].width += (lines[last].items.isEmpty ? 0 : spacing) + size.width
                lines[last].height = max(lines[last].height, size.height)
                lines[last].items.append((index, size))
            }
        }
        return lines
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let lines = lines(in: proposal.width ?? .infinity, subviews)
        return CGSize(
            width: lines.map(\.width).max() ?? 0,
            height: lines.map(\.height).reduce(0, +) + lineSpacing * CGFloat(max(0, lines.count - 1))
        )
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var y = bounds.minY
        for line in lines(in: proposal.width ?? .infinity, subviews) {
            var x = bounds.minX
            for item in line.items {
                subviews[item.index].place(
                    at: CGPoint(x: x, y: y + (line.height - item.size.height) / 2),
                    proposal: ProposedViewSize(item.size)
                )
                x += item.size.width + spacing
            }
            y += line.height + lineSpacing
        }
    }
}

// MARK: - Tap area

/// At least 44 by 44 points around the middle of what is drawn.
struct MinimumTapArea: Shape {
    static let side: CGFloat = 44

    func path(in rect: CGRect) -> Path {
        let width = max(rect.width, Self.side), height = max(rect.height, Self.side)
        return Path(CGRect(x: rect.midX - width / 2, y: rect.midY - height / 2, width: width, height: height))
    }
}

extension View {
    /// Makes a small control answer to taps in a 44 by 44 point area without drawing it, or
    /// laying it out, any bigger. Goes on the button's label.
    func minimumTapArea() -> some View {
        contentShape([.interaction, .accessibility], MinimumTapArea())
    }
}

// MARK: - Progress track

/// The unfilled part of a progress bar. The fill is drawn on top of it.
struct ProgressTrack: View {
    let height: CGFloat

    var body: some View {
        Capsule()
            .fill(AppColor.track)
            .overlay(Capsule().strokeBorder(AppColor.trackEdge, lineWidth: 1))
            .frame(height: height)
    }
}
