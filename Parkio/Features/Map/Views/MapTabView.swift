// MapTabView.swift — Root coordinator for the Maps tab.
//
// Ownership:
//   MapTabView creates and owns MapViewModel.
//   Lazily initialized on first appear so it can read @Environment(WaitTimeViewModel)
//   at creation time.
//
// Map layer:
//   RealMapScreen — the park map. It renders the shared ParkMapView (MapKit
//   Map, annotations, standard/satellite style, user location when permitted)
//   and layers the HUD (filter bar + glance bar), follow mode, bearing
//   polyline, and the location / compass buttons over it. Every park uses it.
//
// Park switching (single source of truth):
//   switchPark(to:) updates mapVM.parkId. MapViewModel's didSet handles
//   annotation reload and camera reset. Called from the single
//   .onChange(of: selectedPark).
//
// ZStack layer order in MapContentView:
//   1. RealMapScreen
//   2. Top overlay  (park selector pill strip, wait-time banner)
//   3. RideMapBottomSheetView (always on top)

import SwiftUI
import SwiftData

// MARK: - MapTabView

struct MapTabView: View {
    @Binding var selectedPark: Park

    @Environment(WaitTimeViewModel.self) private var waitTimeVM

    // Lazily initialized so waitTimeVM is available at creation time.
    @State private var mapVM: MapViewModel?
    @State private var walkingRouteModel = WalkingRouteModel()

    // SwiftData source of truth for ridden/logged state.
    @Query private var allRides: [Ride]

    var body: some View {
        Group {
            if let mapVM {
                MapContentView(
                    mapVM:        mapVM,
                    walkingRouteModel: walkingRouteModel,
                    selectedPark: $selectedPark
                )
                .onChange(of: selectedPark) { _, newPark in
                    switchPark(to: newPark, mapVM: mapVM)
                }
                .onChange(of: allRides) { _, rides in
                    mapVM.updateRiddenState(rides: rides)
                }
            } else {
                AppColor.background.ignoresSafeArea()
            }
        }
        .onAppear {
            guard mapVM == nil else {
                mapVM?.onAppear()
                return
            }
            let mVM = MapViewModel(parkId: selectedPark.backendId, waitTimeVM: waitTimeVM)
            if UITestConfiguration.showsServicePins {
                mVM.activeGuestServiceCategories = Set(GuestServiceCategory.allCases)
            }
            mapVM = mVM
            mVM.onAppear()
            mVM.updateRiddenState(rides: allRides)
        }
    }

    // MARK: - Park switch

    private func switchPark(to park: Park, mapVM: MapViewModel) {
        // MapViewModel.parkId didSet calls loadAnnotations() + resetCamera() automatically.
        mapVM.parkId = park.backendId
    }
}

// MARK: - MapContentView

/// Full map experience: park map + park selector + bottom sheet.
private struct MapContentView: View {
    let mapVM:        MapViewModel
    let walkingRouteModel: WalkingRouteModel
    @Binding var selectedPark: Park

    /// Standard (default) or satellite. Lives here, not in the map, so the
    /// toolbar toggle keeps its choice across park switches.
    @State private var mapStyle: ParkMapStyle = .standard
    /// Hold for walking-route fixes. Released when the map tab goes away so a
    /// foreground hold elsewhere can keep running.
    @State private var mapLocationHold: UUID?

    @Environment(WaitTimeViewModel.self) private var waitTimeVM
    @Environment(LocationService.self) private var locationService

    var body: some View {
        NavigationStack {
            ZStack {
                // ── Layer 1: park map ─────────────────────────────────────────────
                mapSurface

                // ── Layer 3: bottom sheet ────────────────────────────────────────
                RideMapBottomSheetView()
                    .environment(mapVM)
                    .environment(waitTimeVM)
                    .environment(walkingRouteModel)
            }
            // Park selector strip + transient wait-time banner live in a real
            // top inset (not a ZStack overlay) so the navigation bar's
            // scroll-edge effect can't hide them and map overlays start below.
            .safeAreaInset(edge: .top, spacing: 0) { topChrome }
            // Only the map itself extends under the tab bar (RealMapScreen's
            // map layer ignores the safe area). The sheet, HUD and controls
            // stay above it.
            .navigationTitle("Map")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { mapToolbar }
            .refreshable { await waitTimeVM.refresh() }
            .onAppear {
                // Location and routing belong to the map experience as a whole.
                mapVM.locationService = locationService
                if mapLocationHold == nil {
                    mapLocationHold = locationService.acquireLocationUpdates()
                }
                refreshWalkingRoute()
            }
            .onDisappear {
                if let hold = mapLocationHold {
                    locationService.releaseLocationUpdates(hold)
                    mapLocationHold = nil
                }
                walkingRouteModel.cancel()
            }
            .onChange(of: mapVM.selectedRideId) { _, _ in
                refreshWalkingRoute()
            }
            // A fresh Core Location fix can have identical coordinates when the
            // guest is stationary. Observe its timestamp so re-entry and offline
            // recovery do not remain stuck after an old retained fix is rejected.
            .onChange(of: locationService.userLocation?.timestamp) { _, _ in
                refreshWalkingRoute()
            }
            .onChange(of: locationService.authorizationStatus.rawValue) { _, _ in
                refreshWalkingRoute()
            }
        }
    }

    private func refreshWalkingRoute() {
        walkingRouteModel.update(
            source: locationService.userLocation,
            destination: mapVM.selectedRideCoordinate,
            destinationID: mapVM.selectedRideId,
            authorizationStatus: locationService.authorizationStatus
        )
    }

    // MARK: Map surface

    /// The park map. RealMapScreen owns the shared ParkMapView (Apple tile
    /// base, user location when permitted, ride annotations with real
    /// coordinates, bearing polyline) plus the HUD (filter bar + glance bar)
    /// and location / compass buttons. LocationService is already in the
    /// environment from ParkioApp.
    private var mapSurface: some View {
        RealMapScreen(mapStyle: mapStyle)
            .environment(mapVM)
            .environment(walkingRouteModel)
    }

    // MARK: Top chrome

    private var topChrome: some View {
        VStack(spacing: 0) {
            MapParkSelectorStrip(selectedPark: $selectedPark)
            MapWaitTimeBanner(waitTimeVM: waitTimeVM, park: selectedPark)
        }
    }

    // MARK: Navigation toolbar

    @ToolbarContentBuilder
    private var mapToolbar: some ToolbarContent {
        ToolbarItem(placement: .topBarLeading) {
            ShowFullParkButton { mapVM.resetCamera() }
                .fixedSize(horizontal: true, vertical: false)
                .layoutPriority(1)
        }

        ToolbarItemGroup(placement: .navigationBarTrailing) {
            waitTimeStatusItem
            ParkMapStyleToggle(style: $mapStyle)
        }
    }

    @ViewBuilder
    private var waitTimeStatusItem: some View {
        if waitTimeVM.isLoadingActivePark {
            ProgressView()
                .progressViewStyle(.circular)
                .scaleEffect(0.75)
                .tint(selectedPark.accentColor)
        } else if let error = waitTimeVM.lastError {
            Label(error.shortLabel, systemImage: "exclamationmark.triangle.fill")
                .font(.caption2)
                .foregroundStyle(AppColor.error)
        } else if waitTimeVM.hasDataForActivePark {
            Text(waitTimeVM.lastUpdatedString)
                .font(.caption2)
                .foregroundStyle(waitTimeVM.isStale ? AppColor.warning : AppColor.textSecondary)
        }
    }
}

// MARK: - Map Reset button

/// Compact control that resets the map camera to the default park framing.
///
/// Always renders as a labeled capsule pill (map icon + "Map Reset") with a
/// .regularMaterial background and hairline stroke. Lives in the top header
/// toolbar leading slot so it aligns with the park title and wait-time status.
///
/// The action is always `mapVM.resetCamera()` — no map logic is changed.
private struct ShowFullParkButton: View {

    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: "map.fill")
                    .font(.system(size: 13, weight: .semibold))
                Text("Map Reset")
                    .font(.system(size: 14, weight: .semibold))
                    .lineLimit(1)
                    .fixedSize(horizontal: true, vertical: false)
                    .layoutPriority(1)
            }
            .foregroundStyle(AppColor.textPrimary)
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .fixedSize(horizontal: true, vertical: false)
            .layoutPriority(1)
            .background(.regularMaterial, in: Capsule())
            .overlay {
                Capsule()
                    .strokeBorder(Color.primary.opacity(0.10), lineWidth: 0.5)
            }
            .shadow(color: .black.opacity(0.14), radius: 8, x: 0, y: 3)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Map Reset")
        .accessibilityHint("Resets the map to the full park view")
    }
}

// MARK: - Park selector strip

private struct MapParkSelectorStrip: View {
    @Binding var selectedPark: Park
    /// Height of the navigation bar the strip sits under.
    @State private var barHeight: CGFloat = 0
    @State private var rowHeight: CGFloat = 0
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        // This strip fills the top inset, so a ScrollView here also covers
        // the navigation bar and insets its content by the bar a second
        // time, which pushed the chips off the strip (blank on Pro Max).
        // Let the scroll view ignore the bar and pad the row by it instead.
        VStack(spacing: 0) {
            ScrollView(.horizontal, showsIndicators: false) {
                chipRow
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { rowHeight = $0 }
                    .padding(.top, barHeight)
            }
            .ignoresSafeArea(.container, edges: .top)
            // Report only the row's height: the inset already reserves the
            // bar above it, and the scroll view draws up into that space.
            .frame(height: rowHeight, alignment: .bottom)
        }
        .background(.regularMaterial)
        .onGeometryChange(for: CGFloat.self) { $0.safeAreaInsets.top } action: { barHeight = $0 }
    }

    private var chipRow: some View {
        HStack(spacing: AppSpacing.sm) {
            ForEach(Park.allCases) { park in
                MapParkPill(park: park, isSelected: park == selectedPark) {
                    withAnimation(AppMotion.quick) { selectedPark = park }
                    AppHaptic.selection()
                }
            }
        }
        .padding(.horizontal, AppSpacing.screenEdge)
        // The 44 pt taps leave room around a small capsule; a large one needs its own.
        .padding(.vertical, dynamicTypeSize.isAccessibilitySize ? AppSpacing.xs : 0)
    }
}

private struct MapParkPill: View {
    let park:       Park
    let isSelected: Bool
    let action:     () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: AppSpacing.xs) {
                Image(systemName: park.systemImageName)
                    .font(.caption2.weight(.semibold))
                Text(park.shortName)
                    .font(.caption.weight(.semibold))
            }
            .padding(.horizontal, AppSpacing.sm)
            .padding(.vertical, 6)
            .foregroundStyle(isSelected ? .white : park.accentColor)
            .background(
                isSelected ? park.accentFill : park.accentBackground,
                in: Capsule()
            )
            .overlay(
                Capsule().strokeBorder(
                    isSelected ? Color.clear : park.accentColor.opacity(0.3),
                    lineWidth: 1
                )
            )
            // Only the capsule is drawn; the taps it takes are 44 pt tall.
            .frame(minHeight: MinimumTapArea.side)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .animation(AppMotion.quick, value: isSelected)
    }
}

// MARK: - Wait-time banner

private struct MapWaitTimeBanner: View {
    let waitTimeVM: WaitTimeViewModel
    let park:       Park

    var body: some View {
        if waitTimeVM.isLoadingActivePark {
            banner(
                icon:  "arrow.triangle.2.circlepath",
                text:  "Fetching \(park.shortName) wait times…",
                color: park.accentColor
            )
        } else if let error = waitTimeVM.lastError {
            banner(
                icon:  "exclamationmark.triangle.fill",
                text:  error.localizedDescription,
                color: AppColor.error
            )
        } else if !waitTimeVM.hasDataForActivePark {
            banner(
                icon:  "wifi.slash",
                text:  "No wait time data for \(park.shortName)",
                color: AppColor.textSecondary
            )
        }
    }

    private func banner(icon: String, text: String, color: Color) -> some View {
        HStack(spacing: 6) {
            Image(systemName: icon)
                .font(.caption2.weight(.semibold))
            Text(text)
                .font(.caption2.weight(.medium))
                .lineLimit(3)
            Spacer(minLength: 0)
        }
        .foregroundStyle(color)
        .padding(.horizontal, AppSpacing.screenEdge)
        .padding(.vertical, 6)
        .background(.regularMaterial)
        .transition(.opacity.combined(with: .move(edge: .top)))
    }
}

// MARK: - Preview

#Preview {
    let schema    = Schema([Ride.self, RideLog.self, WaitTimeCache.self])
    let container = try! ModelContainer(
        for: schema,
        configurations: ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
    )
    let waitVM = WaitTimeViewModel(container: container)
    return MapTabView(selectedPark: .constant(.magicKingdom))
        .modelContainer(container)
        .environment(waitVM)
        .environment(LocationService())
}
