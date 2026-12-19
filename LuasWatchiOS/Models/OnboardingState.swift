//
//  OnboardingState.swift
//  LuasWatchiOS
//

import CoreLocation
import Foundation

struct OnboardingState {
  static let completedKey = "LuasWatchiOS.hasCompletedOnboarding"
  static let legacyAppModeKey = "AppMode"

  private let defaults: UserDefaults
  private let initialCompleted: Bool

  /// IMPORTANT: Instantiate `OnboardingState` *before* `AppModel()` so the legacy `AppMode`
  /// upgrader check inspects `UserDefaults` prior to `AppModel.init()` writing `.closest`.
  init(defaults: UserDefaults = .standard) {
    self.defaults = defaults
    if defaults.bool(forKey: Self.completedKey) {
      self.initialCompleted = true
    } else if defaults.object(forKey: Self.legacyAppModeKey) != nil {
      defaults.set(true, forKey: Self.completedKey)
      self.initialCompleted = true
    } else {
      self.initialCompleted = false
    }
  }

  var hasCompletedOnboarding: Bool {
    defaults.bool(forKey: Self.completedKey) || initialCompleted
  }

  func markCompleted() {
    defaults.set(true, forKey: Self.completedKey)
  }

  func reset() {
    defaults.removeObject(forKey: Self.completedKey)
  }

  func shouldShowLocationPrePrompt(authorizationStatus: CLAuthorizationStatus) -> Bool {
    !hasCompletedOnboarding && authorizationStatus == .notDetermined
  }
}
