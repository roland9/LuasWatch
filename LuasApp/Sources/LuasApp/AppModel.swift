//
//  Created by Roland Gropmair on 06/01/2024.
//  Copyright © 2024 mApps.ie. All rights reserved.
//

import CoreLocation
import Foundation
import SwiftUI
import OSLog

import LuasAPI

// @Observable does not work -  circular reference?
public class AppModel: ObservableObject {

  let logger = Logger(subsystem: "LuasApp", category: "AppModel")

  @Published public var appState: AppState = .idle

  // Rotated on every selection and fetch, including repeated requests for the same stop.
  public private(set) var forecastID = UUID()

  @discardableResult
  public func invalidateForecast() -> UUID {
    forecastID = UUID()
    return forecastID
  }

  @Published public var appMode: AppMode = .closest {
    didSet {
      invalidateForecast()
      do {
        let encoded = try JSONEncoder().encode(appMode)
        UserDefaults.standard.set(encoded, forKey: "AppMode")

        switch appMode {

        case .closest, .closestOtherLine:
          self.selectedStation = nil
        case .favourite(let station), .nearby(let station),
          .specific(let station), .recents(let station):
          self.selectedStation = station
        }
        NotificationCenter.default.post(
          Notification(name: Notification.Name("LuasWatch.RetriggerTimer")))

      } catch {
        logger.error("error encoding appMode \(error)")
      }
    }
  }

  // WIP do we need both - appMode & selectedStation??
  // don't need to save here, because we also set the appMode above - which gets saved
  // in fact, ideally we could get rid of the selectedStation - because it's part of the appMode??!!
  @Published public var selectedStation: TrainStation?

  @Published public var latestLocation: CLLocation?

// maybe not required for iOS?
  @Published public var allowStationTabviewUpdates: Bool = true

  @Published public var locationDenied: Bool = false

  public var highlightedStation: TrainStation? {
    if case .specific(let specificStation) = appMode {
      return specificStation
    }

    return nil
  }

  #if DEBUG
    // so we can simulate app state in a sequence
    public let mockMode = false
  #endif

  public init() {
    if let storedAppModeData = UserDefaults.standard.object(forKey: "AppMode")
      as? Data,
      let storedAppMode = try? JSONDecoder().decode(
        AppMode.self, from: storedAppModeData)
    {
      self.appMode = storedAppMode

      switch storedAppMode {

      case .closest, .closestOtherLine:
        self.selectedStation = nil
      case .favourite(let station), .nearby(let station),
        .specific(let station), .recents(let station):
        self.selectedStation = station
      // we don't need to trigger here do we?
      // NotificationCenter.default.post(Notification(name: Notification.Name("LuasWatch.RetriggerTimer")))
      }

    } else {
      self.appMode = .closest
      self.selectedStation = nil
    }
  }

  #if DEBUG
  // for SwiftUI Previews
  public init(_ state: AppState) {
    self.appState = state
  }
  public init(_ state: AppState,
              userLocation: CLLocation) {
    self.appState = state
    self.latestLocation = userLocation
  }
  #endif
}
