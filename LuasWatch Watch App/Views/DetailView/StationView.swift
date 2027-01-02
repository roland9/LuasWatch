//
//  Created by Roland Gropmair on 01/01/2024.
//  Copyright © 2024 mApps.ie. All rights reserved.
//

import LuasAPI
import LuasApp
import SwiftData
import SwiftUI

struct StationView {

  @EnvironmentObject private var appModel: AppModel
  @Environment(\.modelContext) private var modelContext

  @State private var direction: Direction = .both
}

extension StationView: View {

  private var board: (station: TrainStation, trains: TrainsByDirection?)? {
    switch appModel.appState {
    case .foundDueTimes(let trains): return (trains.station, trains)
    case .loadingDueTimes(let station, let cached): return (station, cached)
    default: return nil
    }
  }

  var body: some View {
    if let board {
      StationTimesView(direction: $direction, trainStation: board.station, trains: board.trains)
        .onChange(of: board.station.shortCode, initial: true) { _, code in
          direction = modelContext.directionConsideringStationType(for: code)
        }
    } else {
      statusView
    }
  }

  @ViewBuilder
  private var statusView: some View {
    switch appModel.appState {
    case .idle:
      LuasTextView(text: "LuasWatch is starting...")

    case .gettingLocation:
      LuasTextView(text: "Getting location...")

    case .locationAuthorizationUnknown:
      // WIP we need new approach to trigger location prompt via appModel?
      GrantLocationAuthView(didTapButton: {
        appModel.appState = .gettingLocation
      })

    case .errorGettingLocation:
      LuasTextView(text: appModel.appState.description)

    case .errorGettingStationTooFarAway(let errorMessage):
      LuasTextView(text: errorMessage)

    case .errorGettingDueTimes(let station, let message):
      LuasTextView(text: message, stationName: station.name)
    case .loadingDueTimes, .foundDueTimes:
      EmptyView()
    }
  }
}
