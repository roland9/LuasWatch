//
//  RecentStationsStore.swift
//  LuasWatchiOS
//

import Foundation
import LuasAPI
import Observation

@MainActor
@Observable
final class RecentStationsStore {
  private let defaults: UserDefaults
  private let storageKey: String
  private let maxCount: Int

  private(set) var recentShortCodes: [String] = []

  init(
    defaults: UserDefaults = .standard,
    storageKey: String = "LuasWatchiOS.RecentStationShortCodes",
    maxCount: Int = 5
  ) {
    self.defaults = defaults
    self.storageKey = storageKey
    self.maxCount = maxCount
    self.recentShortCodes = defaults.stringArray(forKey: storageKey) ?? []
  }

  func record(_ station: TrainStation) {
    record(shortCode: station.shortCode)
  }

  func record(shortCode: String) {
    var updated = recentShortCodes.filter { $0 != shortCode }
    updated.insert(shortCode, at: 0)
    if updated.count > maxCount {
      updated = Array(updated.prefix(maxCount))
    }
    recentShortCodes = updated
    defaults.set(updated, forKey: storageKey)
  }

  func clear() {
    recentShortCodes = []
    defaults.removeObject(forKey: storageKey)
  }

  func stations(from directory: TrainStations = TrainStations()) -> [TrainStation] {
    recentShortCodes.compactMap { directory.station(shortCode: $0) }
  }
}
