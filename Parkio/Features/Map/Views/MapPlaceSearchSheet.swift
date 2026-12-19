// MapPlaceSearchSheet.swift — "Find a place" sheet for the park map.
//
// Opened from the Find chip at the start of the map's filter row. Lists every
// place in the current park, grouped by area, with a search field that
// matches names, nicknames ("Starbucks"), areas and kinds of place
// ("restroom", "coffee"). Picking a result closes the sheet and hands it to
// RealMapScreen, which selects and zooms to the pin (see MapPlaceSearch.swift).

import SwiftUI

struct MapPlaceSearchSheet: View {

    let parkName: String
    let places: [MapPlaceSearchResult]
    let onPick: (MapPlaceSearchResult) -> Void

    @State private var query = ""
    @Environment(\.dismiss) private var dismiss

    private var matches: [MapPlaceSearchResult] {
        MapPlaceSearch.search(query, in: places)
    }

    private struct AreaGroup: Identifiable {
        let land: String
        let places: [MapPlaceSearchResult]
        var id: String { land }
    }

    /// Full list grouped by area, shown before anything is typed.
    private var byArea: [AreaGroup] {
        Dictionary(grouping: places, by: \.land)
            .map { AreaGroup(land: $0.key, places: $0.value) }
            .sorted { $0.land.localizedCaseInsensitiveCompare($1.land) == .orderedAscending }
    }

    var body: some View {
        NavigationStack {
            List {
                if query.trimmingCharacters(in: .whitespaces).isEmpty {
                    ForEach(byArea) { group in
                        Section(group.land) {
                            ForEach(group.places) { row($0) }
                        }
                    }
                } else if matches.isEmpty {
                    ContentUnavailableView.search(text: query)
                } else {
                    ForEach(matches) { row($0) }
                }
            }
            .listStyle(.insetGrouped)
            .searchable(
                text: $query,
                placement: .navigationBarDrawer(displayMode: .always),
                prompt: "Rides, food, restrooms, Starbucks"
            )
            .autocorrectionDisabled()
            .navigationTitle("Find in \(parkName)")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
            }
        }
        .accessibilityIdentifier("parkio.map.findSheet")
    }

    private func row(_ place: MapPlaceSearchResult) -> some View {
        Button {
            onPick(place)
            dismiss()
        } label: {
            HStack(spacing: AppSpacing.sm) {
                Image(systemName: place.hasPin ? "mappin.circle.fill" : "mappin.slash.circle")
                    .font(.title3)
                    .foregroundStyle(place.hasPin ? AppColor.brandPrimary : AppColor.textTertiary)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(place.name)
                        .font(.body.weight(.semibold))
                        .foregroundStyle(AppColor.textPrimary)
                    Text(subtitle(for: place))
                        .font(.footnote)
                        .foregroundStyle(AppColor.textSecondary)
                }
                Spacer(minLength: 0)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityHint(place.hasPin ? "Shows it on the map" : "Shows its area on the map")
        .accessibilityIdentifier("parkio.map.findResult.\(place.name)")
    }

    /// "Quick service · Discovery Island · Starbucks", plus a note when
    /// the place has no exact pin yet.
    private func subtitle(for place: MapPlaceSearchResult) -> String {
        var parts = [place.kindLabel, place.land]
        if let nickname = MapPlaceNicknames.nicknames(for: place.id).first(where: { $0 != "coffee" }) {
            parts.append(nickname)
        }
        if !place.hasPin { parts.append("no exact pin yet") }
        return parts.joined(separator: " · ")
    }
}
