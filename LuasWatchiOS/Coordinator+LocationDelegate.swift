//
//  Coordinator+LocationDelegate.swift
//  LuasWatchiOS
//

import CoreLocation
import LuasAPI
import LuasApp

extension Coordinator: LocationDelegate {

  func didFail(_ delegateError: LocationDelegateError) {
    logger.error("error \(delegateError)")

    appModel.latestLocation = nil

    switch delegateError {
    case .locationServicesNotEnabled:
      appModel.locationDenied = true
      if appModel.appMode.needsLocation {
        updateWithAnimation(to: .errorGettingLocation("Location Services are disabled. Enable them in Settings or choose a stop from the Map or Stations tab."))
      }

    case .locationAccessDenied:
      appModel.locationDenied = true
      if appModel.appMode.needsLocation {
        updateWithAnimation(to: .errorGettingLocation("Location access is off. Allow Location in Settings for nearest stops, or pick any station from the Map or Stations tab."))
      }

    case .locationManagerError(let error):
      if appModel.appMode.needsLocation {
        updateWithAnimation(to: .errorGettingLocation(error.localizedDescription))
      }
    }
  }

  func didEnableLocation() {
    appModel.locationDenied = false
    location.start()
  }

  func didGetLocation(_ location: CLLocation) {
    appModel.locationDenied = false
    appModel.latestLocation = location

    let allStations = TrainStations()

    if let station = appModel.appMode.specificStation {
      // Only fetch if we don't already have active data for this station
      if previouslyLoadedTrains?.for.shortCode != station.shortCode {
        handle(station)
      }
      return
    }

    if let closestStation = allStations.closestStation(from: location) {
      // Check if user is reasonably close to Dublin (< 50 km)
      if closestStation.location.distance(from: location) > 50_000 {
        updateWithAnimation(to: .errorGettingStationTooFarAway(LuasStrings.tooFarAway))
        return
      }

      if appModel.appMode == .closest {
        handle(closestStation)
      } else if appModel.appMode == .closestOtherLine,
        let closestOtherLine = allStations.closestStation(
          from: location, route: closestStation.route.other)
      {
        handle(closestOtherLine)
      } else {
        handle(closestStation)
      }
    } else {
      updateWithAnimation(to: .errorGettingStationTooFarAway(LuasStrings.tooFarAway))
    }
  }

  internal func handle(_ station: TrainStation) {
    Task { @MainActor in
      await fetchDueTimes(for: station)
    }
  }

  @MainActor
  internal func fetchDueTimes(for station: TrainStation) async {
    appModel.selectedStation = station

    if let cachedTrains = previouslyLoadedTrains,
      cachedTrains.for.shortCode == station.shortCode
    {
      appModel.appState = .loadingDueTimes(station, cachedTrains: cachedTrains.trains)
    } else {
      appModel.appState = .loadingDueTimes(station, cachedTrains: nil)
    }

    do {
      logger.debug("calling API for station \(station.name) ...")
      let trains = try await self.api.dueTimes(for: station)
      logger.debug("... got trains for \(station.name)")

      // Guard against stale async response if user switched stations mid-flight
      if let activeSpecific = appModel.appMode.specificStation,
        activeSpecific.shortCode != station.shortCode
      {
        return
      }

      previouslyLoadedTrains = (for: station, trains: trains)
      feedStatus.lastUpdated = Date()
      updateWithAnimation(to: .foundDueTimes(trains))
    } catch {
      logger.error("...caught error \(error.localizedDescription)")

      if let activeSpecific = appModel.appMode.specificStation,
        activeSpecific.shortCode != station.shortCode
      {
        return
      }

      previouslyLoadedTrains = nil

      if let apiError = error as? APIError {
        switch apiError {
        case .noTrainsButMessageFromAPI(let message):
          updateWithAnimation(to: .errorGettingDueTimes(station, message))
        case .noTrains:
          updateWithAnimation(to: .errorGettingDueTimes(station, LuasStrings.noTrainsErrorMessage))
        case .invalidXML:
          updateWithAnimation(to: .errorGettingDueTimes(station, "Unable to read the live Luas feed right now."))
        }
      } else if (error as NSError).code == NSURLErrorNotConnectedToInternet {
        updateWithAnimation(
          to: .errorGettingDueTimes(
            station,
            "No internet connection. Check your connection and pull down to retry."
          )
        )
      } else {
        updateWithAnimation(
          to: .errorGettingDueTimes(
            station,
            LuasStrings.errorGettingDueTimes(station: station.name)
          )
        )
      }
    }
  }
}
