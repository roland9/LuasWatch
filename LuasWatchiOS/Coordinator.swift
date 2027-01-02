//
//  Coordinator.swift
//  LuasWatchiOS
//

import Combine
import CoreLocation
import Foundation
import Observation
import OSLog

import LuasAPI
import LuasApp

@MainActor
@Observable
final class LiveFeedStatus {
  var lastUpdated: Date?
  var isManuallyRefreshing: Bool = false
}

class Coordinator: NSObject {

  internal let appModel: AppModel
  internal var location: Location
  internal let api: LuasAPI
  let feedStatus: LiveFeedStatus
  let locationStatus: LocationStatusModel

  private var isDeferringLocationPrompt: Bool
  private var timer: Timer?
  private static let refreshInterval = 12.0
  private static let locationGraceTimeoutSeconds: UInt64 = 8
  private var cancellable: AnyCancellable?
  private var retriggerObserver: NSObjectProtocol?
  internal var locationGraceTask: Task<Void, Never>?

  internal var previouslyLoadedTrains: (for: TrainStation, trains: TrainsByDirection)?

  let logger = Logger(subsystem: "LuasWatchiOS", category: "Coordinator")

  init(
    appModel: AppModel,
    location: Location,
    feedStatus: LiveFeedStatus,
    locationStatus: LocationStatusModel,
    api: LuasAPI = LuasAPI(session: URLSession.shared),
    deferInitialLocationPrompt: Bool = false
  ) {
    self.api = api
    self.appModel = appModel
    self.location = location
    self.feedStatus = feedStatus
    self.locationStatus = locationStatus
    self.isDeferringLocationPrompt = deferInitialLocationPrompt
    super.init()

    self.cancellable = appModel.$appState
      .sink { [weak self] newAppState in
        guard let self else { return }
        if case .gettingLocation = newAppState, !self.isDeferringLocationPrompt {
          self.location.promptLocationAuth()
        }
      }
  }

  deinit {
    cancellable?.cancel()
    locationGraceTask?.cancel()
    if let retriggerObserver {
      NotificationCenter.default.removeObserver(retriggerObserver)
    }
  }

  func start() {
    #if DEBUG
      if appModel.mockMode == true {
        appModel.appState = .foundDueTimes(trainsGreen)
        return
      }
    #endif

    location.delegate = self

    if isDeferringLocationPrompt {
      logger.info("Deferring initial location permission prompt until pre-permission screen completes")
    } else {
      if appModel.appMode.needsLocation {
        logger.info(
          "need location auth for current appMode \(self.appModel.appMode) -> prompt for location auth"
        )
        location.promptLocationAuth()
      } else {
        logger.info(
          "no location auth needed for the current appMode \(self.appModel.appMode)"
        )
        // Also request location quietly if already authorized so distances & map user location work
        location.promptLocationAuth()
      }
    }

    retriggerObserver = NotificationCenter.default.addObserver(
      forName: Notification.Name("LuasWatch.RetriggerTimer"),
      object: nil, queue: .main
    ) { [weak self] _ in
      self?.fireAndScheduleTimer()
    }
  }

  /// Called when the user taps "Continue" on the pre-permission onboarding explanation screen.
  @MainActor
  func requestLocationPermission() {
    logger.info("User tapped Continue on pre-permission screen -> prompting location auth")
    isDeferringLocationPrompt = false
    location.promptLocationAuth()
  }

  /// Manually retries GPS acquisition with a fresh grace window (e.g., after an 8s timeout).
  @MainActor
  func retryLocation() {
    logger.info("Manual location retry requested")
    isDeferringLocationPrompt = false
    locationStatus.didTimeOutWaitingForLocation = false
    locationStatus.isAcquiringLocation = true
    if appModel.appMode.needsLocation {
      updateWithAnimation(to: .gettingLocation)
    }
    cancelLocationGraceTimer()
    startLocationGraceTimerIfNeeded()
    location.update()
  }

  internal func startLocationGraceTimerIfNeeded() {
    guard locationGraceTask == nil else { return }

    locationGraceTask = Task { @MainActor [weak self] in
      try? await Task.sleep(nanoseconds: Self.locationGraceTimeoutSeconds * 1_000_000_000)
      guard !Task.isCancelled, let self else { return }
      self.locationGraceTask = nil

      guard self.appModel.latestLocation == nil, !self.locationStatus.isDenied else { return }

      self.logger.info("GPS acquisition grace window elapsed without fix")
      self.locationStatus.isAcquiringLocation = false
      self.locationStatus.didTimeOutWaitingForLocation = true

      if self.appModel.appMode.needsLocation {
        self.updateWithAnimation(
          to: .errorGettingLocation(LocationStatusModel.friendlyLocationUnavailableMessage)
        )
      }
    }
  }

  internal func cancelLocationGraceTimer() {
    locationGraceTask?.cancel()
    locationGraceTask = nil
  }

  func invalidateTimer() {
    timer?.invalidate()
    timer = nil
  }

  func fireAndScheduleTimer() {
    logger.info(#function)

    invalidateTimer()
    appModel.allowStationTabviewUpdates = true

    timerDidFire()
    scheduleTimer()
  }

  internal func scheduleTimer() {
    logger.info("\(#function)")

    timer = Timer.scheduledTimer(
      timeInterval: Self.refreshInterval,
      target: self, selector: #selector(timerDidFire),
      userInfo: nil, repeats: true)
  }

  @objc func timerDidFire() {
    logger.info("\(#function)")

    if let station = appModel.appMode.specificStation {
      logger.debug("User selected station -> fetch due times directly")
      handle(station)
      Task { @MainActor in
        self.refreshLocationInBackgroundIfNeeded()
      }
    } else if isDeferringLocationPrompt {
      logger.debug("Skipping location update while pre-permission onboarding is shown")
    } else {
      if let latestLocation = appModel.latestLocation,
        latestLocation.isQuiteRecent()
      {
        logger.debug("Recent location available -> resolve closest station")
        didGetLocation(latestLocation)
      } else {
        logger.debug("Requesting fresh location update")
        Task { @MainActor in
          if !self.locationStatus.isDenied && !self.locationStatus.didTimeOutWaitingForLocation {
            self.locationStatus.isAcquiringLocation = true
            self.startLocationGraceTimerIfNeeded()
          }
        }
        location.update()
      }
    }
  }

  /// Quietly refreshes location when authorized and stale so walking distance,
  /// catchability hints, and Nearby Stops stay accurate even in specific-station mode.
  @MainActor
  private func refreshLocationInBackgroundIfNeeded() {
    guard !isDeferringLocationPrompt, locationStatus.isAuthorized else { return }
    let isFresh = appModel.latestLocation?.isQuiteRecent() ?? false
    if !isFresh {
      logger.debug("Refreshing stale location in background for specific station mode")
      location.update()
    }
  }

  /// Async pull-to-refresh entry point for SwiftUI `.refreshable`.
  @MainActor
  func refreshNow() async {
    feedStatus.isManuallyRefreshing = true
    defer { feedStatus.isManuallyRefreshing = false }

    if let station = appModel.appMode.specificStation ?? appModel.selectedStation {
      refreshLocationInBackgroundIfNeeded()
      await fetchDueTimes(for: station, requestID: appModel.invalidateForecast())
    } else if !isDeferringLocationPrompt {
      retryLocation()
    }
  }

  /// Fetches live times for a station preview (e.g., tapping a pin on the Map tab
  /// or highlighting the closest stop during onboarding) without mutating the Live tab station.
  func fetchPreviewDueTimes(for station: TrainStation) async throws -> TrainsByDirection {
    try await api.dueTimes(for: station)
  }
}
