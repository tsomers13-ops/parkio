// WalkGuidanceCard.swift — Floating card with estimated walk time to selected ride.
//
// Shown when:
//   • A ride is selected
//   • User location is known
//   • Routed walking distance ≤ 400 m (proximity is .nearby or .moderate)
//   • Bottom sheet is NOT at .full
//
// Layout:
//   Icon | Ride name (line 1) · distance
//        | Walk estimate (line 2)   — or "You're here" when distance < 50 m
//
// Distance and time come directly from the active MKDirections walking route.
//
// Caller responsibilities:
//   • Evaluate the visibility conditions before rendering this view.
//   • Position the card above the bottom sheet using appropriate bottom padding.
//   • Apply a .transition so entrance/exit is animated.
//
// This view reads nothing from the environment. All inputs are explicit.

import SwiftUI
import CoreLocation

// MARK: - WalkGuidanceCard

struct WalkGuidanceCard: View {

    let rideName:  String
    let route: WalkingRoute
    let proximity: RideProximity

    // MARK: - Derived

    /// Distance < 50 m — treat as "arrived".
    private var isArrived: Bool { route.distance < 50 }

    private var iconName: String {
        isArrived ? "mappin.circle.fill" : proximity.walkIcon
    }

    private var iconColor: Color {
        isArrived ? AppColor.success : Color.accentColor
    }

    // MARK: - Body

    var body: some View {
        HStack(spacing: 10) {
            // ── Icon ────────────────────────────────────────────────────────────
            Image(systemName: iconName)
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(iconColor)
                .frame(width: 24)

            // ── Text block ───────────────────────────────────────────────────────
            VStack(alignment: .leading, spacing: 2) {
                Text(rideName)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(AppColor.textPrimary)
                    .lineLimit(1)

                if isArrived {
                    Text("You're here")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(AppColor.success)
                } else {
                    Text("\(route.formattedDistance) · ~\(route.estimatedMinutes) min walk")
                        .font(.caption)
                        .foregroundStyle(AppColor.textSecondary)
                }
            }

            Spacer(minLength: 0)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.08), lineWidth: 0.5)
        }
        .shadow(color: .black.opacity(0.10), radius: 10, x: 0, y: 4)
    }
}

// MARK: - Preview

#Preview("WalkGuidanceCard") {
    VStack(spacing: 16) {
        WalkGuidanceCard(rideName: "Space Mountain", route: .preview(distance: 32), proximity: .nearby)
        WalkGuidanceCard(rideName: "Haunted Mansion", route: .preview(distance: 210), proximity: .moderate)
        WalkGuidanceCard(rideName: "Tiana's Bayou Adventure", route: .preview(distance: 380), proximity: .moderate)
        WalkGuidanceCard(rideName: "Pirates of Caribbean", route: .preview(distance: 95), proximity: .nearby)
    }
    .padding(24)
    .background(Color(.systemGroupedBackground))
}

private extension WalkingRoute {
    static func preview(distance: CLLocationDistance) -> WalkingRoute {
        WalkingRoute(
            distance: distance,
            expectedTravelTime: max(60, distance / 1.2),
            coordinates: []
        )
    }
}
