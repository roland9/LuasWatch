//
//  LuasWatchiOSApp.swift
//  LuasWatchiOS
//

import CoreData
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

  let onboardingState: OnboardingState
  let appModel: AppModel
  let location = Location()
  let feedStatus = LiveFeedStatus()
  let locationStatus = LocationStatusModel()
  let recentStore = RecentStationsStore()
  let reminderManager = DepartureReminderManager()
  var mainCoordinator: Coordinator!

  init() {
    // Evaluate onboarding before AppModel() writes default AppMode (.closest) into UserDefaults.
    let onboarding = OnboardingState()
    let model = AppModel()
    self.onboardingState = onboarding
    self.appModel = model

    let deferPrompt = onboarding.shouldShowLocationPrePrompt(
      authorizationStatus: locationStatus.authorizationStatus
    )
    mainCoordinator = Coordinator(
      appModel: model,
      location: location,
      feedStatus: feedStatus,
      locationStatus: locationStatus,
      deferInitialLocationPrompt: deferPrompt
    )
    mainCoordinator.start()
  }

  var body: some Scene {
    WindowGroup {
      LuasMainScreen(
        feedStatus: feedStatus,
        locationStatus: locationStatus,
        onboardingState: onboardingState,
        recentStore: recentStore,
        reminderManager: reminderManager,
        onRefresh: {
          await mainCoordinator.refreshNow()
        },
        fetchPreview: { station in
          try await mainCoordinator.fetchPreviewDueTimes(for: station)
        },
        onRequestLocationPermission: {
          mainCoordinator.requestLocationPermission()
        },
        onRetryLocation: {
          mainCoordinator.retryLocation()
        }
      )
      .onReceive(
        NotificationCenter.default
          .publisher(for: .NSPersistentStoreRemoteChange)
          .receive(on: RunLoop.main)
      ) { _ in
        sharedModelContainer.mainContext.deduplicateSyncedRecords()
      }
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
        sharedModelContainer.mainContext.deduplicateSyncedRecords()
        reminderManager.pruneExpired()
        Task { await reminderManager.restorePendingReminder() }
        mainCoordinator.fireAndScheduleTimer()

      @unknown default:
        break
      }
    }
  }
}
