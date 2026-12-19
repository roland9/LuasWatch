# App Architecture

LuasWatch is structured around two local Swift Packages (`LuasAPI` and `LuasApp`) shared by the iOS app, watchOS app, and watchOS complication extension.

```mermaid
flowchart TD
    subgraph Packages["Shared Local Swift Packages"]
        API["LuasAPI\n(Models, XML Parser, URLSession Client, luasStops.json)"]
        APP["LuasApp\n(AppModel, AppMode, AppState, Location Manager)"]
        APP --> API
    end

    subgraph Targets["App Targets (LuasWatch.xcodeproj)"]
        IOS["LuasWatchiOS\n(iOS 18.6+, SwiftUI + MapKit + SwiftData)"]
        WATCH["LuasWatch Watch App\n(watchOS 11.5+, SwiftUI + SwiftData)"]
        COMP["LuasWatchComplicationsExtension\n(WidgetKit)"]
    end

    subgraph Services["External & Apple Services"]
        RPA["luasforecasts.rpa.ie\n(Real-Time XML API)"]
        CK["CloudKit Private DB\n(iCloud.ie.mapps.LuasWatch)"]
        CL["CoreLocation\n(GPS)"]
        UN["UserNotifications\n(Leave Now Alerts)"]
    end

    IOS --> APP
    IOS --> API
    WATCH --> APP
    WATCH --> API
    IOS --> CK
    WATCH --> CK
    IOS --> UN
    API --> RPA
    APP --> CL
    WATCH -.embeds.-> COMP
    IOS -.embeds.-> WATCH
```

---

## Module Breakdown

### 1. `LuasAPI` (`LuasAPI/`)
Pure data & networking package with no UI dependencies:
- **Models**: `TrainStation`, `TrainStations` (loads all 67 stops from bundled `luasStops.json` and ranks stops by distance), `Train`, `TrainsByDirection`, `Route` (`.red` / `.green`), and `Direction` (`.inbound` / `.outbound` / `.both`, conforming to `AppEnum` via `AppIntents`).
- **Networking**: `LuasAPI` builds HTTPS requests to `luasforecasts.rpa.ie/xml/get.ashx` through an injectable `URLSessionLoading` protocol for deterministic offline unit testing.
- **XML Parsing**: `APIParser` and `Parser` parse the Luas XML forecast payload into `TrainsByDirection` and surface `APIError` cases (`.noTrains`, `.noTrainsButMessageFromAPI`, `.invalidXML`).

### 2. `LuasApp` (`LuasApp/`)
Shared state & CoreLocation orchestration package:
- **`AppModel`**: `ObservableObject` holding `@Published` state (`appState`, `appMode`, `selectedStation`, `latestLocation`, `locationDenied`). Persists `AppMode` in `UserDefaults.standard` via `AppMode+Codable`.
- **`AppMode`**: Represents how the active station is chosen — `.closest`, `.closestOtherLine`, `.favourite(TrainStation)`, `.nearby(TrainStation)`, `.recents(TrainStation)`, or `.specific(TrainStation)`. Exposes `needsLocation` and `specificStation`.
- **`AppState`**: State machine for the active departure board (`.idle`, `.gettingLocation`, `.loadingDueTimes(station, cachedTrains:)`, `.foundDueTimes(trains)`, `.errorGettingLocation`, `.errorGettingStationTooFarAway`, `.errorGettingDueTimes`).
- **`Location`**: Wraps `CLLocationManager` (`kCLLocationAccuracyHundredMeters`) behind `LocationDelegate`. Once a recent (`< 15 s`), accurate (`< 100 m`) fix arrives, it stops continuous updates to save battery and restarts on demand via `update()`.

### 3. `LuasWatchiOS` (`LuasWatchiOS/`)
Unified iOS app entry point (`LuasWatchiOSApp`) and 3-tab UI (`LuasMainScreen`):
- **`Coordinator`**: Drives the 12-second refresh timer (`fireAndScheduleTimer`), responds to `LocationDelegate` callbacks, manages an 8-second grace window for transient `CLError.locationUnknown` (error 0) GPS warmup failures, fetches due times from `LuasAPI`, and exposes `refreshNow()` and `fetchPreviewDueTimes(for:)` for map/onboarding previews.
- **Observable UI Models**:
  - `LiveFeedStatus` (`@Observable`): Tracks `lastUpdated` and `isManuallyRefreshing`.
  - `LocationStatusModel` (`@Observable`): Computes `OnboardingLocationPhase` (`.awaitingPermission`, `.locating`, `.foundInDublin`, `.outsideDublin`, `.denied`, `.timedOut`) and distinguishes transient `CLError.locationUnknown` errors.
  - `OnboardingState` (`@Observable`): Persists first-launch onboarding completion while auto-skipping onboarding for legacy upgraders who already had an `AppMode` stored prior to init.
  - `RecentStationsStore` (`@Observable`): Deduplicated, capped recent station history persisted in `UserDefaults`.
- **Services**:
  - `StationDistanceHelper`: Distance formatting (`At stop`, `240 m`, `1.5 km`), walking time estimation (`~80 m/min`), tram catchability classification (`.unlikely`, `.tight`, `.comfortable`, `.unknown`), Greater Dublin 50 km geofence check (`isWithinDublinArea`), Popular Dublin Stops list, and Apple Maps walking directions handoff.
  - `DepartureReminderManager`: Schedules, tracks, prunes, and cancels local `UNUserNotificationCenter` "Leave Now" reminders with lead-time options derived from walking time + 2 min buffer.
- **Views**:
  - `LiveBoard/`: `LiveBoardScreen`, `LEDDepartureBoardView`, `LeaveNowReminderSheet`
  - `Map/`: `StationMapScreen`, `MapStationPreviewCard`, `LuasRouteGeometry`
  - `Stations/`: `StationsDirectoryScreen`, `OnboardingStationsHeaderView`
  - `Onboarding/`: `LocationPermissionOnboardingView`
  - `DesignSystem/`: `LEDTheme`, `LEDTickerView`

### 4. `LuasWatch Watch App` (`LuasWatch Watch App/`)
Independent watchOS app (`LuasWatch_Watch_App`) sharing `LuasAPI` and `LuasApp`:
- Uses its own watchOS-tuned `Coordinator` (12-second refresh loop and `LocationDelegate`) driving `LuasMainScreen` (`NavigationSplitView` / sidebar + detail timetable views).
- Dedicated watchOS views in `Views/Sidebar/` and `Views/DetailView/` (`StationView`, `DoubleTimetableView`, `SimpleTimetableView`, `StationToolbar`, etc.).

---

## Location Freshness & Specific-Station Updates (iOS)

Because `Location.swift` stops GPS updates after receiving an accurate fix, `LuasWatchiOS/Coordinator.swift` runs `refreshLocationInBackgroundIfNeeded()` on both the 12-second timer and pull-to-refresh even when a specific/favourite station is selected (provided location access is authorized and `latestLocation` is older than 20 seconds).

In addition, `CLLocation.isFreshForWalkingHints()` enforces a **120-second freshness window** on `LiveBoardScreen` (`freshDublinLocation`). When returning to the app after moving, stale cached coordinates are never used to grey out catchable trams while GPS re-locks.

---

## SwiftData + CloudKit Sync & Deduplication

Both `LuasWatchiOS` (`CloudKitModelContainer.swift`) and `LuasWatch Watch App` (`LuasWatchApp.swift`) initialize a SwiftData `ModelContainer` with:
- Schema: `FavouriteStation(shortCode, dateAdded)` and `StationDirection(shortCode, direction)`
- CloudKit database: `.private("iCloud.ie.mapps.LuasWatch")` (falling back to `.none` local storage if iCloud is unavailable)
- Silent push updates enabled via `UIBackgroundModes: [remote-notification]`

Because **CloudKit disallows `@Attribute(.unique)`**, adding the same favourite on two devices before sync converges can create multiple `FavouriteStation` records with the same `shortCode`. Both iOS and watchOS implement 3-layer deduplication:
1. **Store deduplication** (`ModelContext+Extensions.swift`): `deduplicateFavourites()` keeps the earliest `dateAdded` record per `shortCode` (so all devices converge deterministically on the same canonical entry) and deletes extras, syncing deletions back to iCloud. `deduplicateDirections()` does the same for `StationDirection`.
2. **Automatic triggers**: `deduplicateSyncedRecords()` runs whenever either app enters `.active` scene phase and whenever Core Data posts `.NSPersistentStoreRemoteChange` after a CloudKit import.
3. **Delete-all & UI guard**: `toggleFavouriteStation(shortCode:)` and swipe-to-delete (`deleteAllFavouriteStations(shortCode:)`) remove all matching rows for a stop, and the iOS/watchOS favourite lists deduplicate by `shortCode` in the view layer as an immediate safeguard.
