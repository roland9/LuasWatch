//
//  Created by Roland Gropmair on 13/01/2024.
//  Copyright © 2024 mApps.ie. All rights reserved.
//

import CoreLocation

extension CLLocation {

  func isQuiteRecent() -> Bool {
    timestamp.timeIntervalSinceNow > -20.0
  }

  /// Locations older than 2 minutes shouldn't be used to dim/grey out upcoming trams
  /// (e.g., when returning to the app after walking toward a favourite stop).
  func isFreshForWalkingHints(now: Date = Date()) -> Bool {
    now.timeIntervalSince(timestamp) < 120.0
  }
}

extension CLAuthorizationStatus {

  func localizedErrorMessage() -> String? {
    switch self {
    case .notDetermined:
      return NSLocalizedString("auth status not determined (yet)", comment: "")

    case .restricted:
      return NSLocalizedString("auth status restricted", comment: "")

    case .denied:
      return NSLocalizedString("auth status denied", comment: "")

    default:
      return nil
    }
  }
}
