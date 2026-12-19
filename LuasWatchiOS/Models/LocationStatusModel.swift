//
//  LocationStatusModel.swift
//  LuasWatchiOS
//

import CoreLocation
import Foundation
import LuasAPI
import Observation

enum OnboardingLocationPhase: Equatable {
  case awaitingPermission
  case locating
  case foundInDublin(TrainStation, distanceMeters: CLLocationDistance)
  case outsideDublin
  case denied
  case timedOut
}

@MainActor
@Observable
final class LocationStatusModel {
  var authorizationStatus: CLAuthorizationStatus
  var isAcquiringLocation: Bool = false
  var didTimeOutWaitingForLocation: Bool = false

  init(initialStatus: CLAuthorizationStatus = CLLocationManager().authorizationStatus) {
    self.authorizationStatus = initialStatus
  }

  var isAuthorized: Bool {
    authorizationStatus == .authorizedWhenInUse || authorizationStatus == .authorizedAlways
  }

  var isDenied: Bool {
    authorizationStatus == .denied || authorizationStatus == .restricted
  }

  func phase(
    latestLocation: CLLocation?,
    directory: TrainStations = TrainStations()
  ) -> OnboardingLocationPhase {
    if isDenied {
      return .denied
    }

    if authorizationStatus == .notDetermined {
      return .awaitingPermission
    }

    if let latestLocation, let closest = directory.closestStation(from: latestLocation) {
      let distance = closest.location.distance(from: latestLocation)
      if distance <= StationDistanceHelper.dublinAreaRadiusMeters {
        return .foundInDublin(closest, distanceMeters: distance)
      } else {
        return .outsideDublin
      }
    }

    if didTimeOutWaitingForLocation {
      return .timedOut
    }

    return .locating
  }

  /// Returns true when the CoreLocation error is the transient `CLError.locationUnknown` (code 0)
  /// indicating CoreLocation is still acquiring an initial GPS fix.
  nonisolated static func isTransientLocationUnknown(_ error: Error) -> Bool {
    let nsError = error as NSError
    return nsError.domain == kCLErrorDomain
      && nsError.code == CLError.Code.locationUnknown.rawValue
  }

  nonisolated static let friendlyLocationUnavailableMessage =
    "Couldn't get a GPS fix right now. Pick any stop from Stations or Map, or tap Retry."
}
