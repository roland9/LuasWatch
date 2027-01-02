//
//  Created by Roland Gropmair on 24/02/2024.
//  Copyright © 2024 mApps.ie. All rights reserved.
//

import LuasAPI
import LuasApp
import SwiftUI

#if DEBUG

  @MainActor
  func makeTabView(
    _ appState: AppState
  ) -> some View {

    let model = AppModel(appState)
    if case .foundDueTimes(let trains) = appState { model.selectedStation = trains.station }
    if case .errorGettingDueTimes(let station, _) = appState { model.selectedStation = station }
    return LuasMainScreen()
      .environmentObject(model)
      .modelContainer(Previews().container)
  }

  @MainActor
  func luasMainScreen(state: AppState) -> some View {
    let appModel = AppModel(state)
    appModel.appMode = .favourite(stationGreen)

    return LuasMainScreen()
      .environmentObject(appModel)
      .modelContainer(Previews().container)
  }

  func makeAppModel(
    state: AppState,
    appMode: AppMode = .specific(stationGreen),
    locationDenied: Bool = false
  ) -> AppModel {
    let appModel = AppModel(state)
    appModel.appMode = appMode
    appModel.locationDenied = locationDenied

    return appModel
  }

#endif
