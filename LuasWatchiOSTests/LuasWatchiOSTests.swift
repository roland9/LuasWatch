//
//  LuasWatchiOSTests.swift
//  LuasWatchiOSTests
//

import CoreLocation
import LuasAPI
import LuasApp
import UserNotifications
import SwiftData
import XCTest

@testable import LuasWatchiOS

final class LuasWatchiOSTests: XCTestCase {

  // MARK: - LuasRouteGeometry Tests

  func testBundledTrackShapesLoadAccurateDublinPolylines() {
    let segments = LuasRouteGeometry.loadSegments(bundle: Bundle(for: Coordinator.self))
    let redSegments = segments.filter { $0.route == .red }
    let greenSegments = segments.filter { $0.route == .green }

    XCTAssertFalse(redSegments.isEmpty, "Expected Red Line track segments")
    XCTAssertFalse(greenSegments.isEmpty, "Expected Green Line track segments")
    XCTAssertEqual(greenSegments.filter { $0.isOneWay }.count, 2, "Expected 2 Green Line one-way loop segments")
    XCTAssertEqual(greenSegments.filter { !$0.isOneWay }.count, 2, "Expected 2 Green Line two-way segments")
    XCTAssertTrue(redSegments.allSatisfy { !$0.isOneWay }, "All Red Line segments are two-way")

    // Verify all coordinates fall within Greater Dublin bounding box
    for segment in segments {
      XCTAssertGreaterThanOrEqual(segment.coordinates.count, 2)
      for coord in segment.coordinates {
        XCTAssertTrue((53.20...53.40).contains(coord.latitude), "Latitude out of Dublin bounds: \(coord.latitude)")
        XCTAssertTrue((-6.50 ... -6.10).contains(coord.longitude), "Longitude out of Dublin bounds: \(coord.longitude)")
      }
    }

    // Verify every single one of the 67 stations lies within 25m of a track segment
    let allStations = TrainStations().allStations
    XCTAssertEqual(allStations.count, 67)
    for station in allStations {
      let matchingSegments = segments.filter { $0.route == station.route }
      var minDist = Double.greatestFiniteMagnitude
      for seg in matchingSegments {
        for i in 0 ..< (seg.coordinates.count - 1) {
          let d = perpendicularDistanceMeters(
            point: station.location.coordinate,
            segmentStart: seg.coordinates[i],
            segmentEnd: seg.coordinates[i + 1]
          )
          if d < minDist { minDist = d }
        }
      }
      XCTAssertLessThan(minDist, 25, "Station \(station.name) should lie within 25m of its route polyline (dist=\(minDist)m)")
    }

    // Verify snapped map pin coordinates sit dead-center (< 0.5m) on the smoothed route track
    let snapped = LuasRouteGeometry.snappedStationCoordinates(for: allStations, segments: segments)
    XCTAssertEqual(snapped.count, 67)
    for station in allStations {
      let pinCoord = try! XCTUnwrap(snapped[station.shortCode])
      let matchingSegments = segments.filter { $0.route == station.route }
      var minDist = Double.greatestFiniteMagnitude
      for seg in matchingSegments {
        for i in 0 ..< (seg.coordinates.count - 1) {
          let d = perpendicularDistanceMeters(
            point: pinCoord,
            segmentStart: seg.coordinates[i],
            segmentEnd: seg.coordinates[i + 1]
          )
          if d < minDist { minDist = d }
        }
      }
      XCTAssertLessThan(minDist, 0.5, "Snapped pin for \(station.name) should sit directly on its track (dist=\(minDist)m)")
    }
  }

  private func perpendicularDistanceMeters(
    point p: CLLocationCoordinate2D,
    segmentStart a: CLLocationCoordinate2D,
    segmentEnd b: CLLocationCoordinate2D
  ) -> Double {
    let lat0 = (a.latitude + b.latitude) / 2.0
    let cosLat = cos(lat0 * .pi / 180.0)
    let ax = a.longitude * 111_320.0 * cosLat
    let ay = a.latitude * 111_320.0
    let bx = b.longitude * 111_320.0 * cosLat
    let by = b.latitude * 111_320.0
    let px = p.longitude * 111_320.0 * cosLat
    let py = p.latitude * 111_320.0
    let dx = bx - ax
    let dy = by - ay
    if dx == 0 && dy == 0 {
      return hypot(px - ax, py - ay)
    }
    let t = max(0.0, min(1.0, ((px - ax) * dx + (py - ay) * dy) / (dx * dx + dy * dy)))
    return hypot(px - (ax + t * dx), py - (ay + t * dy))
  }

  // MARK: - StationDistanceHelper Tests

  func testDistanceFormatting() {
    XCTAssertEqual(StationDistanceHelper.formattedDistance(meters: 20), "At stop")
    XCTAssertEqual(StationDistanceHelper.formattedDistance(meters: 243), "240 m")
    XCTAssertEqual(StationDistanceHelper.formattedDistance(meters: 1460), "1.5 km")
    XCTAssertEqual(StationDistanceHelper.formattedDistance(meters: 14_200), "14 km")
  }

  func testWalkingMinutesAndCatchability() {
    XCTAssertNil(StationDistanceHelper.estimatedWalkMinutes(meters: 30))
    XCTAssertEqual(StationDistanceHelper.estimatedWalkMinutes(meters: 320), 4)
    XCTAssertNil(StationDistanceHelper.estimatedWalkMinutes(meters: 5_000))

    XCTAssertEqual(StationDistanceHelper.parsedDueMinutes(from: "DUE"), 0)
    XCTAssertEqual(StationDistanceHelper.parsedDueMinutes(from: "12"), 12)
    XCTAssertNil(StationDistanceHelper.parsedDueMinutes(from: ""))

    XCTAssertEqual(StationDistanceHelper.catchability(dueTime: "2", walkMinutes: 4), .unlikely)
    XCTAssertEqual(StationDistanceHelper.catchability(dueTime: "5", walkMinutes: 4), .tight)
    XCTAssertEqual(StationDistanceHelper.catchability(dueTime: "10", walkMinutes: 4), .comfortable)
    XCTAssertEqual(StationDistanceHelper.catchability(dueTime: "10", walkMinutes: nil), .unknown)
  }

  // MARK: - DepartureReminderManager Lead Options Tests

  @MainActor
  func testReminderLeadOptionsWithWalkTime() {
    let options = DepartureReminderManager.leadOptions(dueMinutes: 12, walkMinutes: 4)
    XCTAssertFalse(options.isEmpty)
    // First option should be walk + 2 min buffer = 6 min lead -> fire in 6 min
    XCTAssertEqual(options.first?.leadMinutes, 6)
    XCTAssertEqual(options.first?.fireInMinutes, 6)
  }

  @MainActor
  func testReminderLeadOptionsTooSoonReturnsEmpty() {
    XCTAssertTrue(DepartureReminderManager.leadOptions(dueMinutes: 1, walkMinutes: nil).isEmpty)
    XCTAssertTrue(DepartureReminderManager.leadOptions(dueMinutes: 0, walkMinutes: 3).isEmpty)
  }

  // MARK: - Station Search & Recents Tests

  @MainActor
  func testStationSearchMatchesNameCodeAndDiacritics() {
    let all = TrainStations().allStations

    let busaras = StationsDirectoryScreen.filterStations(all, query: "Busaras")
    XCTAssertTrue(busaras.contains(where: { $0.shortCode == "BUS" }))

    let byCode = StationsDirectoryScreen.filterStations(all, query: "ran")
    XCTAssertTrue(byCode.contains(where: { $0.shortCode == "RAN" }))
  }

  @MainActor
  func testRecentStationsStoreCapsAndDeduplicates() {
    let suiteName = "test.recents.\(UUID().uuidString)"
    let defaults = UserDefaults(suiteName: suiteName)!
    defer { defaults.removePersistentDomain(forName: suiteName) }

    let store = RecentStationsStore(defaults: defaults, storageKey: "recents", maxCount: 3)
    store.record(shortCode: "RAN")
    store.record(shortCode: "STS")
    store.record(shortCode: "HEU")
    store.record(shortCode: "RAN") // moves to front without duplicating
    XCTAssertEqual(store.recentShortCodes, ["RAN", "HEU", "STS"])

    store.record(shortCode: "ABB") // drops oldest ("STS")
    XCTAssertEqual(store.recentShortCodes, ["ABB", "RAN", "HEU"])
  }

  // MARK: - Onboarding & Location Status Tests

  @MainActor
  func testLocationStatusPhasesCoverAllStates() {
    let directory = TrainStations()
    let dublinLocation = CLLocation(latitude: 53.3391, longitude: -6.2611) // St. Stephen's Green
    let cupertinoLocation = CLLocation(latitude: 37.3346, longitude: -122.0090)

    let model = LocationStatusModel(initialStatus: .notDetermined)
    XCTAssertEqual(model.phase(latestLocation: nil, directory: directory), .awaitingPermission)

    model.authorizationStatus = .authorizedWhenInUse
    model.isAcquiringLocation = true
    XCTAssertEqual(model.phase(latestLocation: nil, directory: directory), .locating)

    if case .foundInDublin(let station, let dist) = model.phase(latestLocation: dublinLocation, directory: directory) {
      XCTAssertEqual(station.shortCode, "STS")
      XCTAssertLessThan(dist, 50)
    } else {
      XCTFail("Expected .foundInDublin for St. Stephen's Green coordinates")
    }

    XCTAssertEqual(model.phase(latestLocation: cupertinoLocation, directory: directory), .outsideDublin)

    model.didTimeOutWaitingForLocation = true
    model.isAcquiringLocation = false
    XCTAssertEqual(model.phase(latestLocation: nil, directory: directory), .timedOut)

    model.authorizationStatus = .denied
    XCTAssertEqual(model.phase(latestLocation: nil, directory: directory), .denied)
  }

  func testTransientCLErrorLocationUnknownDetection() {
    let transient = NSError(domain: kCLErrorDomain, code: CLError.Code.locationUnknown.rawValue)
    let network = NSError(domain: kCLErrorDomain, code: CLError.Code.network.rawValue)
    let denied = NSError(domain: kCLErrorDomain, code: CLError.Code.denied.rawValue)

    XCTAssertTrue(LocationStatusModel.isTransientLocationUnknown(transient))
    XCTAssertFalse(LocationStatusModel.isTransientLocationUnknown(network))
    XCTAssertFalse(LocationStatusModel.isTransientLocationUnknown(denied))
    XCTAssertFalse(LocationStatusModel.friendlyLocationUnavailableMessage.contains("kCLErrorDomain"))
  }

  func testOnboardingStateFreshInstallVsUpgrader() {
    let suiteName = "test.onboarding.\(UUID().uuidString)"
    let defaults = UserDefaults(suiteName: suiteName)!
    defer { defaults.removePersistentDomain(forName: suiteName) }

    // Fresh install -> should show pre-permission screen when auth is notDetermined
    let fresh = OnboardingState(defaults: defaults)
    XCTAssertFalse(fresh.hasCompletedOnboarding)
    XCTAssertTrue(fresh.shouldShowLocationPrePrompt(authorizationStatus: .notDetermined))
    XCTAssertFalse(fresh.shouldShowLocationPrePrompt(authorizationStatus: .authorizedWhenInUse))

    // AppModel writing default AppMode *after* OnboardingState init must NOT skip onboarding
    defaults.set(Data([0x01]), forKey: OnboardingState.legacyAppModeKey)
    XCTAssertFalse(fresh.hasCompletedOnboarding)

    // Marking completed persists
    fresh.markCompleted()
    XCTAssertTrue(fresh.hasCompletedOnboarding)
    XCTAssertFalse(fresh.shouldShowLocationPrePrompt(authorizationStatus: .notDetermined))

    // Existing upgrader with legacy AppMode already present *before* init skips onboarding
    defaults.removeObject(forKey: OnboardingState.completedKey)
    let upgrader = OnboardingState(defaults: defaults)
    XCTAssertTrue(upgrader.hasCompletedOnboarding)
  }

  func testDublinAreaProximityAndPopularStations() {
    let directory = TrainStations()
    let dublin = CLLocation(latitude: 53.3467, longitude: -6.2918) // Heuston
    let cupertino = CLLocation(latitude: 37.3346, longitude: -122.0090)

    XCTAssertTrue(StationDistanceHelper.isWithinDublinArea(dublin, directory: directory))
    XCTAssertFalse(StationDistanceHelper.isWithinDublinArea(cupertino, directory: directory))
    XCTAssertFalse(StationDistanceHelper.isWithinDublinArea(nil, directory: directory))

    let popular = StationDistanceHelper.popularStations(from: directory)
    XCTAssertEqual(popular.map(\.shortCode), ["STS", "OGP", "HEU", "CON", "ABB"])
  }

  func testLocationFreshnessForWalkingHints() {
    let now = Date()
    let recent = CLLocation(
      coordinate: CLLocationCoordinate2D(latitude: 53.3391, longitude: -6.2611),
      altitude: 0,
      horizontalAccuracy: 10,
      verticalAccuracy: 10,
      timestamp: now.addingTimeInterval(-10)
    )
    let oneMinuteOld = CLLocation(
      coordinate: CLLocationCoordinate2D(latitude: 53.3391, longitude: -6.2611),
      altitude: 0,
      horizontalAccuracy: 10,
      verticalAccuracy: 10,
      timestamp: now.addingTimeInterval(-60)
    )
    let stale = CLLocation(
      coordinate: CLLocationCoordinate2D(latitude: 53.3391, longitude: -6.2611),
      altitude: 0,
      horizontalAccuracy: 10,
      verticalAccuracy: 10,
      timestamp: now.addingTimeInterval(-180)
    )

    XCTAssertTrue(recent.isQuiteRecent())
    XCTAssertTrue(recent.isFreshForWalkingHints(now: now))

    XCTAssertFalse(oneMinuteOld.isQuiteRecent())
    XCTAssertTrue(oneMinuteOld.isFreshForWalkingHints(now: now))

    XCTAssertFalse(stale.isQuiteRecent())
    XCTAssertFalse(stale.isFreshForWalkingHints(now: now))
  }

  // MARK: - SwiftData CloudKit Deduplication Tests

  @MainActor
  func testDeduplicateFavouritesAndToggleDeletesAllDuplicates() throws {
    let schema = Schema([FavouriteStation.self, StationDirection.self])
    let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
    let container = try ModelContainer(for: schema, configurations: [config])
    let context = ModelContext(container)

    let earliest = FavouriteStation(shortCode: "CAB")
    earliest.dateAdded = Date(timeIntervalSince1970: 1_000)
    let dup1 = FavouriteStation(shortCode: "CAB")
    dup1.dateAdded = Date(timeIntervalSince1970: 2_000)
    let dup2 = FavouriteStation(shortCode: "CAB")
    dup2.dateAdded = Date(timeIntervalSince1970: 3_000)
    let other = FavouriteStation(shortCode: "STS")
    other.dateAdded = Date(timeIntervalSince1970: 1_500)

    context.insert(earliest)
    context.insert(dup1)
    context.insert(dup2)
    context.insert(other)
    try context.save()

    let removed = context.deduplicateFavourites()
    XCTAssertEqual(removed, 2)

    let cabRecords = context.favouriteStations(shortCode: "CAB")
    XCTAssertEqual(cabRecords.count, 1)
    XCTAssertEqual(cabRecords.first?.dateAdded, Date(timeIntervalSince1970: 1_000))
    XCTAssertTrue(context.doesFavouriteStationExist(shortCode: "STS"))

    // Insert another duplicate and verify toggle deletes ALL matching rows at once
    context.insert(FavouriteStation(shortCode: "CAB"))
    try context.save()
    XCTAssertEqual(context.favouriteStations(shortCode: "CAB").count, 2)

    context.toggleFavouriteStation(shortCode: "CAB")
    XCTAssertEqual(context.favouriteStations(shortCode: "CAB").count, 0)
    XCTAssertFalse(context.doesFavouriteStationExist(shortCode: "CAB"))
  }

  @MainActor
  func testDeduplicateDirectionsRemovesExtras() throws {
    let schema = Schema([FavouriteStation.self, StationDirection.self])
    let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
    let container = try ModelContainer(for: schema, configurations: [config])
    let context = ModelContext(container)

    context.insert(StationDirection(shortCode: "CAB", direction: .inbound))
    context.insert(StationDirection(shortCode: "CAB", direction: .outbound))
    try context.save()

    let removed = context.deduplicateDirections()
    XCTAssertEqual(removed, 1)
    XCTAssertEqual(try context.direction(for: "CAB").count, 1)
  }
}


@MainActor
private final class FakeNotifications: ReminderNotifications {
  var requests: [String: UNNotificationRequest] = [:]
  var time = Date(timeIntervalSince1970: 1_800_000_000)
  var authorizationDelay: TimeInterval = 0
  var failSubmission = false

  func authorize() async throws -> Bool {
    time.addTimeInterval(authorizationDelay)
    return true
  }

  func pending() async -> [UNNotificationRequest] { Array(requests.values) }

  func submit(_ request: UNNotificationRequest) async throws {
    if failSubmission { throw ReminderFailure.scheduling }
    requests[request.identifier] = request
  }

  func remove(_ ids: [String]) {
    for id in ids { requests[id] = nil }
  }
}

extension LuasWatchiOSTests {
  @MainActor
  func testReminderUsesForecastTimeThroughPermissionDelay() async throws {
    let center = FakeNotifications()
    let manager = DepartureReminderManager(center: center, now: { center.time })
    let draft = ReminderDraft(
      station: try XCTUnwrap(TrainStations().station(shortCode: "HEU")),
      train: Train(destination: "Tallaght", direction: "Outbound", dueTime: "5"),
      departureDate: center.time.addingTimeInterval(300), walkMinutes: nil)
    let option = try XCTUnwrap(DepartureReminderManager.leadOptions(dueMinutes: 5, walkMinutes: nil).first)
    center.time.addTimeInterval(60)
    center.authorizationDelay = 30
    try await manager.scheduleReminder(draft: draft, option: option)
    let trigger = try XCTUnwrap(center.requests.values.first?.trigger as? UNTimeIntervalNotificationTrigger)
    XCTAssertEqual(trigger.timeInterval, 30)
    do {
      try await manager.scheduleReminder(draft: draft, option: option)
      XCTFail("Expired alert was accepted")
    } catch ReminderFailure.expired {}
    XCTAssertEqual(center.requests.count, 1)
  }

  @MainActor
  func testReminderRestoresReplacesAndCancels() async throws {
    let center = FakeNotifications()
    let manager = DepartureReminderManager(center: center, now: { center.time })
    let draft = ReminderDraft(
      station: try XCTUnwrap(TrainStations().station(shortCode: "HEU")),
      train: Train(destination: "Tallaght", direction: "Outbound", dueTime: "8"),
      departureDate: center.time.addingTimeInterval(480), walkMinutes: nil)
    let options = DepartureReminderManager.leadOptions(dueMinutes: 8, walkMinutes: nil)
    try await manager.scheduleReminder(draft: draft, option: options[0])
    let restored = DepartureReminderManager(center: center, now: { center.time })
    await restored.restorePendingReminder()
    XCTAssertEqual(restored.activeReminder, manager.activeReminder)
    center.failSubmission = true
    do {
      try await restored.scheduleReminder(draft: draft, option: options[1])
      XCTFail("Expected failure")
    } catch ReminderFailure.scheduling {}
    XCTAssertEqual(center.requests.count, 1)
    XCTAssertEqual(restored.activeReminder, manager.activeReminder)
    center.failSubmission = false
    try await restored.scheduleReminder(draft: draft, option: options[1])
    XCTAssertEqual(center.requests.count, 1)
    XCTAssertEqual(restored.activeReminder?.leadMinutes, options[1].leadMinutes)
    restored.cancelActiveReminder()
    XCTAssertTrue(center.requests.isEmpty)
    XCTAssertNil(restored.activeReminder)
  }
}

private actor DelayedForecastSession: URLSessionLoading {
  private var first: CheckedContinuation<Data, Error>?
  let started = XCTestExpectation(description: "First request suspended")

  func data(for request: URLRequest) async throws -> (Data, URLResponse) {
    if first == nil {
      let data: Data = try await withCheckedThrowingContinuation { continuation in
        first = continuation
        started.fulfill()
      }
      return (data, URLResponse())
    }
    return (forecast(minutes: 4), URLResponse())
  }

  private func forecast(minutes: Int) -> Data {
    Data("<stopInfo><direction name='Inbound'><tram destination='Connolly' dueMins='\(minutes)'/></direction></stopInfo>".utf8)
  }

  func finishFirst(failing: Bool) {
    if failing {
      first?.resume(throwing: URLError(.timedOut))
    } else {
      first?.resume(returning: forecast(minutes: 9))
    }
    first = nil
  }
}

extension LuasWatchiOSTests {
  @MainActor
  func testLateForecastCannotOverwriteNewerResultOrClearCache() async throws {
    let station = try XCTUnwrap(TrainStations().station(shortCode: "HEU"))
    for failing in [false, true] {
      let session = DelayedForecastSession()
      let model = AppModel(.idle)
      let status = LiveFeedStatus()
      let coordinator = Coordinator(
        appModel: model, location: Location(), feedStatus: status,
        locationStatus: LocationStatusModel(), api: LuasAPI(session: session))
      let firstID = model.invalidateForecast()
      let first = Task { await coordinator.fetchDueTimes(for: station, requestID: firstID) }
      await fulfillment(of: [session.started], timeout: 3)
      await coordinator.fetchDueTimes(for: station, requestID: model.invalidateForecast())
      let updated = status.lastUpdated
      await session.finishFirst(failing: failing)
      await first.value
      guard case .foundDueTimes(let forecast) = model.appState else {
        return XCTFail("The newer board was lost")
      }
      XCTAssertEqual(forecast.inbound.first?.dueTime, "4")
      XCTAssertEqual(coordinator.previouslyLoadedTrains?.trains, forecast)
      XCTAssertEqual(status.lastUpdated, updated)
    }
  }
}
