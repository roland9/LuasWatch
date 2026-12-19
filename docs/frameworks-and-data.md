# Frameworks, External API & Geodata

## Frameworks & Dependencies

LuasWatch has **zero third-party Swift runtime dependencies** — both `LuasAPI` and `LuasApp` rely solely on Apple first-party SDKs and local Swift Packages.

### Apple Frameworks Used
| Framework | Used In | Purpose |
| --- | --- | --- |
| `SwiftUI` | iOS, watchOS, Complications | Declarative UI across all screens, LED board, onboarding, and watch face widgets |
| `SwiftData` | iOS, watchOS | Local persistence & CloudKit mirroring for `FavouriteStation` and `StationDirection` |
| `CoreData` | iOS, watchOS | Observing `.NSPersistentStoreRemoteChange` notifications to deduplicate CloudKit imports |
| `MapKit` | iOS | Interactive Dublin Luas Network Map (`Map`, `MapPolyline`, `Annotation`, `MKMapItem` walking directions) |
| `CoreLocation` | `LuasAPI`, `LuasApp`, iOS, watchOS | GPS acquisition, authorization state, and station distance calculations |
| `UserNotifications` | iOS | Local "Leave Now" departure reminders (`DepartureReminderManager`) |
| `WidgetKit` | Complications | watchOS circular and corner watch face complications |
| `Observation` | iOS | `@Observable` models (`LiveFeedStatus`, `LocationStatusModel`, `OnboardingState`, `RecentStationsStore`) |
| `Combine` | `LuasApp`, iOS, watchOS | `@Published` state observation on `AppModel` and reactive coordinator hooks |
| `OSLog` | All targets | Structured subsystem logging (`LuasAPI`, `LuasApp`, `LuasWatchiOS`, `LuasWatch`) |
| `AppIntents` | `LuasAPI` | `Direction` conforms to `AppEnum` for Siri / App Shortcuts readiness |
| `UIKit` / `AppKit` | iOS / `LuasApp` | Launch screen storyboard, color extensions (`UIColor` / `NSColor` cross-platform bridge) |
| `Foundation` | All targets | `URLSession`, `XMLParser`, `Codable`, `UserDefaults`, `Timer` |

### Developer Tooling Dependencies (Non-Runtime)
- **Ruby `3.4.4`** (`.ruby-version`) + **Bundler** (`Gemfile` / `Gemfile.lock`): `fastlane` (`2.243.0`) and `xcode-install` for automated TestFlight builds and releases.

---

## Real-Time Departure API

LuasWatch fetches live tram forecasts directly from the **Luas / Transport Infrastructure Ireland (RPA) XML Forecast API** via [`LuasAPI/Sources/LuasAPI/LuasAPI.swift`](../LuasAPI/Sources/LuasAPI/LuasAPI.swift):

```text
GET https://luasforecasts.rpa.ie/xml/get.ashx?action=forecast&stop=<SHORT_CODE>&encrypt=false
```

- **Parameters**:
  - `action=forecast`
  - `stop=<SHORT_CODE>` — 3-letter Luas stop code (e.g. `STS` for St. Stephen's Green, `HEU` for Heuston, `CAB` for Cabra)
  - `encrypt=false`
- **Caching & Timeout**: `cachePolicy = .reloadIgnoringLocalCacheData`, `timeoutInterval = 5` seconds.
- **Polling Cadence**: Both iOS and watchOS coordinators refresh every **12 seconds** while the app is active and invalidate the timer on background/inactive transitions.
- **Response Parsing** (`APIParser.swift` / `Parser.swift`):
  - Parses XML `<stopInfo>` payload containing `<message>` (service status ticker text) and `<direction name="Inbound|Outbound">` blocks with `<tram dueMins="..." destination="..."/>` elements.
  - Handles edge cases such as `"DUE"`, empty directions with an operator status message (`APIError.noTrainsButMessageFromAPI`), no service (`APIError.noTrains`), and malformed XML (`APIError.invalidXML`).
- **Authentication**: Public unauthenticated endpoint (no API key required).

---

## Bundled Station & Map Geodata

### 1. Station Directory (`LuasAPI/Sources/LuasAPI/Resources/luasStops.json`)
- Contains all **67 Dublin Luas stops**:
  - **35 Green Line** stations (Broombridge ↔ Brides Glen, including the Cross City city-centre loop)
  - **32 Red Line** stations (Tallaght / Saggart ↔ Connolly / The Point)
- Each stop stores `shortCode`, `name`, `route`, `lat`, `long`, `stationId`, `stationIdShort`, and metadata used to identify terminus stops (`isFinalStop`) and one-way stops (`stationType == .oneway`).

### 2. Map Track Geometry (`LuasWatchiOS/Resources/luasTrackShapes.json`)
- **Provenance**: Derived from **Transport for Ireland `GTFS_LUAS` (`shapes.txt`)**, licensed under **CC BY 4.0**.
- **Structure**:
  - `red`: 3 two-way segments (main Tallaght–The Point line, Belgard–Saggart branch snapped cleanly at Belgard, and Busáras–Connolly spur).
  - `green`: 2 two-way segments (Broombridge → O'Connell/Parnell north Y-junction, and College Green south Y-junction → Brides Glen).
  - `greenOneWay`: 2 single-direction city-centre loop branches sharing exact tangent-aligned Y-junction vertices at O'Connell/Parnell (`[53.35241, -6.261829]`) and College Green (`[53.344904, -6.259096]`):
    - Southbound branch: Parnell → Marlborough → Trinity → College Green
    - Northbound branch: College Green → Westmoreland → O'Connell GPO → O'Connell Upper → Parnell St left turn

### 3. Runtime Track Smoothing & Pin Snapping (`LuasRouteGeometry.swift`)
At runtime, `LuasRouteGeometry` transforms the bundled vertices for street-zoom rendering:
- **Distance-clamped quadratic Bézier corner fillets** (`smoothedCoordinates`): Rounds interior bends using real Luas tram turning radii (~16 m at 90° street corners, ~26 m on medium bends, up to ~42 m on sweeping curves like Grangegorman) while keeping straight streets laser-straight and pinning junction endpoints.
- **Screen-space twin-rail styling** (`StationMapScreen.swift`): Draws all segments in 3 depth-ordered layers (dark outer casing → colored line fill → crisp `1.35 pt` dark center groove on two-way segments only). Two-way tracks read as twin parallel rails with a constant visual gap at every zoom level and seamlessly split into single rails on the Green Line one-way loop.
- **Station pin snapping** (`snappedStationCoordinates`): Projects each stop's platform coordinate (`luasStops.json`) perpendicularly onto the closest point of its smoothed route polyline (`< 0.5 m` verified by unit tests) so map pins sit dead-center on the rails without kinking straight tracks, while leaving `station.location` untouched for walking-distance calculations.
