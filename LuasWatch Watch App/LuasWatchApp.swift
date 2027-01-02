//
//  Created by Roland Gropmair on 13/05/2023.
//  Copyright © 2023 mApps.ie. All rights reserved.
//

import CoreData
import LuasAPI
import LuasApp
import OSLog
import SwiftData
import SwiftUI

@main
struct LuasWatch_Watch_App: App {

  let logger = Logger(subsystem: "LuasWatch", category: "LuasWatch_Watch_App")

  @Environment(\.scenePhase) var scenePhase

  private var sharedModelContainer: ModelContainer = {
    let schema = Schema([
      FavouriteStation.self,
      StationDirection.self,
    ])
    let cloudConfiguration = ModelConfiguration(
      schema: schema,
      isStoredInMemoryOnly: false,
      cloudKitDatabase: .private("iCloud.ie.mapps.LuasWatch")
    )

    if let container = try? ModelContainer(for: schema, configurations: [cloudConfiguration]) {
      return container
    }

    let localConfiguration = ModelConfiguration(
      schema: schema,
      isStoredInMemoryOnly: false,
      cloudKitDatabase: .none
    )

    do {
      return try ModelContainer(for: schema, configurations: [localConfiguration])
    } catch {
      fatalError("Could not create ModelContainer: \(error)")
    }
  }()

  private let appModel = AppModel()
  private let location = Location()
  private var mainCoordinator: Coordinator!

  init() {
    mainCoordinator = Coordinator(
      appModel: appModel,
      location: location)

    #if DEBUG
      if isRunningUnitTests() { return }
      if let sample = WatchBoardSample.launchSample {
        appModel.appState = sample.state
        if case .foundDueTimes(let trains) = appModel.appState {
          appModel.selectedStation = trains.station
        } else if case .errorGettingDueTimes(let station, _) = appModel.appState {
          appModel.selectedStation = station
        }
        return
      }
    #endif

    mainCoordinator.start()
  }

  var body: some Scene {

    WindowGroup {
      LuasMainScreen()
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

    .onChange(of: scenePhase) {
      switch scenePhase {
      case .background, .inactive:
        logger.info("App did enter background or because inactive -> invalidateTimer")
        mainCoordinator.invalidateTimer()

      case .active:
        logger.info("App became active -> fireAndScheduleTimer")
        sharedModelContainer.mainContext.deduplicateSyncedRecords()

        #if DEBUG
          if appModel.mockMode || WatchBoardSample.launchSample != nil || isRunningUnitTests() {
            return
          }
        #endif

        mainCoordinator.fireAndScheduleTimer()

      @unknown default:
        break
      }
    }
  }
}
