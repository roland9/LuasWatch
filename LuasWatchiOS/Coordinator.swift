//
//  Coordinator.swift
//  LuasWatchiOS
//

import Combine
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
  internal let api = LuasAPI(session: URLSession.shared)
  let feedStatus: LiveFeedStatus

  private var timer: Timer?
  private static let refreshInterval = 12.0
  private var cancellable: AnyCancellable?
  private var retriggerObserver: NSObjectProtocol?

  internal var previouslyLoadedTrains: (for: TrainStation, trains: TrainsByDirection)?

  let logger = Logger(subsystem: "LuasWatchiOS", category: "Coordinator")

  init(
    appModel: AppModel,
    location: Location,
    feedStatus: LiveFeedStatus
  ) {
    self.appModel = appModel
    self.location = location
    self.feedStatus = feedStatus
    super.init()

    self.cancellable = appModel.$appState
      .sink { newAppState in
        if case .gettingLocation = newAppState {
          location.promptLocationAuth()
        }
      }
  }

  deinit {
    cancellable?.cancel()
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

    retriggerObserver = NotificationCenter.default.addObserver(
      forName: Notification.Name("LuasWatch.RetriggerTimer"),
      object: nil, queue: .main
    ) { [weak self] _ in
      self?.fireAndScheduleTimer()
    }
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
    } else {
      if let latestLocation = appModel.latestLocation,
        latestLocation.isQuiteRecent()
      {
        logger.debug("Recent location available -> resolve closest station")
        didGetLocation(latestLocation)
      } else {
        logger.debug("Requesting fresh location update")
        location.update()
      }
    }
  }

  /// Async pull-to-refresh entry point for SwiftUI `.refreshable`.
  @MainActor
  func refreshNow() async {
    feedStatus.isManuallyRefreshing = true
    defer { feedStatus.isManuallyRefreshing = false }

    if let station = appModel.appMode.specificStation ?? appModel.selectedStation {
      await fetchDueTimes(for: station)
    } else {
      location.update()
    }
  }

  /// Fetches live times for a station preview (e.g., tapping a pin on the Map tab)
  /// without mutating the currently displayed Live tab station.
  func fetchPreviewDueTimes(for station: TrainStation) async throws -> TrainsByDirection {
    try await api.dueTimes(for: station)
  }
}
