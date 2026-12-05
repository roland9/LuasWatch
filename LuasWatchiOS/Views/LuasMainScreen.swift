//
//  LuasMainScreen.swift
//  LuasWatchiOS
//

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
  let recentStore: RecentStationsStore
  let reminderManager: DepartureReminderManager
  let onRefresh: () async -> Void
  let fetchPreview: (TrainStation) async throws -> TrainsByDirection

  @State private var selectedTab: MainTab = .live
  @State private var mapFocusedStation: TrainStation?

  var body: some View {
    TabView(selection: $selectedTab) {
      Tab("Live", systemImage: "tram.fill", value: MainTab.live) {
        LiveBoardScreen(
          feedStatus: feedStatus,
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
          }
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
          recentStore: recentStore,
          onSelectStation: { station, mode in
            selectStation(station, mode: mode)
          },
          onSelectMode: { mode in
            selectMode(mode)
          }
        )
      }
    }
    .tint(LEDTheme.ledAmber)
    .preferredColorScheme(.dark)
  }

  private func selectStation(_ station: TrainStation, mode: AppMode) {
    recentStore.record(station)
    appModel.appMode = mode
    selectedTab = .live
  }

  private func selectMode(_ mode: AppMode) {
    appModel.appMode = mode
    selectedTab = .live
  }
}
