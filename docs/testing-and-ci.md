# Testing & CI

LuasWatch maintains **90 active automated tests** across two Swift Packages, the iOS app, and the watchOS app, all executed automatically on GitHub Actions.

---

## Test Suites Overview

| Suite | Framework | Count | Location | Coverage |
| --- | --- | --- | --- | --- |
| `LuasAPITests` | Swift Testing (`Testing`) | 40 | `LuasAPI/Tests/LuasAPITests/` | Service area boundaries, malformed tram attributes, XML forecast parsing (Ranelagh, no-trains, apostrophe/message handling), `LuasAPI` request builder & mock `URLSessionLoading`, `TrainStations` bundled JSON loading (67 stops) & distance ranking, `Route`, `Direction`, `Train`, `TrainsByDirection` overflow logic, `Logging` |
| `LuasAppTests` | Swift Testing (`Testing`) | 19 | `LuasApp/Tests/LuasAppTests/` | `AppMode` Codable round-trips (all 6 modes + missing-station fallbacks), `needsLocation` / `specificStation`, `AppModel` forecast identity, initialization & state updates, `CustomStringConvertible` formatting |
| `LuasWatchiOSTests` | `XCTest` | 17 | `LuasWatchiOSTests/LuasWatchiOSTests.swift` | Bundled Dublin track polylines (bounds, 2 two-way + 2 one-way Green segments, all 67 stops within 25 m, all 67 snapped pins within 0.5 m), distance formatting, walk time & catchability, location freshness (20 s / 120 s), late forecast responses, reminder lead options, scheduling delays, restoration and replacement, station search & diacritics, recents capping/deduplication, onboarding state (fresh vs upgrader), `LocationStatusModel` phases, transient `CLError.locationUnknown`, Dublin 50 km radius & Popular Stops, SwiftData CloudKit deduplication & delete-all toggle |
| `LuasWatchiOSUITests` | `XCUITest` | 1 core E2E test | `LuasWatchiOSUITests/LuasWatchiOSUITests.swift` | `testCoreNavigationAndScreens`: first-launch onboarding & location prompt → Live Departures → On Map preview & Dublin fit → Stations directory → search `"Heuston"` → `"Heuston · Live"` board (captures 6 screenshots as test attachments) |
| `LuasWatch Watch AppTests` | `XCTest` | 13 | `LuasWatch Watch AppTests/LuasWatch_Watch_AppTests.swift` | Departure grouping, one-way and terminal direction selection, distant automatic stop rejection, in-memory SwiftData `ModelContext` tests for `FavouriteStation` existence, `StationDirection` CRUD & final-stop handling (`TAL` → `.both`), and `deduplicateFavourites()` / delete-all toggle |

*(Boilerplate Xcode template files `LuasWatchiOSUITestsLaunchTests.swift` and `LuasWatch Watch AppUITests/` are intentionally excluded from CI.)*

---

## Running Tests Locally

### Swift Packages (fastest — runs natively on macOS)
```sh
swift test --package-path LuasAPI
swift test --package-path LuasApp --no-parallel
```
> **Why `--no-parallel` for `LuasApp`?** `AppModelTests` reads and writes `UserDefaults.standard` across test cases; running sequentially avoids parallel `UserDefaults` race conditions.

### iOS Unit & Core UI Tests
```sh
# Unit tests only
xcodebuild test \
  -project LuasWatch.xcodeproj \
  -scheme LuasWatchiOS \
  -destination 'platform=iOS Simulator,name=iPhone 17' \
  -parallel-testing-enabled NO \
  -only-testing:LuasWatchiOSTests

# Core E2E UI test (with simulator GPS set to Dublin)
xcrun simctl location booted set 53.3391,-6.2611
xcodebuild test \
  -project LuasWatch.xcodeproj \
  -scheme LuasWatchiOS \
  -destination 'platform=iOS Simulator,name=iPhone 17' \
  -parallel-testing-enabled NO \
  -only-testing:LuasWatchiOSUITests/LuasWatchiOSUITests/testCoreNavigationAndScreens
```

### watchOS Unit Tests
```sh
xcodebuild test \
  -project LuasWatch.xcodeproj \
  -scheme "LuasWatch Watch App" \
  -destination 'platform=watchOS Simulator,name=Apple Watch Series 10 (46mm)' \
  -parallel-testing-enabled NO \
  -only-testing:"LuasWatch Watch AppTests"
```

---

## GitHub Actions CI (`.github/workflows/ios.yml`)

- **Triggers**: `push` and `pull_request` on `develop`, plus manual `workflow_dispatch`.
- **Runner**: `macos-15` (Apple Silicon).
- **Steps**:
  1. **Select latest installed Xcode**: Reads `CFBundleShortVersionString` from `/Applications/Xcode*.app/Contents/Info.plist` and switches with `xcode-select` (ensuring Xcode 26.x+ with Swift 6 and iOS 18.6+ SDK support without external Swift toolchains).
  2. **Test `LuasAPI`**: `swift test --package-path LuasAPI`.
  3. **Test `LuasApp`**: `swift test --package-path LuasApp --no-parallel`.
  4. **Test `LuasWatchiOS`**: Dynamically selects the newest available iPhone Simulator UDID via `xcrun simctl list devices available -j`, boots it, sets GPS to St. Stephen's Green (`53.3391,-6.2611`), and runs both `LuasWatchiOSTests` and `LuasWatchiOSUITests/LuasWatchiOSUITests/testCoreNavigationAndScreens`.
  5. **Test `LuasWatch Watch App`**: Dynamically selects the newest available Apple Watch Simulator UDID and runs `LuasWatch Watch AppTests`.
