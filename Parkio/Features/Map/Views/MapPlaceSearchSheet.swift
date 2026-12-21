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
            // Our own field instead of .searchable: SwiftUI's search field
            // ignores .textContentType(nil) and iOS offers AutoFill on it.
            .safeAreaInset(edge: .top, spacing: 0) {
                PlainSearchField(text: $query, placeholder: "Rides, food, restrooms, Starbucks")
                    .frame(height: 36)
                    .padding(.horizontal, AppSpacing.md)
                    .padding(.vertical, AppSpacing.sm)
                    .background(.bar)
            }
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
                    Text(place.displayName)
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
    /// the place has no exact pin yet. A place whose name already ends in
    /// "(Starbucks)" does not repeat it.
    private func subtitle(for place: MapPlaceSearchResult) -> String {
        var parts = [place.kindLabel, place.land]
        if let nickname = MapPlaceNicknames.nicknames(for: place.id).first(where: { $0 != "coffee" && !place.displayName.contains($0) }) {
            parts.append(nickname)
        }
        if !place.hasPin { parts.append("no exact pin yet") }
        return parts.joined(separator: " · ")
    }
}

// MARK: - Plain search field

/// A UITextField with every AutoFill / autocorrect / autocapitalize hint off,
/// a magnifying glass on the left and a clear button on the right.
private struct PlainSearchField: UIViewRepresentable {

    @Binding var text: String
    let placeholder: String

    func makeUIView(context: Context) -> UITextField {
        let field = UITextField()
        field.borderStyle = .none
        field.backgroundColor = .secondarySystemFill
        field.layer.cornerRadius = 10
        field.layer.cornerCurve = .continuous
        field.font = .preferredFont(forTextStyle: .body)
        field.adjustsFontForContentSizeCategory = true
        field.placeholder = placeholder
        field.clearButtonMode = .whileEditing

        // Plain search: not a sign-in, address or one-time-code field.
        field.textContentType = nil
        field.autocorrectionType = .no
        field.autocapitalizationType = .none
        field.spellCheckingType = .no
        field.smartQuotesType = .no
        field.smartDashesType = .no
        field.smartInsertDeleteType = .no
        field.returnKeyType = .search
        field.enablesReturnKeyAutomatically = false

        let glass = UIImageView(image: UIImage(systemName: "magnifyingglass"))
        glass.tintColor = .secondaryLabel
        glass.contentMode = .scaleAspectFit
        glass.frame = CGRect(x: 8, y: 0, width: 20, height: 20)
        let holder = UIView(frame: CGRect(x: 0, y: 0, width: 34, height: 20))
        holder.addSubview(glass)
        field.leftView = holder
        field.leftViewMode = .always

        field.accessibilityIdentifier = "parkio.map.findField"
        field.delegate = context.coordinator
        field.addTarget(context.coordinator, action: #selector(Coordinator.textChanged(_:)), for: .editingChanged)
        field.setContentHuggingPriority(.defaultLow, for: .horizontal)
        return field
    }

    func updateUIView(_ field: UITextField, context: Context) {
        if field.text != text { field.text = text }
    }

    func makeCoordinator() -> Coordinator { Coordinator(text: $text) }

    final class Coordinator: NSObject, UITextFieldDelegate {
        var text: Binding<String>
        init(text: Binding<String>) { self.text = text }

        @objc func textChanged(_ field: UITextField) {
            text.wrappedValue = field.text ?? ""
        }

        func textFieldShouldReturn(_ field: UITextField) -> Bool {
            field.resignFirstResponder()
            return true
        }
    }
}
