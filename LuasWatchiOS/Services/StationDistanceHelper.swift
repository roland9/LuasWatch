//
//  StationDistanceHelper.swift
//  LuasWatchiOS
//

import CoreLocation
import Foundation
import LuasAPI
import MapKit

enum StationDistanceHelper {
  /// Average urban walking speed (~4.8 km/h = 80 meters/minute).
  static let walkingMetersPerMinute: Double = 80.0
  /// Beyond this distance, catchability hints aren't useful (user isn't walking to the stop).
  static let maxWalkableDistanceMeters: Double = 2_500.0

  static func distanceMeters(from userLocation: CLLocation, to station: TrainStation) -> CLLocationDistance {
    station.location.distance(from: userLocation)
  }

  static func formattedDistance(from userLocation: CLLocation, to station: TrainStation) -> String {
    formattedDistance(meters: distanceMeters(from: userLocation, to: station))
  }

  static func formattedDistance(meters: CLLocationDistance) -> String {
    if meters < 50 {
      return "At stop"
    } else if meters < 1_000 {
      let rounded = Int((meters / 10.0).rounded() * 10.0)
      return "\(rounded) m"
    } else if meters < 10_000 {
      return String(format: "%.1f km", meters / 1_000.0)
    } else {
      return "\(Int((meters / 1_000.0).rounded())) km"
    }
  }

  /// Estimated walking minutes, or nil if user is already at the stop (<50m) or > 2.5km away.
  static func estimatedWalkMinutes(from userLocation: CLLocation, to station: TrainStation) -> Int? {
    estimatedWalkMinutes(meters: distanceMeters(from: userLocation, to: station))
  }

  static func estimatedWalkMinutes(meters: CLLocationDistance) -> Int? {
    guard meters >= 50, meters <= maxWalkableDistanceMeters else { return nil }
    return max(1, Int(ceil(meters / walkingMetersPerMinute)))
  }

  /// Parses numeric departure minutes from a `Train.dueTime` string ("DUE" -> 0, "5" -> 5).
  static func parsedDueMinutes(from dueTime: String) -> Int? {
    let trimmed = dueTime.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    if trimmed == "due" {
      return 0
    }
    return Int(trimmed)
  }

  enum Catchability: Equatable {
    case comfortable
    case tight
    case unlikely
    case unknown
  }

  /// Compares upcoming tram due time against walking minutes to help commuters decide whether to hurry.
  static func catchability(dueTime: String, walkMinutes: Int?) -> Catchability {
    guard let walkMinutes, let dueMins = parsedDueMinutes(from: dueTime) else {
      return .unknown
    }
    if dueMins < walkMinutes {
      return .unlikely
    } else if dueMins <= walkMinutes + 1 {
      return .tight
    } else {
      return .comfortable
    }
  }

  /// Opens Apple Maps with walking directions directly to the station.
  static func openWalkingDirections(to station: TrainStation) {
    let placemark = MKPlacemark(coordinate: station.location.coordinate)
    let mapItem = MKMapItem(placemark: placemark)
    mapItem.name = "\(station.name) Luas Stop"
    mapItem.openInMaps(launchOptions: [
      MKLaunchOptionsDirectionsModeKey: MKLaunchOptionsDirectionsModeWalking
    ])
  }
}
