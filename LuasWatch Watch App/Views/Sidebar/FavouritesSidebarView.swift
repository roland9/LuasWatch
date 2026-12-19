//
//  Created by Roland Gropmair on 01/01/2024.
//  Copyright © 2024 mApps.ie. All rights reserved.
//

import LuasAPI
import LuasApp
import SwiftData
import SwiftUI

struct FavouritesSidebarView {

  @EnvironmentObject var appModel: AppModel
  @Environment(\.modelContext) private var modelContext

  @Query(sort: \FavouriteStation.dateAdded, order: .reverse)

  private var favouriteStations: [FavouriteStation]
  private static let trainStations = TrainStations()
}

extension FavouritesSidebarView: View {

  private var uniqueFavouriteStations: [FavouriteStation] {
    var seen = Set<String>()
    return favouriteStations.filter { seen.insert($0.shortCode).inserted }
  }

  var body: some View {

    if !uniqueFavouriteStations.isEmpty {

      ForEach(uniqueFavouriteStations) { station in

        let station =
          Self.trainStations.station(shortCode: station.shortCode)
          ?? TrainStation.unknown

        StationRow(
          station: station,
          isHighlighted: isHighlighted(for: station.name),
          action: {
            appModel.appMode = .favourite(station)
          })

      }.onDelete(perform: { indexSet in

        if let index = indexSet.first,
          let item = uniqueFavouriteStations[safe: index]
        {
          modelContext.deleteAllFavouriteStations(shortCode: item.shortCode)
        }
      })

    } else {

      VStack {
        Text("No favourite stations yet")
          .font(.title3)
          .padding()
          .foregroundColor(.primary)
        Text("Add one by tapping the plus button")
          .font(.caption)
          .multilineTextAlignment(.center)
          .foregroundColor(.gray)
      }

    }
  }

  private func isHighlighted(for station: String) -> Bool {
    if case .favourite(let favStation) = appModel.appMode,
      favStation.name == station
    {
      return true
    } else {
      return false
    }
  }
}

#if DEBUG

  #Preview("Favourites") {

    List {
      Section {
        FavouritesSidebarView()
      } header: {
        FavouritesHeaderView()
      }
      .modelContainer(Previews().container)
      .environmentObject(
        makeAppModel(state: .foundDueTimes(trainsOneWayStation)))
    }
  }

  #Preview("Favourites (empty)") {

    List {
      Section {
        FavouritesSidebarView()
      } header: {
        FavouritesHeaderView()
      }
      .modelContainer(Previews(addSample: false).container)
    }
  }
#endif
