//
//  Created by Roland Gropmair on 21/10/2023.
//  Copyright © 2023 mApps.ie. All rights reserved.
//

import CoreLocation
import LuasAPI
import LuasApp
import SwiftData
import XCTest

@testable import LuasWatch_Watch_App

final class LuasWatch_Watch_AppTests: XCTestCase {

  private var container: ModelContainer!
  var context: ModelContext!

  override func setUpWithError() throws {
    let schema = Schema([FavouriteStation.self, StationDirection.self])
    let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true, cloudKitDatabase: .none)
    container = try ModelContainer(for: schema, configurations: [config])
    context = ModelContext(container)
  }

  override func tearDownWithError() throws {
    context = nil
    container = nil
  }

  @MainActor
  func testAutomaticModesRejectDistantLocations() throws {
    let model = AppModel(.idle)
    let coordinator = Coordinator(appModel: model, location: Location())
    let defaults = UserDefaults.standard
    let previous = defaults.object(forKey: "AppMode")
    defer { defaults.set(previous, forKey: "AppMode") }
    for mode in [AppMode.closest, .closestOtherLine] {
      model.appMode = mode
      model.selectedStation = TrainStations().station(shortCode: "HEU")
      coordinator.didGetLocation(CLLocation(latitude: 40.71, longitude: -74.01))
      XCTAssertNil(model.selectedStation)
      guard case .errorGettingStationTooFarAway = model.appState else {
        return XCTFail("Expected the outside Dublin state")
      }
    }
  }

  func testFavouriteStationDoesNotExist() throws {
    XCTAssertFalse(context.doesFavouriteStationExist(shortCode: "HAR"))
  }

  func testFavouriteStationDoesExist() throws {
    let station = FavouriteStation(shortCode: "HAR")
    context.insert(station)
    XCTAssertTrue(context.doesFavouriteStationExist(shortCode: "HAR"))
  }

  func testDirection_StationNotStored_returns0() throws {
    XCTAssertEqual((try context.direction(for: "HAR")).count, 0)
  }

  func testDirection_StationStored_returnsCorrectValue() throws {
    let station = StationDirection(shortCode: "RAN", direction: .inbound)
    context.insert(station)
    XCTAssertEqual(try context.direction(for: "RAN").first?.direction, .inbound)
  }

  func testDirectionConsideringStationType_StationInvalid_returnsBoth() throws {
    XCTAssertEqual(context.directionConsideringStationType(for: "XYZ"), .both)
  }

  func testDirectionConsideringStationType_StationStoredButFinalStop_returnsBoth() throws {
    let station = StationDirection(shortCode: "TAL", direction: .inbound)
    context.insert(station)
    XCTAssertEqual(context.directionConsideringStationType(for: "TAL"), .both)
  }

  func testDirectionConsideringStationType_StationStored_returnsCorrectValue() throws {
    let station = StationDirection(shortCode: "RAN", direction: .inbound)
    context.insert(station)
    XCTAssertEqual(context.directionConsideringStationType(for: "RAN"), .inbound)
  }

  func testStoreDirection_createsNewRecordIfNotExist() throws {
    XCTAssertEqual(try context.direction(for: "RAN").count, 0)
    context.createOrUpdate(shortCode: "RAN", to: .inbound)

    XCTAssertEqual(try context.direction(for: "RAN").count, 1)
    let station = try context.direction(for: "RAN").first!
    XCTAssertEqual(station.direction, .inbound)
  }

  func testStoreDirection_updatesRecordIfExist() throws {
    context.createOrUpdate(shortCode: "RAN", to: .inbound)

    context.createOrUpdate(shortCode: "RAN", to: .outbound)

    XCTAssertEqual(try context.direction(for: "RAN").count, 1)
    let station = try context.direction(for: "RAN").first!
    XCTAssertEqual(station.direction, .outbound)
  }

  func testDeduplicateFavouritesKeepsEarliestAndToggleRemovesAll() throws {
    let earliest = FavouriteStation(shortCode: "CAB")
    earliest.dateAdded = Date(timeIntervalSince1970: 1_000)
    let dup1 = FavouriteStation(shortCode: "CAB")
    dup1.dateAdded = Date(timeIntervalSince1970: 2_000)
    let dup2 = FavouriteStation(shortCode: "CAB")
    dup2.dateAdded = Date(timeIntervalSince1970: 3_000)

    context.insert(earliest)
    context.insert(dup1)
    context.insert(dup2)
    try context.save()

    XCTAssertEqual(context.deduplicateFavourites(), 2)
    XCTAssertEqual(context.favouriteStations(shortCode: "CAB").count, 1)
    XCTAssertEqual(context.favouriteStation(shortCode: "CAB")?.dateAdded, Date(timeIntervalSince1970: 1_000))

    context.insert(FavouriteStation(shortCode: "CAB"))
    try context.save()
    context.toggleFavouriteStation(shortCode: "CAB")
    XCTAssertFalse(context.doesFavouriteStationExist(shortCode: "CAB"))
  }
}

extension LuasWatch_Watch_AppTests {
  func testBoardKeepsEveryDepartureAndEmptyDirection() throws {
    let station = try XCTUnwrap(TrainStations().station(shortCode: "STS"))
    let trains = (1...9).map { Train(destination: "Broombridge", direction: "Inbound", dueTime: String($0)) }
    let board = TrainsByDirection(station: station, inbound: trains, outbound: [])
    let groups = DepartureGroup.groups(for: board, selection: .both)
    XCTAssertEqual(groups.map(\.direction), [.inbound, .outbound])
    XCTAssertEqual(groups.first?.trains, trains)
    XCTAssertEqual(groups.last?.trains, [])
    XCTAssertEqual(DepartureGroup.groups(for: board, selection: .outbound).map(\.direction), [.outbound])
  }

  func testBoardUsesAvailableDirectionAtSingleDirectionStops() throws {
    for code in ["TAL", "MAR"] {
      let station = try XCTUnwrap(TrainStations().station(shortCode: code))
      let tram = Train(destination: "City", direction: "Outbound", dueTime: "Due")
      let board = TrainsByDirection(station: station, inbound: [], outbound: [tram])
      let groups = DepartureGroup.groups(for: board, selection: .inbound)
      XCTAssertEqual(groups.map(\.direction), [.outbound])
      XCTAssertEqual(groups.first?.trains, [tram])
    }
  }
}
