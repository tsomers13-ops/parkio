// PlanPickers.swift — searchable lists of rides, restaurants, shows, characters and shops.
//
//   PlanChoicePicker — pick one (Add Item sheet)
//   PlanBrowseView   — add as many as you like to one day, without leaving the list

import SwiftUI

// MARK: - Shared list

/// One kind at one park, searchable. A name that isn't in the list can be used as typed.
private struct PlanChoiceList<Row: View>: View {
    let park: Park
    let category: AttractionCategoryFilter
    @Binding var searchText: String
    @ViewBuilder let row: (PlanChoice) -> Row

    @Environment(LiveShowtimesModel.self) private var live: LiveShowtimesModel?

    private var usesLiveNames: Bool { category == .shows || category == .characters }

    var body: some View {
        let all = PlanCatalog.choices(category, park: park, events: live?.events(for: park) ?? [])
        let sections = PlanCatalog.sections(PlanCatalog.filter(all, query: searchText))
        let typed = PlanCatalog.typed(searchText)
        let offersTyped = category != .rides && !typed.name.isEmpty
            && !all.contains { $0.name.caseInsensitiveCompare(typed.name) == .orderedSame }

        List {
            if sections.isEmpty && !offersTyped {
                if searchText.isEmpty {
                    ContentUnavailableView(
                        "No \(category.planTitle.lowercased())",
                        systemImage: category.systemImage,
                        description: Text("Parkio has none listed for \(park.displayName). Search to type a name of your own.")
                    )
                } else {
                    ContentUnavailableView.search(text: searchText)
                }
            }
            ForEach(sections, id: \.title) { section in
                Section {
                    ForEach(section.choices) { row($0) }
                } header: {
                    Text(section.title)
                } footer: {
                    if section.title == PlanCatalog.liveSection {
                        Text("These are on today's list. Shows change with the season, so check that yours is running on your day.")
                    }
                }
            }
            if offersTyped {
                Section("Not in the list?") { row(typed) }
            }
            if usesLiveNames && sections.contains(where: { $0.title == PlanCatalog.liveSection }) {
                Section { ThemeParksAttribution() }
            }
        }
        .task(id: park) {
            if usesLiveNames { await live?.refresh(park) }
        }
    }
}

private struct PlanChoiceText: View {
    let choice: PlanChoice

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(choice.name)
                .foregroundStyle(AppColor.textPrimary)
            if let detail = choice.detail {
                Text(detail)
                    .font(.caption)
                    .foregroundStyle(AppColor.textTertiary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
    }
}

// MARK: - Pick one

struct PlanChoicePicker: View {
    let park: Park
    let category: AttractionCategoryFilter
    let onSelect: (PlanChoice) -> Void

    @State private var searchText = ""

    var body: some View {
        PlanChoiceList(park: park, category: category, searchText: $searchText) { choice in
            Button {
                AppHaptic.selection()
                onSelect(choice)
            } label: {
                PlanChoiceText(choice: choice)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("parkio.plan.choice")
        }
        .searchable(text: $searchText, prompt: "Search \(park.shortName) \(category.planTitle.lowercased())…")
        .navigationTitle("\(park.shortName) \(category.planTitle)")
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - Add several

/// The segmented control over the list. SwiftUI's own gives every segment the same width,
/// which cut "Characters" short on a small iPhone once there were five.
private struct KindPicker: UIViewRepresentable {
    @Binding var selection: AttractionCategoryFilter

    private static let kinds = PlanCatalog.categories

    func makeUIView(context: Context) -> UISegmentedControl {
        let control = UISegmentedControl(items: Self.kinds.map { $0 == .dining ? "Food" : $0.planTitle })
        control.apportionsSegmentWidthsByContent = true
        control.addTarget(context.coordinator, action: #selector(Coordinator.changed), for: .valueChanged)
        return control
    }

    func updateUIView(_ control: UISegmentedControl, context: Context) {
        context.coordinator.selection = $selection
        let index = Self.kinds.firstIndex(of: selection) ?? UISegmentedControl.noSegment
        if control.selectedSegmentIndex != index { control.selectedSegmentIndex = index }
    }

    func sizeThatFits(_ proposal: ProposedViewSize, uiView: UISegmentedControl, context: Context) -> CGSize? {
        let size = uiView.intrinsicContentSize
        return CGSize(width: proposal.replacingUnspecifiedDimensions(by: size).width, height: size.height)
    }

    func makeCoordinator() -> Coordinator { Coordinator(selection: $selection) }

    @MainActor
    final class Coordinator: NSObject {
        var selection: Binding<AttractionCategoryFilter>

        init(selection: Binding<AttractionCategoryFilter>) { self.selection = selection }

        @objc func changed(_ control: UISegmentedControl) {
            selection.wrappedValue = KindPicker.kinds[control.selectedSegmentIndex]
        }
    }
}

struct PlanBrowseView: View {
    /// nil → today.
    let day: String?
    @State var park: Park

    @State private var category: AttractionCategoryFilter = .rides
    @State private var searchText = ""
    @Environment(MyDayStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    private var dayLabel: String { store.day(day)?.shortLabel ?? "today" }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                KindPicker(selection: $category)
                    .padding(.horizontal, AppSpacing.screenEdge)
                    .padding(.vertical, AppSpacing.sm)

                PlanChoiceList(park: park, category: category, searchText: $searchText) { choice in
                    row(choice)
                }
                // A new list per kind and park, so each one opens at its top.
                .id("\(category.rawValue)|\(park.rawValue)")
            }
            .searchable(text: $searchText, placement: .navigationBarDrawer(displayMode: .always),
                        prompt: "Search \(park.shortName)")
            .navigationTitle("Add to \(dayLabel)")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Menu {
                        Picker("Park", selection: $park) {
                            ForEach(Park.allCases) { Text($0.displayName).tag($0) }
                        }
                    } label: {
                        Label(park.shortName, systemImage: "chevron.up.chevron.down")
                            .labelStyle(.titleOnly)
                    }
                    .accessibilityLabel("Park, \(park.displayName)")
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }.fontWeight(.semibold)
                }
            }
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
    }

    private func row(_ choice: PlanChoice) -> some View {
        let existing = PlanCatalog.existing(choice, category, in: store.items(on: day))
        return Button {
            if let existing {
                store.remove(existing)
                AppHaptic.light()
            } else {
                store.add(PlanCatalog.item(choice, category, park: park), on: day)
                AppHaptic.success()
            }
        } label: {
            HStack(spacing: AppSpacing.sm) {
                PlanChoiceText(choice: choice)
                Image(systemName: existing == nil ? "plus.circle" : "checkmark.circle.fill")
                    .font(.title3)
                    .foregroundStyle(existing == nil ? park.accentColor : AppColor.success)
            }
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(choice.name)
        .accessibilityValue(existing == nil ? "Not added" : "Added")
        .accessibilityAddTraits(.isButton)
        .accessibilityIdentifier("parkio.plan.browseRow")
    }
}
