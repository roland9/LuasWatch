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
  let dueMinutes: Int
  let walkMinutes: Int?
}

struct LeaveNowReminderSheet: View {
  let draft: ReminderDraft
  let reminderManager: DepartureReminderManager
  @Environment(\.dismiss) private var dismiss

  @State private var showDeniedAlert = false
  @State private var scheduledHapticTrigger = 0

  private var options: [ReminderLeadOption] {
    DepartureReminderManager.leadOptions(
      dueMinutes: draft.dueMinutes,
      walkMinutes: draft.walkMinutes
    )
  }

  var body: some View {
    NavigationStack {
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
            Text("\(draft.dueMinutes)")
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
          ForEach(options) { option in
            Button {
              Task {
                let ok = await reminderManager.scheduleReminder(
                  station: draft.station,
                  train: draft.train,
                  dueMinutes: draft.dueMinutes,
                  option: option
                )
                if ok {
                  scheduledHapticTrigger += 1
                  dismiss()
                } else {
                  showDeniedAlert = true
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

        Spacer()
      }
      .padding(20)
      .background(LEDTheme.appBackground.ignoresSafeArea())
      .navigationTitle("Leave Now Reminder")
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarItem(placement: .cancellationAction) {
          Button("Close") { dismiss() }
        }
      }
      .sensoryFeedback(.success, trigger: scheduledHapticTrigger)
      .alert("Notifications Disabled", isPresented: $showDeniedAlert) {
        Button("Open Settings") {
          if let url = URL(string: UIApplication.openSettingsURLString) {
            UIApplication.shared.open(url)
          }
        }
        Button("Cancel", role: .cancel) {}
      } message: {
        Text("Allow notifications in Settings so LuasWatch can remind you when it's time to leave for your tram.")
      }
    }
    .presentationDetents([.medium])
    .presentationDragIndicator(.visible)
  }
}
