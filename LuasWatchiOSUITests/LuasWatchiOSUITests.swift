//
//  LuasWatchiOSUITests.swift
//  LuasWatchiOSUITests
//

import XCTest

final class LuasWatchiOSUITests: XCTestCase {

  override func setUpWithError() throws {
    continueAfterFailure = false
  }

  @MainActor
  func testCoreNavigationAndScreens() throws {
    let app = XCUIApplication()
    app.launch()

    // 1. Live Tab should load
    XCTAssertTrue(app.navigationBars["Live Departures"].waitForExistence(timeout: 8))

    // Tap "Nearest" if shown so we view St. Stephen's Green (two-way stop)
    let nearestButton = app.buttons["Nearest"]
    if nearestButton.waitForExistence(timeout: 3) {
      nearestButton.tap()
      sleep(3)
    }

    attachScreenshot(name: "01_Live_Board", app: app)

    // 2. Tap "On Map" from Live Board -> jumps to Map tab focused on active stop with floating LED preview card
    let onMapButton = app.buttons["On Map"]
    if onMapButton.waitForExistence(timeout: 5) {
      onMapButton.tap()
      sleep(3)
      XCTAssertTrue(app.navigationBars["Network Map"].waitForExistence(timeout: 5))
      attachScreenshot(name: "02_Map_With_Preview", app: app)

      // Dismiss preview to inspect full Dublin network map
      let dismissButton = app.buttons.matching(identifier: "xmark").firstMatch
      if dismissButton.exists {
        dismissButton.tap()
        sleep(1)
      }
      // Fit Dublin network
      let fitButton = app.buttons["Fit Dublin Luas network"]
      if fitButton.waitForExistence(timeout: 3) {
        fitButton.tap()
        sleep(2)
      }
      attachScreenshot(name: "03_Map_Dublin_Network", app: app)
    } else {
      app.tabBars.buttons["Map"].tap()
      sleep(3)
      attachScreenshot(name: "03_Map_Dublin_Network", app: app)
    }

    // 3. Switch to Stations tab & test directory + search
    app.tabBars.buttons["Stations"].tap()
    XCTAssertTrue(app.navigationBars["Stations"].waitForExistence(timeout: 5))
    sleep(1)
    attachScreenshot(name: "04_Stations_Directory", app: app)

    // Search for "Heuston" (Red Line) and select it
    let searchField = app.searchFields.firstMatch
    if searchField.waitForExistence(timeout: 3) {
      searchField.tap()
      searchField.typeText("Heuston")
      sleep(1)
      let heustonButton = app.buttons.matching(NSPredicate(format: "label CONTAINS 'Heuston'")).firstMatch
      if heustonButton.waitForExistence(timeout: 3) {
        heustonButton.tap()
        sleep(3)
        XCTAssertTrue(app.navigationBars["Live Departures"].waitForExistence(timeout: 5))
        attachScreenshot(name: "05_Live_Red_Line_Heuston", app: app)
      }
    }
  }

  private func attachScreenshot(name: String, app: XCUIApplication) {
    let attachment = XCTAttachment(screenshot: app.screenshot())
    attachment.name = name
    attachment.lifetime = .keepAlways
    add(attachment)
  }
}
