//
//  PreviewsHelpers.swift
//  LuasWatchiOS
//

import LuasAPI
import LuasApp
import SwiftUI

#if DEBUG

  @MainActor
  func makeTabView(_ appModel: AppModel, _ route: Route) -> some View {
    let feedStatus = LiveFeedStatus()
    feedStatus.lastUpdated = Date()
    let locationStatus = LocationStatusModel(initialStatus: .authorizedWhenInUse)
    let onboardingDefaults = UserDefaults(suiteName: "PreviewOnboardingCompleted") ?? .standard
    onboardingDefaults.set(true, forKey: OnboardingState.completedKey)
    let onboardingState = OnboardingState(defaults: onboardingDefaults)
    let recentStore = RecentStationsStore()
    let reminderManager = DepartureReminderManager()

    return LuasMainScreen(
      feedStatus: feedStatus,
      locationStatus: locationStatus,
      onboardingState: onboardingState,
      recentStore: recentStore,
      reminderManager: reminderManager,
      onRefresh: {},
      fetchPreview: { _ in trainsGreen }
    )
    .environmentObject(appModel)
    .modelContainer(Previews().container)
  }

  @MainActor
  func luasMainScreen(state: AppState) -> some View {
    let appModel = AppModel(state)
    appModel.appMode = .favourite(stationGreen)
    return makeTabView(appModel, .green)
  }

  func makeAppModel(
    state: AppState, appMode: AppMode = .specific(stationGreen), locationDenied: Bool = false
  ) -> AppModel {
    let appModel = AppModel(state)
    appModel.appMode = appMode
    appModel.locationDenied = locationDenied

    return appModel
  }

#endif
