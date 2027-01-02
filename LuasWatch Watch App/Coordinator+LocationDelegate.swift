//
//  Created by Roland Gropmair on 13/01/2024.
//  Copyright © 2024 mApps.ie. All rights reserved.
//

import CoreLocation
import LuasAPI
import LuasApp

extension Coordinator: LocationDelegate {

  func didFail(_ delegateError: LocationDelegateError) {
    logger.error("error \(delegateError)")

    guard appModel.appMode.needsLocation else { return }
    appModel.invalidateForecast()
    appModel.latestLocation = nil

    switch delegateError {

    case .locationServicesNotEnabled:
      appModel.locationDenied = true

      updateWithAnimation(to: .errorGettingLocation(LuasStrings.locationServicesDisabled))

    case .locationAccessDenied:
      appModel.locationDenied = true

      // that does not show up -> do I need to set appModel.selectedStation =
      updateWithAnimation(to: .errorGettingLocation(LuasStrings.locationAccessDenied))

    case .locationManagerError(let error):
      updateWithAnimation(to: .errorGettingLocation(error.localizedDescription))
    }
  }

  func didEnableLocation() {
    appModel.locationDenied = false

    #if DEBUG
      if isRunningUnitTests() { return }
    #endif

    if appModel.appMode.needsLocation {
      location.start()
    } else {
      logger.info("no location auth needed for the current appMode \(self.appModel.appMode)")
    }
  }

  func didGetLocation(_ location: CLLocation) {

    appModel.locationDenied = false
    appModel.latestLocation = location

    // //////////////////////////////////////////////
    // step 2: we have location -> now find station
    let allStations = TrainStations()

    if let station = appModel.appMode.specificStation {
      handle(station)
      return
    }

    guard
      let station = allStations.automaticStation(
        from: location, otherLine: appModel.appMode == .closestOtherLine
      )
    else {
      appModel.invalidateForecast()
      appModel.selectedStation = nil
      updateWithAnimation(to: .errorGettingStationTooFarAway(LuasStrings.tooFarAway))
      return
    }
    handle(station)
  }

  internal func handle(
    _ closestStation: TrainStation
  ) {
    appModel.selectedStation = closestStation

    if appModel.allowStationTabviewUpdates {
      if let cachedTrains = previouslyLoadedTrains,
        cachedTrains.for.name == closestStation.name
      {
        /// only use the cached trains list if they actually match the station we're about to load
        /// (otherwise the UI looks wrong, e.g. might show the incorrect line color

        /// DON'T use updateWithAnimation() here, at first launch it shows empty content?!?
        appModel.appState = .loadingDueTimes(
          closestStation, cachedTrains: cachedTrains.trains)
      } else {

        /// DON'T use updateWithAnimation() here, at first launch it shows empty content?!?
        appModel.appState = .loadingDueTimes(
          closestStation, cachedTrains: nil)
      }
    } else {
      logger.debug("SidebarView is up -> ignore so we don't interfere UI")
    }

    // //////////////////////////////////////////////
    // step 3: get due times from API
    let requestID = appModel.invalidateForecast()
    Task { @MainActor in
      guard requestID == appModel.forecastID else { return }
      do {

        logger.debug("calling API for station \(closestStation.name) ...")

        let trains = try await self.api.dueTimes(for: closestStation)

        logger.debug("... got trains \(String(describing: trains))")

        guard requestID == appModel.forecastID else { return }
        previouslyLoadedTrains = (for: closestStation, trains: trains)
        if appModel.allowStationTabviewUpdates {
          updateWithAnimation(to: .foundDueTimes(trains))
        } else {
          logger.debug("SidebarView is up -> ignore so we don't interfere UI")
        }

      } catch {

        logger.error("...caught error \(error.localizedDescription)")

        guard requestID == appModel.forecastID else { return }
        previouslyLoadedTrains = nil

        guard appModel.allowStationTabviewUpdates else {
          logger.debug("SidebarView is up -> ignore so we don't interfere UI")
          return
        }

        if let apiError = error as? APIError {

          switch apiError {

          case .noTrainsButMessageFromAPI(let message):
            updateWithAnimation(
              to: .errorGettingDueTimes(
                closestStation,
                message))

          case .noTrains:
            updateWithAnimation(
              to: .errorGettingDueTimes(
                closestStation,
                LuasStrings.noTrainsErrorMessage))

          case .invalidXML:
            updateWithAnimation(
              to: .errorGettingDueTimes(
                closestStation,
                "Error reading server response"))
          }

        } else if (error as NSError).code == NSURLErrorNotConnectedToInternet {
          updateWithAnimation(
            to: .errorGettingDueTimes(
              closestStation,
              LuasStrings.errorNoInternet
            )
          )
        } else {
          updateWithAnimation(
            to: .errorGettingDueTimes(
              closestStation,
              LuasStrings.errorGettingDueTimes(
                station: closestStation.name
              )
            )
          )
        }
      }
    }
  }
}
