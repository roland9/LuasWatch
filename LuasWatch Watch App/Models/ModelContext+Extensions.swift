//
//  Created by Roland Gropmair on 04/02/2024.
//  Copyright © 2024 mApps.ie. All rights reserved.
//

import LuasAPI
import LuasApp
import SwiftData
import SwiftUI

extension ModelContext {

  func doesFavouriteStationExist(shortCode: String) -> Bool {
    favouriteStation(shortCode: shortCode) != nil
  }

  func favouriteStations(shortCode: String) -> [FavouriteStation] {
    let descriptor = FetchDescriptor<FavouriteStation>(
      predicate: #Predicate {
        $0.shortCode == shortCode
      },
      sortBy: [SortDescriptor(\FavouriteStation.dateAdded, order: .forward)]
    )

    return (try? fetch(descriptor)) ?? []
  }

  func favouriteStation(shortCode: String) -> FavouriteStation? {
    favouriteStations(shortCode: shortCode).first
  }

  func deleteAllFavouriteStations(shortCode: String) {
    let matches = favouriteStations(shortCode: shortCode)
    guard !matches.isEmpty else { return }
    for match in matches {
      delete(match)
    }
    try? save()
  }

  func toggleFavouriteStation(shortCode: String) {
    let matches = favouriteStations(shortCode: shortCode)
    if !matches.isEmpty {
      for match in matches {
        delete(match)
      }
    } else {
      insert(FavouriteStation(shortCode: shortCode))
    }
    try? save()
  }

  /// Removes duplicate FavouriteStation rows caused by multi-device CloudKit sync
  /// (CloudKit disallows @Attribute(.unique)). Keeps the earliest record per shortCode
  /// so all synced devices deterministically converge on the same canonical entry.
  @discardableResult
  func deduplicateFavourites() -> Int {
    let descriptor = FetchDescriptor<FavouriteStation>(
      sortBy: [SortDescriptor(\FavouriteStation.dateAdded, order: .forward)]
    )
    guard let all = try? fetch(descriptor), all.count > 1 else { return 0 }

    var seen = Set<String>()
    var removedCount = 0
    for record in all {
      if seen.contains(record.shortCode) {
        delete(record)
        removedCount += 1
      } else {
        seen.insert(record.shortCode)
      }
    }

    if removedCount > 0 {
      try? save()
    }
    return removedCount
  }

  /// Removes duplicate StationDirection rows caused by multi-device CloudKit sync.
  @discardableResult
  func deduplicateDirections() -> Int {
    let descriptor = FetchDescriptor<StationDirection>()
    guard let all = try? fetch(descriptor), all.count > 1 else { return 0 }

    var seen = Set<String>()
    var removedCount = 0
    for record in all {
      if seen.contains(record.shortCode) {
        delete(record)
        removedCount += 1
      } else {
        seen.insert(record.shortCode)
      }
    }

    if removedCount > 0 {
      try? save()
    }
    return removedCount
  }

  func deduplicateSyncedRecords() {
    deduplicateFavourites()
    deduplicateDirections()
  }

  internal func direction(for shortCode: String) throws -> [StationDirection] {

    let descriptor = FetchDescriptor<StationDirection>(
      predicate: #Predicate {
        $0.shortCode == shortCode
      })

    return try fetch(descriptor)
  }

  func directionConsideringStationType(for shortCode: String) -> Direction {

    guard let station = TrainStations().station(shortCode: shortCode) else {
      return .both
    }

    if station.isFinalStop || station.stationType == .oneway {
      return .both  // because we're not sure whether API returns the trains in inbound or outbound array
    } else {

      // only now that we checked the stationType, we check the DB
      if let obj = try? direction(for: shortCode).first {
        return obj.direction
      } else {
        return .both
      }
    }
  }

  func createOrUpdate(shortCode: String, to direction: Direction) {

    if let matches = try? self.direction(for: shortCode), let primary = matches.first {
      primary.direction = direction
      for duplicate in matches.dropFirst() {
        delete(duplicate)
      }
      try? save()
      return
    }

    insert(StationDirection(shortCode: shortCode, direction: direction))
    try? save()
  }
}
