// AlarmPicker.swift — "Alarm: 15 minutes before", under a My Day item's time.

import SwiftUI

struct AlarmPicker: View {
    /// nil → no alarm.
    @Binding var minutesBefore: Int?
    /// The item's time as picked so far, and the clock it is read on.
    let time: Date?
    let zone: TimeZone
    let alarms: MyDayAlarms

    @Environment(\.openURL) private var openURL

    private static let choices = [0, 5, 10, 15, 30, 60]

    static func label(_ minutes: Int) -> String {
        switch minutes {
        case 0:  return "At the time"
        case 60: return "1 hour before"
        default: return "\(minutes) minutes before"
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.xs) {
            AdaptiveStack {
                Text("Alarm").accessibilityHidden(true)
                AdaptiveSpacer()
                // A plain menu picker cuts its words off when they wrap at the largest sizes.
                Menu {
                    Picker("Alarm", selection: $minutesBefore) {
                        Text("None").tag(Int?.none)
                        ForEach(Self.choices, id: \.self) { Text(Self.label($0)).tag(Int?.some($0)) }
                    }
                } label: {
                    HStack(spacing: AppSpacing.xs) {
                        Text(minutesBefore.map(Self.label) ?? "None")
                            .multilineTextAlignment(.leading)
                            .fixedSize(horizontal: false, vertical: true)
                        Image(systemName: "chevron.up.chevron.down").font(.footnote)
                    }
                    .foregroundStyle(Color.accentColor)
                    .minimumTapArea()
                }
                .accessibilityLabel("Alarm")
                .accessibilityValue(minutesBefore.map(Self.label) ?? "None")
                .accessibilityIdentifier("parkio.myday.alarm")
            }
            if minutesBefore != nil { note }
        }
        // The system's question comes up here, when an alarm is first chosen.
        .onChange(of: minutesBefore) { _, minutes in
            if minutes != nil { Task { await alarms.askPermission() } }
        }
    }

    @ViewBuilder
    private var note: some View {
        switch alarms.permission {
        case .allowed:
            if let text = whenText { caption(text) }
        case .notAsked:
            caption("Parkio needs your OK to set alarms.")
            button("Allow alarms") { Task { await alarms.askPermission() } }
        case .refused:
            caption("Alarms are turned off for Parkio, so this one won't ring. Turn them on in Settings.")
            button("Open Settings") {
                if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
            }
        }
    }

    private var whenText: String? {
        guard let time, let minutesBefore else { return nil }
        let date = time.addingTimeInterval(-60 * Double(minutesBefore))
        let clock = MyDayItem.clock(date, in: zone)
        if date <= Date() { return "\(clock) has already passed, so this won't ring." }
        return alarms.ringsOnSilent
            ? "Rings at \(clock), even with your iPhone on silent."
            : "Sends a notification with a sound at \(clock). You won't hear it with your iPhone on silent."
    }

    private func caption(_ text: String) -> some View {
        Text(text)
            .font(.footnote)
            .foregroundStyle(AppColor.textSecondary)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityIdentifier("parkio.myday.alarmNote")
    }

    private func button(_ title: String, action: @escaping () -> Void) -> some View {
        Button(title, action: action)
            .font(.footnote.weight(.semibold))
            .foregroundStyle(Color.accentColor)
            .minimumTapArea()
            .buttonStyle(.plain)
            .padding(.vertical, AppSpacing.xs)
    }
}
