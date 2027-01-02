//
//  DepartureReminderManager.swift
//  LuasWatchiOS
//

import Foundation
import LuasAPI
import Observation
import UserNotifications

struct ActiveDepartureReminder: Identifiable, Equatable, Codable {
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
protocol ReminderNotifications {
  func authorize() async throws -> Bool
  func pending() async -> [UNNotificationRequest]
  func submit(_ request: UNNotificationRequest) async throws
  func remove(_ ids: [String])
}

extension UNUserNotificationCenter: ReminderNotifications {
  func authorize() async throws -> Bool {
    switch await notificationSettings().authorizationStatus {
    case .authorized, .provisional, .ephemeral: return true
    case .notDetermined: return try await requestAuthorization(options: [.alert, .sound])
    default: return false
    }
  }

  func pending() async -> [UNNotificationRequest] { await pendingNotificationRequests() }
  func submit(_ request: UNNotificationRequest) async throws { try await add(request) }
  func remove(_ ids: [String]) { removePendingNotificationRequests(withIdentifiers: ids) }
}

enum ReminderFailure: Error {
  case denied, expired, scheduling
}

@MainActor
@Observable
final class DepartureReminderManager: NSObject {
  private static let identifier = "luas.reminder.active"
  private let center: ReminderNotifications
  private let now: () -> Date
  private var revision = 0
  private(set) var activeReminder: ActiveDepartureReminder?
  private(set) var isScheduling = false

  init(center: ReminderNotifications = UNUserNotificationCenter.current(), now: @escaping () -> Date = Date.init) {
    self.center = center
    self.now = now
    super.init()
    (center as? UNUserNotificationCenter)?.delegate = self
  }

  func restorePendingReminder() async {
    guard !isScheduling else { return }
    let snapshot = revision
    let requests = await center.pending()
    guard revision == snapshot, !isScheduling else { return }
    activeReminder = requests.compactMap { request -> ActiveDepartureReminder? in
      guard request.identifier == Self.identifier,
        let data = request.content.userInfo["reminder"] as? Data,
        let reminder = try? JSONDecoder().decode(ActiveDepartureReminder.self, from: data),
        reminder.fireDate > now() else { return nil }
      return reminder
    }.first
  }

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

  func scheduleReminder(draft: ReminderDraft, option: ReminderLeadOption) async throws {
    guard !isScheduling else { throw ReminderFailure.scheduling }
    isScheduling = true
    revision += 1
    defer { isScheduling = false }

    guard try await center.authorize() else { throw ReminderFailure.denied }
    let legacyIDs = await center.pending().map(\.identifier).filter {
      $0.hasPrefix("luas.reminder.") && $0 != Self.identifier
    }
    let fireDate = draft.departureDate.addingTimeInterval(-Double(option.leadMinutes) * 60)
    let reminder = ActiveDepartureReminder(
      id: Self.identifier,
      stationShortCode: draft.station.shortCode,
      stationName: draft.station.name,
      destination: draft.train.destinationDescription,
      direction: draft.train.direction,
      estimatedDepartureDate: draft.departureDate,
      fireDate: fireDate,
      leadMinutes: option.leadMinutes
    )
    let content = UNMutableNotificationContent()
    content.title = "Time to leave for \(reminder.stationName)"
    content.body = "\(reminder.destination) tram departs in ~\(option.leadMinutes) min."
    content.sound = .default
    content.userInfo = ["reminder": try JSONEncoder().encode(reminder)]

    // A request with the same identifier replaces the previous one on successful submission.
    let remaining = fireDate.timeIntervalSince(now())
    guard remaining > 0 else { throw ReminderFailure.expired }
    let trigger = UNTimeIntervalNotificationTrigger(timeInterval: remaining, repeats: false)
    try await center.submit(UNNotificationRequest(identifier: Self.identifier, content: content, trigger: trigger))
    if !legacyIDs.isEmpty { center.remove(legacyIDs) }
    activeReminder = reminder
  }

  func cancelActiveReminder() {
    guard !isScheduling, let reminder = activeReminder else { return }
    revision += 1
    center.remove([reminder.id])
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
}

extension DepartureReminderManager: UNUserNotificationCenterDelegate {
  nonisolated func userNotificationCenter(
    _ center: UNUserNotificationCenter,
    willPresent notification: UNNotification
  ) async -> UNNotificationPresentationOptions {
    [.banner, .sound]
  }
}
