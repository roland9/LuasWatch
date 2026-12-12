//
//  PreviewsSidebar.swift
//  LuasWatchiOS
//

import LuasAPI
import LuasApp
import SwiftUI

#if DEBUG

  #Preview("Stations Directory") {
    let appModel = makeAppModel(
      state: AppState(.foundDueTimes(trainsOneWayStation)),
      appMode: .favourite(stationGreen)
    )

    StationsDirectoryScreen(
      isOnboarding: false,
      locationStatus: LocationStatusModel(initialStatus: .authorizedWhenInUse),
      recentStore: RecentStationsStore(),
      fetchPreview: { _ in trainsGreen },
      onSelectStation: { _, _ in },
      onSelectMode: { _ in },
      onRequestLocation: {},
      onRetryLocation: {},
      onOpenMap: {}
    )
    .environmentObject(appModel)
    .modelContainer(Previews().container)
    .preferredColorScheme(.dark)
  }

  #Preview("Network Map") {
    @Previewable @State var focused: TrainStation? = nil
    let appModel = makeAppModel(
      state: AppState(.foundDueTimes(trainsGreen)),
      appMode: .favourite(stationGreen)
    )

    StationMapScreen(
      focusedStation: $focused,
      fetchPreview: { _ in trainsGreen },
      onOpenBoard: { _ in }
    )
    .environmentObject(appModel)
    .modelContainer(Previews().container)
    .preferredColorScheme(.dark)
  }

#endif
