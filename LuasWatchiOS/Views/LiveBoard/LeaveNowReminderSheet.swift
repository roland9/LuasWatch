//
//  LeaveNowReminderSheet.swift
//  LuasWatchiOS
//

import LuasAPI
import SwiftUI

struct ReminderDraft: Identifiable {
  let id = UUID()
  let station: TrainStation
  let train: Train
  let departureDate: Date
  let walkMinutes: Int?
}

struct LeaveNowReminderSheet: View {
  let draft: ReminderDraft
  let reminderManager: DepartureReminderManager
  @Environment(\.dismiss) private var dismiss

  @State private var failure: ReminderFailure?
  @State private var scheduledHapticTrigger = 0

  var body: some View {
    NavigationStack {
      TimelineView(.periodic(from: .now, by: 1)) { context in
        let minutes = max(0, Int(ceil(draft.departureDate.timeIntervalSince(context.date) / 60)))
        let options = DepartureReminderManager.leadOptions(dueMinutes: minutes, walkMinutes: draft.walkMinutes)
        ScrollView {
          reminderContent(minutes: minutes, options: options)
        }
      }
      .disabled(reminderManager.isScheduling)
      .interactiveDismissDisabled(reminderManager.isScheduling)
      .background(LEDTheme.appBackground.ignoresSafeArea())
      .navigationTitle("Leave Now Reminder")
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarItem(placement: .cancellationAction) {
          Button("Close") { dismiss() }.disabled(reminderManager.isScheduling)
        }
      }
      .sensoryFeedback(.success, trigger: scheduledHapticTrigger)
      .alert("Reminder unavailable", isPresented: Binding(
        get: { failure != nil }, set: { if !$0 { failure = nil } }
      )) {
        if failure == .denied {
          Button("Open Settings") {
            if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
          }
        }
        Button("OK", role: .cancel) {}
      } message: {
        switch failure {
        case .denied: Text("Allow notifications in Settings to receive departure reminders.")
        case .expired: Text("That alert time has passed. Choose a later alert or another tram.")
        default: Text("Couldn’t schedule the reminder. Please try again.")
        }
      }
    }
    .presentationDetents([.medium, .large])
    .presentationDragIndicator(.visible)
  }

  private func reminderContent(minutes: Int, options: [ReminderLeadOption]) -> some View {
    VStack(alignment: .leading, spacing: 18) {
      // Mini LED tram summary
      HStack {
        VStack(alignment: .leading, spacing: 4) {
          Text(draft.station.name.uppercased())
            .font(.system(size: 11, weight: .bold, design: .monospaced))
            .ledPhosphor(color: LEDTheme.ledAmberMuted, glowRadius: 1)

          Text(draft.train.destinationDescription)
            .font(.system(size: 20, weight: .bold, design: .monospaced))
            .ledPhosphor(color: LEDTheme.ledAmberBright, glowRadius: 5)
        }
        Spacer()
        VStack(alignment: .trailing, spacing: 2) {
          Text("\(minutes)")
            .font(.system(size: 24, weight: .heavy, design: .monospaced))
            .monospacedDigit()
            .ledPhosphor(color: LEDTheme.ledAmber, glowRadius: 5)
          Text("MIN")
            .font(.system(size: 10, weight: .bold, design: .monospaced))
            .ledPhosphor(color: LEDTheme.ledAmberMuted, glowRadius: 1)
        }
      }
      .padding(14)
      .background(LEDMatrixBackground(cornerRadius: 12))

      if let walkMinutes = draft.walkMinutes {
        Label("Estimated walk to \(draft.station.name): ~\(walkMinutes) min", systemImage: "figure.walk")
          .font(.subheadline)
          .foregroundStyle(.secondary)
      }

      VStack(spacing: 10) {
        if options.isEmpty {
          Text("Too late to set a reminder for this tram.")
        } else if reminderManager.activeReminder != nil {
          Text("Choosing a time replaces your current reminder.").font(.caption)
        }
        ForEach(options) { option in
          Button {
            Task {
              do {
                try await reminderManager.scheduleReminder(draft: draft, option: option)
                scheduledHapticTrigger += 1
                dismiss()
              } catch {
                failure = error as? ReminderFailure ?? .scheduling
              }
            }
          } label: {
            HStack {
              VStack(alignment: .leading, spacing: 2) {
                Text(option.title)
                  .font(.headline)
                  .foregroundStyle(.white)
                Text(option.subtitle)
                  .font(.caption)
                  .foregroundStyle(.secondary)
              }
              Spacer()
              Image(systemName: "bell.badge.fill")
                .foregroundStyle(LEDTheme.ledAmber)
            }
            .padding(14)
            .background(
              RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(LEDTheme.cardSurface)
                .overlay(
                  RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(LEDTheme.cardStroke, lineWidth: 1)
                )
            )
          }
          .buttonStyle(.plain)
        }
      }

      if reminderManager.hasActiveReminder(for: draft.station, train: draft.train) {
        Button(role: .destructive) {
          reminderManager.cancelActiveReminder()
          dismiss()
        } label: {
          Label("Cancel Current Reminder", systemImage: "bell.slash.fill")
            .frame(maxWidth: .infinity)
            .padding(.vertical, 12)
        }
        .buttonStyle(.bordered)
      }
    }
    .padding(20)
  }
}
