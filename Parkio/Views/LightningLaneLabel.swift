// LightningLaneLabel.swift — the one static "Multi Pass" / "Single Pass" label.
//
// Used on the attractions list, the Home cards and the map sheet so they look the same.
// It comes only from the ride's static tier (LightningLaneTable) — never from live
// availability, return times, prices or a sold-out state. Draws nothing for `.none`.

import SwiftUI

struct LightningLaneLabel: View {
    let tier: LightningLaneTier
    /// 10 pt at the default text size, growing with the caption beside it.
    @ScaledMetric(relativeTo: .caption) private var size: CGFloat = 10

    init(tier: LightningLaneTier) { self.tier = tier }

    /// By the ride's stableID (Ride.id / marker id).
    init(stableID: String) {
        self.tier = RideMasterData.lightningLaneByStableID[stableID] ?? .none
    }

    var body: some View {
        if let label = tier.rowLabel {
            Text(label)
                .font(.system(size: size, weight: .semibold))
                .foregroundStyle(AppColor.brandGoldDeep)
                .padding(.horizontal, 6)
                .padding(.vertical, 2)
                .background(AppColor.brandGold.opacity(0.16), in: Capsule())
                .fixedSize()
                .accessibilityLabel("Lightning Lane \(label)")
                .accessibilityIdentifier("parkio.attraction.lightningLane")
        }
    }
}
