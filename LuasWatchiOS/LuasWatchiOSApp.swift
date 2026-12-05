//
//  LuasWatchiOSApp.swift
//  LuasWatchiOS
//

import LuasAPI
import LuasApp
import OSLog
import SwiftData
import SwiftUI

@main
struct LuasWatchiOSApp: App {
  @Environment(\.scenePhase) var scenePhase

  let logger = Logger(subsystem: "LuasWatchiOS", category: "LuasWatchiOSApp")

  private let sharedModelContainer: ModelContainer = CloudKitModelContainer.makeContainer()

  let appModel = AppModel()
  let location = Location()
  let feedStatus = LiveFeedStatus()
  let recentStore = RecentStationsStore()
  let reminderManager = DepartureReminderManager()
  var mainCoordinator: Coordinator!

  init() {
    mainCoordinator = Coordinator(
      appModel: appModel,
      location: location,
      feedStatus: feedStatus
    )
    mainCoordinator.start()
  }

  var body: some Scene {
    WindowGroup {
      LuasMainScreen(
        feedStatus: feedStatus,
        recentStore: recentStore,
        reminderManager: reminderManager,
        onRefresh: {
          await mainCoordinator.refreshNow()
        },
        fetchPreview: { station in
          try await mainCoordinator.fetchPreviewDueTimes(for: station)
        }
      )
    }
    .environmentObject(appModel)
    .modelContainer(sharedModelContainer)
    .onChange(of: scenePhase) { _, newPhase in
      switch newPhase {
      case .background, .inactive:
        logger.info("App did enter background or become inactive -> invalidateTimer")
        mainCoordinator.invalidateTimer()

      case .active:
        logger.info("App became active -> fireAndScheduleTimer")
        reminderManager.pruneExpired()
        mainCoordinator.fireAndScheduleTimer()

      @unknown default:
        break
      }
    }
  }
}
