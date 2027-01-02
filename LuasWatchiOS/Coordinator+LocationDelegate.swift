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

    switch delegateError {
    case .locationServicesNotEnabled:
      appModel.latestLocation = nil
      appModel.locationDenied = true
      cancelLocationGraceTimer()
      Task { @MainActor in
        locationStatus.authorizationStatus = .denied
        locationStatus.isAcquiringLocation = false
        locationStatus.didTimeOutWaitingForLocation = false
      }
      if appModel.appMode.needsLocation {
        appModel.invalidateForecast()
        updateWithAnimation(
          to: .errorGettingLocation(
            "Location Services are disabled. Enable them in Settings or choose a stop from the Map or Stations tab."
          )
        )
      }

    case .locationAccessDenied:
      appModel.latestLocation = nil
      appModel.locationDenied = true
      cancelLocationGraceTimer()
      Task { @MainActor in
        locationStatus.authorizationStatus = .denied
        locationStatus.isAcquiringLocation = false
        locationStatus.didTimeOutWaitingForLocation = false
      }
      if appModel.appMode.needsLocation {
        appModel.invalidateForecast()
        updateWithAnimation(
          to: .errorGettingLocation(
            "Location access is off. Allow Location in Settings for nearest stops, or pick any station from the Map or Stations tab."
          )
        )
      }

    case .locationManagerError(let error):
      if LocationStatusModel.isTransientLocationUnknown(error) {
        // Per CoreLocation docs, CLError.locationUnknown (kCLErrorDomain error 0) is transient
        // while GPS warms up. Keep acquiring quietly within the grace window instead of flashing
        // a raw system error.
        logger.info("Ignoring transient CLError.locationUnknown while waiting for GPS fix")
        Task { @MainActor in
          if !locationStatus.didTimeOutWaitingForLocation {
            locationStatus.isAcquiringLocation = true
            startLocationGraceTimerIfNeeded()
          }
        }
        if appModel.appMode.needsLocation && appModel.appState == .idle {
          updateWithAnimation(to: .gettingLocation)
        }
        return
      }

      appModel.latestLocation = nil
      cancelLocationGraceTimer()
      Task { @MainActor in
        locationStatus.isAcquiringLocation = false
        locationStatus.didTimeOutWaitingForLocation = true
      }
      if appModel.appMode.needsLocation {
        appModel.invalidateForecast()
        updateWithAnimation(
          to: .errorGettingLocation(LocationStatusModel.friendlyLocationUnavailableMessage)
        )
      }
    }
  }

  func didEnableLocation() {
    appModel.locationDenied = false
    Task { @MainActor in
      locationStatus.authorizationStatus = .authorizedWhenInUse
      locationStatus.didTimeOutWaitingForLocation = false
      locationStatus.isAcquiringLocation = true
      startLocationGraceTimerIfNeeded()
    }
    if appModel.appMode.needsLocation && appModel.appState == .idle {
      updateWithAnimation(to: .gettingLocation)
    }
    location.start()
  }

  func didGetLocation(_ location: CLLocation) {
    appModel.locationDenied = false
    appModel.latestLocation = location
    cancelLocationGraceTimer()
    Task { @MainActor in
      let currentAuth = CLLocationManager().authorizationStatus
      if currentAuth != .notDetermined {
        locationStatus.authorizationStatus = currentAuth
      } else {
        locationStatus.authorizationStatus = .authorizedWhenInUse
      }
      locationStatus.isAcquiringLocation = false
      locationStatus.didTimeOutWaitingForLocation = false
    }

    let allStations = TrainStations()

    if let station = appModel.appMode.specificStation {
      // Only fetch if we don't already have active data for this station
      if previouslyLoadedTrains?.for.shortCode != station.shortCode {
        handle(station)
      }
      return
    }

    guard let station = allStations.automaticStation(
      from: location, otherLine: appModel.appMode == .closestOtherLine
    ) else {
      appModel.invalidateForecast()
      appModel.selectedStation = nil
      updateWithAnimation(to: .errorGettingStationTooFarAway(LuasStrings.tooFarAway))
      return
    }
    handle(station)
  }

  internal func handle(_ station: TrainStation) {
    let requestID = appModel.invalidateForecast()
    Task { @MainActor in
      await fetchDueTimes(for: station, requestID: requestID)
    }
  }

  @MainActor
  internal func fetchDueTimes(for station: TrainStation, requestID: UUID) async {
    guard requestID == appModel.forecastID else { return }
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

      guard requestID == appModel.forecastID else { return }

      previouslyLoadedTrains = (for: station, trains: trains)
      feedStatus.lastUpdated = Date()
      updateWithAnimation(to: .foundDueTimes(trains))
    } catch {
      guard requestID == appModel.forecastID else { return }
      logger.error("Forecast failed: \(error.localizedDescription)")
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
