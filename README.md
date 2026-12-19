![Build and Test](https://github.com/roland9/LuasWatch/actions/workflows/ios.yml/badge.svg)

# LuasWatch

Fast and simple real-time Dublin **Luas** tram departures for **iPhone** and **Apple Watch** — automatically finds your closest stop across all 67 Red and Green Line stations and shows live inbound & outbound due times.

Website: [luaswatch.mapps.ie](https://luaswatch.mapps.ie)

---

## Highlights

- **Live Departures (iOS)**: Station-style dark LED departure board with 12-second live updates, scrolling service status ticker, walking distance & tram catchability hints, direction filter (`Both` / `Inbound` / `Outbound`), and local **Leave Now** reminders.
- **Interactive Network Map (iOS)**: Full Dublin Luas Red and Green Line map built from Transport for Ireland GTFS track geometry, with smooth rail curves, twin-rail / one-way loop styling, and live stop previews.
- **Stations Directory & Favourites (iOS)**: Search all 67 stops by name, short code, or diacritics, with quick-switch Favourites and Recent Stops.
- **Standalone Apple Watch App & Complications (watchOS)**: Independent watchOS app (`WKRunsIndependentlyOfCompanionApp`) with circular and corner WidgetKit watch face complications.
- **iCloud Sync**: Favourites and per-station direction preferences sync automatically across iPhone and Apple Watch via SwiftData + CloudKit (`iCloud.ie.mapps.LuasWatch`).
- **Zero Third-Party Runtime Dependencies**: Built entirely on Apple first-party frameworks (`SwiftUI`, `SwiftData`, `MapKit`, `CoreLocation`, `WidgetKit`, `UserNotifications`) and two local Swift Packages (`LuasAPI` and `LuasApp`).

---

## Documentation

Full project documentation lives in [`docs/`](docs/README.md):

| Guide | Topics |
| --- | --- |
| [Features & Overview](docs/README.md) | Complete iOS, watchOS, complication, and onboarding feature summary |
| [App Architecture](docs/architecture.md) | Package layers, Coordinator & state flow, location freshness, and CloudKit sync & deduplication |
| [Xcode Project & Schemes](docs/xcode-and-schemes.md) | All 8 targets, 6 schemes, bundle IDs, entitlements, and Fastlane TestFlight lanes |
| [Testing & CI](docs/testing-and-ci.md) | All 80 automated tests across packages, iOS, and watchOS, plus GitHub Actions setup |
| [Frameworks, API & Geodata](docs/frameworks-and-data.md) | Apple frameworks, `luasforecasts.rpa.ie` XML API, `luasStops.json`, and TFI GTFS track smoothing |
| [Release History](docs/history.md) | App Store timeline from v1.0 (2019) through v3.0 (2026) |

---

## Quick Start

1. Open `LuasWatch.xcodeproj` in Xcode (iOS 18.6+ / watchOS 11.5+ SDK, Swift 6).
2. Select the **`LuasWatchiOS`** scheme to run the unified iOS + watchOS app, or **`LuasWatch Watch App`** for watchOS only.
3. Run the fast Swift Package unit tests from the terminal:
   ```sh
   swift test --package-path LuasAPI
   swift test --package-path LuasApp --no-parallel
   ```

See [Testing & CI](docs/testing-and-ci.md) for full iOS/watchOS simulator test commands and [Xcode Project & Schemes](docs/xcode-and-schemes.md) for Fastlane TestFlight releases.
