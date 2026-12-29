// MapOverlayFilterBar.swift — Floating filter chip bar for the park map.
//
// Floats over RealMapScreen's shared MapKit ParkMapView.
//
// Toggle chips in one horizontally scrolling row, one per MapFilterState dimension:
//   "Show Ridden"   → mapVM.filters.showRidden   (false = hide ridden rides)
//   "Hide Closed"   → mapVM.filters.hideClosed   (true  = hide non-rideable rides)
//   "My Plan Only"  → mapVM.filters.planOnly     (true  = show only planned rides)
//   "< 30 Min"      → mapVM.filters.onlyLowWait  (true  = hide rides ≥ 30 min wait)
//   "Festival"      → mapVM.filters.festival     (EPCOT festival only: booth + show pins)
//
// Design:
//   • .regularMaterial pill on a fully-rounded RoundedRectangle.
//   • Chips are 32pt tall Capsule buttons, caption semibold.
//   • Selected fill adapts: near-black (light mode) / ghost-white (dark mode),
//     so white label text always passes contrast checks in both appearances.
//   • AppHaptic.selection() fires on every toggle.
//
// Caller contract:
//   Pass mapVM as a plain `let` — @Observable handles read tracking automatically.
//   @Bindable is created locally in body to produce two-way Bindings.
//   Transition is inherited from WaitTimeLegendView.transition for visual unity.

import SwiftUI

// MARK: - MapOverlayFilterBar

struct MapOverlayFilterBar: View {

    /// Plain `let` — @Observable tracks accesses without a property wrapper.
    var mapVM: MapViewModel
    /// Opens the "Find a place" sheet. When nil the Find chip is hidden.
    var onFind: (() -> Void)? = nil

    var body: some View {
        // @Bindable converts the @Observable object into a source of Bindings.
        @Bindable var vm = mapVM

        // The chips scroll sideways inside the pill instead of squeezing onto
        // two lines ("Ser-vices"), so adding a chip never crowds the row.
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                // First in the row so it is always on screen: search the park
                // by name ("Starbucks", "restroom", "Everest").
                if let onFind {
                    FindChip(action: onFind)
                }
                FilterChip(label: "Show Ridden",  isOn: $vm.filters.showRidden)
                FilterChip(label: "Hide Closed",  isOn: $vm.filters.hideClosed)
                FilterChip(label: "My Plan Only", isOn: $vm.filters.planOnly)
                FilterChip(label: "< 30 Min",     isOn: $vm.filters.onlyLowWait)

                // While an EPCOT festival with a map is on: numbered
                // booth pins and lettered show pins from the festival map board.
                if mapVM.isFestivalAvailable() {
                    FilterChip(label: "Festival", isOn: $vm.filters.festival)
                        .accessibilityIdentifier("parkio.map.festivalChip")
                }

                // Guest Services (Priority 6) — deliberately NOT a 5th FilterChip
                // toggling one master "Show Guest Services" boolean. Per the brief:
                // "a guest looking for First Aid should not have to display 30
                // restroom markers." Each category is its own independent toggle
                // inside this menu; the chip itself just opens/closes the list —
                // see MapViewModel.activeGuestServiceCategories (default empty).
                if !mapVM.availableGuestServiceCategories.isEmpty {
                    ServicesFilterChip(mapVM: mapVM)
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
        }
        // Take only the chips' height; a horizontal scroll view otherwise
        // stretches to whatever height it is offered.
        .fixedSize(horizontal: false, vertical: true)
        .background(
            .regularMaterial,
            in: RoundedRectangle(cornerRadius: AppRadius.full, style: .continuous)
        )
        .overlay {
            RoundedRectangle(cornerRadius: AppRadius.full, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.08), lineWidth: 0.5)
        }
        .shadow(color: .black.opacity(0.10), radius: 8, x: 0, y: 3)
        .dynamicTypeSize(.large ... .large)
        // Shares the same transition shape as WaitTimeLegendView so the two
        // controls enter and exit as a visual unit.
        .transition(WaitTimeLegendView.transition)
    }
}

// MARK: - FilterChip

private struct FilterChip: View {

    let label: String
    @Binding var isOn: Bool

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        Button {
            isOn.toggle()
            AppHaptic.selection()
        } label: {
            Text(label)
                .font(.caption.weight(.semibold))
                .lineLimit(1)
                .fixedSize()
                // White foreground for both selected states (light/dark fills both dark enough).
                .foregroundStyle(isOn ? Color.white : AppColor.textSecondary)
                .padding(.horizontal, 10)
                .frame(height: 32)
                .background(chipFill, in: Capsule())
                .minimumTapArea()
        }
        .buttonStyle(.plain)
        // Quick cross-fade between selected and unselected fill.
        .animation(AppMotion.quick, value: isOn)
    }

    /// Adaptive selected fill.
    /// Light mode: near-black (contrast ~7:1 with white text).
    /// Dark mode:  ghost-white at 20% opacity on dark material (still passes WCAG AA).
    /// Unselected: near-invisible tint — pill edge provides the only boundary.
    private var chipFill: Color {
        guard isOn else { return Color.primary.opacity(0.07) }
        return colorScheme == .dark
            ? Color.white.opacity(0.20)
            : Color.black.opacity(0.80)
    }
}

// MARK: - FindChip

/// Opens map search. Filled in the brand blue so it reads as an action,
/// not a filter.
private struct FindChip: View {

    let action: () -> Void

    var body: some View {
        Button {
            AppHaptic.selection()
            action()
        } label: {
            Label("Find", systemImage: "magnifyingglass")
                .font(.caption.weight(.semibold))
                .lineLimit(1)
                .fixedSize()
                .foregroundStyle(Color.white)
                .padding(.horizontal, 10)
                .frame(height: 32)
                .background(AppColor.brandFill, in: Capsule())
                .minimumTapArea()
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Find a place")
        .accessibilityHint("Search this park's map by name")
        .accessibilityIdentifier("parkio.map.findChip")
    }
}

// MARK: - ServicesFilterChip (Priority 6)
//
// Same capsule visual language as FilterChip, but opens a Menu of
// independently-toggleable Guest Service categories instead of flipping one
// boolean. "Selected" styling activates as soon as ANY category is active,
// so the chip itself gives an at-a-glance signal that something is showing.
struct ServicesFilterChip: View {
    var mapVM: MapViewModel

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        @Bindable var vm = mapVM
        let isOn = !vm.activeGuestServiceCategories.isEmpty

        Menu {
            ForEach(vm.availableGuestServiceCategories, id: \.self) { category in
                Button {
                    if vm.activeGuestServiceCategories.contains(category) {
                        vm.activeGuestServiceCategories.remove(category)
                    } else {
                        vm.activeGuestServiceCategories.insert(category)
                    }
                    AppHaptic.selection()
                } label: {
                    if vm.activeGuestServiceCategories.contains(category) {
                        Label(category.label, systemImage: "checkmark")
                    } else {
                        Text(category.label)
                    }
                }
            }
        } label: {
            Text("Services")
                .font(.caption.weight(.semibold))
                .lineLimit(1)
                .fixedSize()
                .foregroundStyle(isOn ? Color.white : AppColor.textSecondary)
                .padding(.horizontal, 10)
                .frame(height: 32)
                .background(chipFill(isOn: isOn), in: Capsule())
                .minimumTapArea()
        }
        .animation(AppMotion.quick, value: isOn)
    }

    private func chipFill(isOn: Bool) -> Color {
        guard isOn else { return Color.primary.opacity(0.07) }
        return colorScheme == .dark
            ? Color.white.opacity(0.20)
            : Color.black.opacity(0.80)
    }
}
