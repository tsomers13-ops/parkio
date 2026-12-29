// CommunityRatingForm.swift — the Community rating form.
//
// Explicitly NOT DiningRatingSheet. That sheet edits the private journal —
// favourite, notes, a personal star that never leaves the device. This one
// publishes to every Parkio guest, so it says so, and shares no component with
// it beyond the design tokens.
//
// PUSHED, NOT PRESENTED. This used to be a `.sheet` opened from the dining
// detail — which is itself a sheet. That nested presentation was torn down by
// SwiftUI the moment it appeared, taking the dining detail with it; a 90-line
// reproduction containing no Parkio code showed the hierarchy alone is enough
// to cause it. So the form is now a destination on the NavigationStack
// RideDetailView already owns. It carries no navigation container of its own:
// the stack supplies the title, the back button and the pop.
//
// Numeric only: no written review, no photo, no title. Overall is required;
// Taste, Value and Quality are optional and are omitted from the payload when
// unanswered — never zero, never a copy of Overall.

import SwiftUI

struct CommunityRatingForm: View {

    @Bindable var model: CommunityRatingViewModel
    let venueName: String
    let accentColor: Color
    /// Shown under the Overall stars.
    var footer: String = "Your rating helps other Parkio guests decide where to eat."
    /// When set (festival items), each star value gets an identifier for UI tests.
    var identifierPrefix: String? = nil
    /// Rides carry Overall only; restaurants and festival items add Taste, Value and Quality.
    var showsDimensions: Bool = true

    @Environment(\.dismiss) private var dismiss

    private var isUpdate: Bool { model.hasPersonalRating }

    var body: some View {
        Form {
            Group {
                Section {
                    CommunityStarRatingInput(
                        dimension: "Overall",
                        value: $model.draftOverall,
                        accentColor: accentColor,
                        identifierPrefix: identifierPrefix.map { $0 + "overall." }
                    )
                } footer: {
                    Text(footer)
                }

                if showsDimensions {
                Section {
                    CommunityStarRatingInput(
                        dimension: "Taste",
                        value: $model.draftTaste,
                        isOptional: true,
                        accentColor: accentColor,
                        identifierPrefix: identifierPrefix.map { $0 + "taste." }
                    )
                    CommunityStarRatingInput(
                        dimension: "Value",
                        value: $model.draftValue,
                        isOptional: true,
                        accentColor: accentColor,
                        identifierPrefix: identifierPrefix.map { $0 + "value." }
                    )
                    CommunityStarRatingInput(
                        dimension: "Quality",
                        value: $model.draftQuality,
                        isOptional: true,
                        accentColor: accentColor,
                        identifierPrefix: identifierPrefix.map { $0 + "quality." }
                    )
                }
                }

                // Rides and festival items can take a rating back. (Restaurant
                // ratings are revised, not withdrawn: the server can't remove one.)
                if model.target.canWithdraw, model.hasPersonalRating {
                    Section {
                        Button(role: .destructive) {
                            Task {
                                await model.withdraw()
                                if case .success = model.form { dismiss() }
                            }
                        } label: {
                            Text("Remove my rating")
                        }
                        .disabled(model.form == .submitting)
                        .accessibilityIdentifier("parkio.community.removeRating")
                    }
                }

                if model.form == .failure {
                    Section {
                        Label(
                            model.formErrorMessage
                                ?? "We couldn't save your rating. Try again.",
                            systemImage: "exclamationmark.triangle"
                        )
                        .font(.subheadline)
                        .foregroundStyle(AppColor.error)
                        // A rate-limit sentence is longer than the generic one,
                        // so it must be allowed to wrap at large Dynamic Type
                        // sizes rather than truncate.
                        .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            .listRowBackground(AppColor.card)
        }
        // The app's own page and card colours, not the system's grey.
        .scrollContentBackground(.hidden)
        .background(AppColor.background.ignoresSafeArea())
        .accessibilityIdentifier("parkio.community.ratingForm")
        .navigationTitle(isUpdate ? "Update your rating" : "Your rating")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                if model.form == .submitting {
                    ProgressView()
                } else {
                    Button(isUpdate ? "Update" : "Submit") {
                        Task {
                            await model.submit()
                            // Only leave on success — a failure keeps every
                            // selection visible so retry is one tap.
                            if case .success = model.form { dismiss() }
                        }
                    }
                    .disabled(!model.canSubmit)
                }
            }
        }
        // Back is the stack's own button, so there is no Cancel item to own the
        // teardown. Whichever way the guest leaves — back, swipe, or a
        // successful submit — the draft closes exactly once, here.
        .onDisappear { model.closeForm() }
    }
}
