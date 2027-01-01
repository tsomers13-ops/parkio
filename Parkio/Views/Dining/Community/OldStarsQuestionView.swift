// OldStarsQuestionView.swift — "Share the star ratings you've already saved?"
//
// Shown once, by OldStarsSharing, to a guest whose stars were private until 1.0.10.

import SwiftUI

struct OldStarsQuestionView: View {
    let count: Int
    let onShare: () -> Void
    let onKeep: () -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: AppSpacing.lg) {
                Text("Share the star ratings you've already saved?")
                    .font(.title2.bold())
                    .foregroundStyle(AppColor.textPrimary)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("parkio.oldStars.title")

                Text("You have \(count) star \(count == 1 ? "rating" : "ratings") from an earlier version of Parkio that only you can see. If you share \(count == 1 ? "it, it counts" : "them, they count") in the averages other guests see, without your name.")
                    .foregroundStyle(AppColor.textPrimary)

                VStack(alignment: .leading, spacing: AppSpacing.md) {
                    point("lock.fill", "Your notes, photos and visit dates are never shared.")
                    point("pencil", "You can change a shared restaurant rating later, but not remove it.")
                    point("iphone", "If you keep them private, they stay on this phone. Parkio won't ask again.")
                    point("star.fill", "New ratings you give are shared either way.")
                }

                VStack(spacing: AppSpacing.sm) {
                    button("Share my stars", foreground: .white, background: AppColor.brandFill, action: onShare)
                        .accessibilityIdentifier("parkio.oldStars.share")
                    button("Keep them private", foreground: AppColor.textPrimary, background: AppColor.card, action: onKeep)
                        .accessibilityIdentifier("parkio.oldStars.keep")
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, AppSpacing.screenEdge)
            .padding(.top, AppSpacing.xxl)
            .padding(.bottom, AppSpacing.lg)
        }
        .background(AppColor.background.ignoresSafeArea())
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
    }

    private func point(_ symbol: String, _ text: String) -> some View {
        Label {
            Text(text).foregroundStyle(AppColor.textSecondary)
        } icon: {
            Image(systemName: symbol).foregroundStyle(AppColor.textSecondary)
        }
        .font(.subheadline)
    }

    private func button(_ title: String, foreground: Color, background: Color,
                        action: @escaping () -> Void) -> some View {
        Button {
            AppHaptic.light()
            action()
        } label: {
            Text(title)
                .font(.headline)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
                .padding(.vertical, AppSpacing.md)
                .foregroundStyle(foreground)
                .background(background, in: RoundedRectangle(cornerRadius: AppRadius.md))
        }
        .buttonStyle(.plain)
    }
}

#Preview {
    OldStarsQuestionView(count: 3, onShare: {}, onKeep: {})
}
