# LuasWatch Documentation

**LuasWatch** (`ie.mapps.LuasWatch`) is an unofficial real-time Dublin Luas tram departure tracker for **iOS** and **watchOS** ([luaswatch.mapps.ie](https://luaswatch.mapps.ie)). It automatically finds your closest stop across all 67 Red and Green Line stations and shows live inbound and outbound tram times.

## Documentation Index

| Document | Contents |
| --- | --- |
| [App Architecture](architecture.md) | Package layers, Coordinator & state flow, SwiftData + CloudKit sync & deduplication, location handling, and onboarding |
| [Xcode Project, Targets & Schemes](xcode-and-schemes.md) | All targets, schemes, bundle IDs, entitlements, deployment targets, and Fastlane release lanes |
| [Testing & CI](testing-and-ci.md) | All 90 automated tests across packages, iOS, and watchOS, local commands, and GitHub Actions workflow |
| [Frameworks, API & Geodata](frameworks-and-data.md) | First-party Apple frameworks, Luas real-time XML API, bundled stop data, and TFI GTFS map track geometry |
| [Roadmap](roadmap.md) | Priorities, watchOS refresh, iOS refinements and release checks |
| [watchOS refresh](watchos-refresh.md) | Seven implementation steps and acceptance checks for the watch redesign |
| [Code audit](audit.md) | Findings, source evidence, regression scenarios and test results |
| [Release History](history.md) | App Store release timeline from v1.0 (2019) through v3.0 (2026) |

---

## App Features Summary

### iOS App (`LuasWatchiOS`)
- **Live Departures LED Board (`Live` tab)**:
  - Station-style dark LED dot-matrix departure board (`LEDDepartureBoardView`) with real-time clock, live status dot, inbound/outbound sections, and Luas service status ticker (`LEDTickerView`) that loops right to left when the message exceeds the available width.
  - Automatic 12-second background refresh plus pull-to-refresh (`.refreshable`).
  - Pinned navigation bar title (`"<Station> · Live"`) with a tappable switcher menu (`.toolbarTitleMenu`) plus a top quick-switch rail for Favourites and `Nearest` when favourites exist.
  - Compact station header with station title, line/mode badges, Favourite toggle, live walking distance & walk-time estimate (`~80 m/min`), `On Map` jump button, and Apple Maps walking directions (`Walk`).
  - **Walking catchability hints**: Automatically dims/highlights trams based on fresh walking time so commuters can tell at a glance which trams are catchable, tight, or already unreachable.
  - **Direction filter** (`Both` / `Inbound` / `Outbound`) persisted per station via SwiftData with smooth spring height animations (automatically defaults to `Both` for terminus and one-way stops).
  - **Leave Now reminders**: Tap any upcoming tram to schedule a local `UserNotifications` reminder based on walking time plus buffer (`DepartureReminderManager`), shown in an active countdown banner.
  - **Nearby Stops / Popular Dublin Stops**: Quick-switch card below the board (with an `Other Line` interchange shortcut) that smoothly scrolls back to the top when selecting a stop.
- **Interactive Network Map (`Map` tab)**:
  - Full Dublin Luas Red and Green Line overlay on Apple Maps (`StationMapScreen`) with `All` / `Green` / `Red` filters and a fit-network button.
  - Smooth curve-interpolated tracks with screen-space twin-rail styling on bidirectional track sections that cleanly split into single rails on the city-centre Green Line one-way loop (Marlborough/Trinity vs. Westmoreland/O'Connell Street).
  - Interactive pins for all 67 stops snapped dead-center onto the smoothed tracks, showing live floating departure preview cards (`MapStationPreviewCard`) without leaving the map.
- **Stations Directory (`Stations` tab)**:
  - Searchable directory of all 67 stops matching station name, short code, and diacritics (e.g., `Busaras` → `Busáras`).
  - Sections for Closest / Other Line auto-modes, Favourites (with swipe-to-delete), Recent Stops (`RecentStationsStore`), and Green/Red line listings.
- **First-Launch Onboarding & Out-of-Dublin Support**:
  - Pre-permission explanation screen (`LocationPermissionOnboardingView`) followed by the system CoreLocation prompt and an onboarding Stations view (`OnboardingStationsHeaderView`) that highlights the closest stop with a live departure preview.
  - Graceful fallback for users outside the 50 km Greater Dublin radius (e.g., travellers or App Store reviewers in the US), highlighting Popular Dublin Stops (`St. Stephen's Green`, `O'Connell - GPO`, `Heuston`, `Connolly`, `Abbey Street`) instead of blocking on distance errors.
  - Native Dark Mode launch skeleton (`LaunchScreen.storyboard`) mirroring the Live Departures layout.

### watchOS App (`LuasWatch Watch App`)
- Standalone Apple Watch app (`WKRunsIndependentlyOfCompanionApp = YES`) focused on glanceable departures from the closest stop.
- Sidebar navigation (`SidebarView`) for Closest stop, Other Line, Favourites, Nearby stops, and browsing all stations by Red/Green line.
- Direction filtering (`Both` / `Inbound` / `Outbound`) and favourite toggling synced with iOS.
- The [watch departure board](watchos-refresh.md) shows the next tram in each direction. Scroll with the Digital Crown for later departures or tap a warning beside the stop name for service details.

### watchOS Complications (`LuasWatchComplicationsExtension`)
- WidgetKit watch face launcher supporting `.accessoryCircular` and `.accessoryCorner` families for one-tap access to LuasWatch from the watch face.

### Cross-Device iCloud Sync
- Favourites (`FavouriteStation`) and per-station direction preferences (`StationDirection`) sync automatically across iPhone and Apple Watch via SwiftData + CloudKit private database (`iCloud.ie.mapps.LuasWatch`) with automatic multi-device duplicate cleanup.
