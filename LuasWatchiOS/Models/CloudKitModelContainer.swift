//
//  CloudKitModelContainer.swift
//  LuasWatchiOS
//

import Foundation
import OSLog
import SwiftData

enum CloudKitModelContainer {
  static let containerIdentifier = "iCloud.ie.mapps.LuasWatch"
  private static let logger = Logger(subsystem: "LuasWatchiOS", category: "CloudKitModelContainer")

  static func makeContainer() -> ModelContainer {
    let schema = Schema([
      FavouriteStation.self,
      StationDirection.self,
    ])

    // Try CloudKit-backed private database first so favourites & directions sync with watchOS.
    let cloudConfig = ModelConfiguration(
      schema: schema,
      isStoredInMemoryOnly: false,
      cloudKitDatabase: .private(containerIdentifier)
    )

    do {
      let container = try ModelContainer(for: schema, configurations: [cloudConfig])
      logger.info("Initialized SwiftData ModelContainer with CloudKit (\(containerIdentifier, privacy: .public))")
      return container
    } catch {
      logger.warning("CloudKit ModelContainer unavailable (\(error.localizedDescription, privacy: .public)); falling back to local store")
    }

    let localConfig = ModelConfiguration(
      schema: schema,
      isStoredInMemoryOnly: false,
      cloudKitDatabase: .none
    )

    do {
      return try ModelContainer(for: schema, configurations: [localConfig])
    } catch {
      fatalError("Could not create local ModelContainer: \(error)")
    }
  }
}
