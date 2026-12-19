//
//  DepartureReminderManager.swift
//  LuasWatchiOS
//

import Foundation
import LuasAPI
import Observation
import OSLog
import UserNotifications

struct ActiveDepartureReminder: Identifiable, Equatable {
  let id: String
  let stationShortCode: String
  let stationName: String
  let destination: String
  let direction: String
  let estimatedDepartureDate: Date
  let fireDate: Date
  let leadMinutes: Int
}

struct ReminderLeadOption: Identifiable, Equatable {
  let id: String
  let title: String
  let subtitle: String
  let leadMinutes: Int
  let fireInMinutes: Int
}

@MainActor
@Observable
final class DepartureReminderManager: NSObject {
  private let center: UNUserNotificationCenter
  private let logger = Logger(subsystem: "LuasWatchiOS", category: "DepartureReminderManager")

  private(set) var activeReminder: ActiveDepartureReminder?
  private(set) var permissionDenied: Bool = false

  init(center: UNUserNotificationCenter = .current()) {
    self.center = center
    super.init()
    self.center.delegate = self
  }

  /// Computes smart lead-time presets for an upcoming tram based on its departure minutes and optional walk time.
  static func leadOptions(dueMinutes: Int, walkMinutes: Int?) -> [ReminderLeadOption] {
    guard dueMinutes >= 2 else { return [] }

    var options: [ReminderLeadOption] = []
    var seenLeadMinutes = Set<Int>()

    if let walk = walkMinutes, walk >= 1 {
      let recommendedLead = walk + 2
      if dueMinutes > recommendedLead {
        let fireIn = dueMinutes - recommendedLead
        options.append(
          ReminderLeadOption(
            id: "walk-\(recommendedLead)",
            title: "Leave in \(fireIn) min",
            subtitle: "\(walk) min walk + 2 min buffer",
            leadMinutes: recommendedLead,
            fireInMinutes: fireIn
          )
        )
        seenLeadMinutes.insert(recommendedLead)
      }
    }

    for lead in [5, 3, 2, 1] {
      guard dueMinutes > lead, !seenLeadMinutes.contains(lead) else { continue }
      let fireIn = dueMinutes - lead
      options.append(
        ReminderLeadOption(
          id: "lead-\(lead)",
          title: "\(lead) min before",
          subtitle: "Alert in \(fireIn) min",
          leadMinutes: lead,
          fireInMinutes: fireIn
        )
      )
      seenLeadMinutes.insert(lead)
      if options.count >= 3 { break }
    }

    return options
  }

  func scheduleReminder(
    station: TrainStation,
    train: Train,
    dueMinutes: Int,
    option: ReminderLeadOption,
    now: Date = Date()
  ) async -> Bool {
    let granted = await ensureAuthorization()
    guard granted else {
      permissionDenied = true
      return false
    }
    permissionDenied = false

    // Cancel any existing departure reminder so there's one clean active alert.
    cancelActiveReminder()

    let fireInterval = TimeInterval(max(15, option.fireInMinutes * 60))
    let fireDate = now.addingTimeInterval(fireInterval)
    let departureDate = now.addingTimeInterval(TimeInterval(dueMinutes * 60))
    let identifier = "luas.reminder.\(station.shortCode).\(UUID().uuidString)"

    let content = UNMutableNotificationContent()
    content.title = "Time to leave for \(station.name)"
    content.body = "\(train.destinationDescription) tram departs in ~\(option.leadMinutes) min."
    content.sound = .default

    let trigger = UNTimeIntervalNotificationTrigger(timeInterval: fireInterval, repeats: false)
    let request = UNNotificationRequest(identifier: identifier, content: content, trigger: trigger)

    do {
      try await center.add(request)
      activeReminder = ActiveDepartureReminder(
        id: identifier,
        stationShortCode: station.shortCode,
        stationName: station.name,
        destination: train.destinationDescription,
        direction: train.direction,
        estimatedDepartureDate: departureDate,
        fireDate: fireDate,
        leadMinutes: option.leadMinutes
      )
      logger.info("Scheduled reminder for \(station.name, privacy: .public) -> \(train.destinationDescription, privacy: .public) in \(option.fireInMinutes)m")
      return true
    } catch {
      logger.error("Failed to schedule reminder: \(error.localizedDescription, privacy: .public)")
      return false
    }
  }

  func cancelActiveReminder() {
    guard let reminder = activeReminder else { return }
    center.removePendingNotificationRequests(withIdentifiers: [reminder.id])
    activeReminder = nil
  }

  func pruneExpired(now: Date = Date()) {
    if let reminder = activeReminder, reminder.fireDate <= now {
      activeReminder = nil
    }
  }

  func hasActiveReminder(for station: TrainStation, train: Train) -> Bool {
    guard let reminder = activeReminder, reminder.fireDate > Date() else { return false }
    return reminder.stationShortCode == station.shortCode
      && reminder.destination == train.destinationDescription
      && reminder.direction == train.direction
  }

  private func ensureAuthorization() async -> Bool {
    let settings = await center.notificationSettings()
    switch settings.authorizationStatus {
    case .authorized, .provisional, .ephemeral:
      return true
    case .notDetermined:
      do {
        return try await center.requestAuthorization(options: [.alert, .sound, .badge])
      } catch {
        logger.error("Notification auth error: \(error.localizedDescription, privacy: .public)")
        return false
      }
    case .denied:
      return false
    @unknown default:
      return false
    }
  }
}

extension DepartureReminderManager: UNUserNotificationCenterDelegate {
  nonisolated func userNotificationCenter(
    _ center: UNUserNotificationCenter,
    willPresent notification: UNNotification
  ) async -> UNNotificationPresentationOptions {
    [.banner, .sound]
  }
}
