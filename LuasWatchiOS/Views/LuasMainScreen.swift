//
//  LuasMainScreen.swift
//  LuasWatchiOS
//

import CoreLocation
import LuasAPI
import LuasApp
import SwiftUI

enum MainTab: Hashable {
  case live
  case map
  case stations
}

struct LuasMainScreen: View {
  @EnvironmentObject var appModel: AppModel

  let feedStatus: LiveFeedStatus
  let locationStatus: LocationStatusModel
  let onboardingState: OnboardingState
  let recentStore: RecentStationsStore
  let reminderManager: DepartureReminderManager
  let onRefresh: () async -> Void
  let fetchPreview: (TrainStation) async throws -> TrainsByDirection
  let onRequestLocationPermission: () -> Void
  let onRetryLocation: () -> Void

  @State private var hasCompletedOnboarding: Bool
  @State private var showLocationPrePrompt: Bool
  @State private var selectedTab: MainTab
  @State private var mapFocusedStation: TrainStation?

  init(
    feedStatus: LiveFeedStatus,
    locationStatus: LocationStatusModel,
    onboardingState: OnboardingState = OnboardingState(),
    recentStore: RecentStationsStore,
    reminderManager: DepartureReminderManager,
    onRefresh: @escaping () async -> Void,
    fetchPreview: @escaping (TrainStation) async throws -> TrainsByDirection,
    onRequestLocationPermission: @escaping () -> Void = {},
    onRetryLocation: @escaping () -> Void = {}
  ) {
    self.feedStatus = feedStatus
    self.locationStatus = locationStatus
    self.onboardingState = onboardingState
    self.recentStore = recentStore
    self.reminderManager = reminderManager
    self.onRefresh = onRefresh
    self.fetchPreview = fetchPreview
    self.onRequestLocationPermission = onRequestLocationPermission
    self.onRetryLocation = onRetryLocation

    let completed = onboardingState.hasCompletedOnboarding
    _hasCompletedOnboarding = State(initialValue: completed)
    _showLocationPrePrompt = State(
      initialValue: onboardingState.shouldShowLocationPrePrompt(
        authorizationStatus: locationStatus.authorizationStatus
      )
    )
    _selectedTab = State(initialValue: completed ? .live : .stations)
  }

  var body: some View {
    ZStack {
      TabView(selection: $selectedTab) {
        Tab("Live", systemImage: "tram.fill", value: MainTab.live) {
          LiveBoardScreen(
            feedStatus: feedStatus,
            locationStatus: locationStatus,
            reminderManager: reminderManager,
            onRefresh: onRefresh,
            onSelectStation: { station, mode in
              selectStation(station, mode: mode)
            },
            onSelectMode: { mode in
              selectMode(mode)
            },
            onShowOnMap: { station in
              mapFocusedStation = station
              selectedTab = .map
            },
            onOpenStations: {
              selectedTab = .stations
            },
            onOpenMap: {
              selectedTab = .map
            },
            onRetryLocation: onRetryLocation
          )
        }

        Tab("Map", systemImage: "map.fill", value: MainTab.map) {
          StationMapScreen(
            focusedStation: $mapFocusedStation,
            fetchPreview: fetchPreview,
            onOpenBoard: { station in
              selectStation(station, mode: .specific(station))
            }
          )
        }

        Tab("Stations", systemImage: "list.bullet", value: MainTab.stations) {
          StationsDirectoryScreen(
            isOnboarding: !hasCompletedOnboarding,
            locationStatus: locationStatus,
            recentStore: recentStore,
            fetchPreview: fetchPreview,
            onSelectStation: { station, mode in
              selectStation(station, mode: mode)
            },
            onSelectMode: { mode in
              selectMode(mode)
            },
            onRequestLocation: onRequestLocationPermission,
            onRetryLocation: onRetryLocation,
            onOpenMap: {
              completeOnboardingIfNeeded()
              selectedTab = .map
            }
          )
        }
      }
      .tint(LEDTheme.ledAmber)

      if showLocationPrePrompt {
        LocationPermissionOnboardingView(
          onContinue: {
            onRequestLocationPermission()
          }
        )
        .transition(.opacity)
        .zIndex(10)
      }
    }
    .preferredColorScheme(.dark)
    .animation(.easeInOut(duration: 0.3), value: showLocationPrePrompt)
    .onChange(of: locationStatus.authorizationStatus) { _, newStatus in
      if showLocationPrePrompt && newStatus != .notDetermined {
        withAnimation(.easeInOut(duration: 0.3)) {
          showLocationPrePrompt = false
          selectedTab = .stations
        }
      }
    }
  }

  private func completeOnboardingIfNeeded() {
    guard !hasCompletedOnboarding else { return }
    onboardingState.markCompleted()
    withAnimation(.easeInOut(duration: 0.25)) {
      hasCompletedOnboarding = true
    }
  }

  private func selectStation(_ station: TrainStation, mode: AppMode) {
    completeOnboardingIfNeeded()
    recentStore.record(station)
    appModel.appMode = mode
    selectedTab = .live
  }

  private func selectMode(_ mode: AppMode) {
    completeOnboardingIfNeeded()
    appModel.appMode = mode
    selectedTab = .live
  }
}
