# Release History

LuasWatch began in **2019** as a focused, glanceable Apple Watch companion for Dublin Luas commuters and evolved over seven years into a unified **iOS + watchOS** app.

---

## App Store & Major Milestones

| Version | Date | Highlights |
| --- | --- | --- |
| **v1.0** | Nov 2019 | Initial App Store release for Apple Watch (`v1.0`). GPS closest-stop detection, bundled 67-stop directory (`luasStops.json`), Fastlane TestFlight pipeline, and `LuasKit` framework. |
| **v1.1** | Jul 2020 | Layout polish (`GeometryReader` spacing refinements) and departure animations (`release/1.1`, build ~44). |
| **v1.2** | Sep 2020 | Added **Switch Line** (`feature/switch_lines`) so commuters near both lines can jump to the closest stop on the other Luas line (`release/1.2`, build ~58). |
| **v1.3** | Oct 2020 | Migrated to the official **XML real-time forecast API** at `luasforecasts.rpa.ie/xml/get.ashx` (`feature/new_api`, PR #9, `release/1.3`). |
| **v1.4** | Nov 2020 | Station modal typography improvements and timer pausing while the station picker modal is open (`release/1.4`, build ~69). |
| **v1.7** | Apr 2022 | Updated deployment targets to watchOS 8 / iOS 15, adopted modern SwiftUI `dismiss` environment action, and cleaned up Xcode schemes (`release/1.7`, build ~84). |
| **v1.8** | Oct 2022 | Surfaced real-time operator status messages returned by the Luas API, added Xcode test plan, and updated for latest Xcode (`release/1.8`, build ~92). |
| **v1.9** | Nov 2022 | watchOS layout tweaks and stability workaround for latest watchOS release (`release/1.9`, build ~95). |
| **v1.10** | Apr 2023 | Fixed XML `MessageParser` handling of special characters/apostrophes and fixed outdated distance bug (#16) (`release/1.10`, build ~102). |
| **v1.11** | May 2023 | Animation polish and internal refactoring (`release/1.11`, build ~104). |
| **v1.12** | Oct 2023 | Early groundwork for the iOS target, consolidated unit test targets, and location update fixes (`release/1.12`, build 120). |
| **v2.0** | Mar 2024 | Major **SwiftUI + SwiftData + WidgetKit** rewrite (`v2.0` / `release/2.0`, build 122): standalone watchOS app, iCloud-synced Favourites & per-station Direction preferences (`iCloud.ie.mapps.LuasWatch`), sidebar navigation, and circular/corner watch face complications. |
| **v2.1** | Nov 2024 | Added full station list tab for the current route (#24), sidebar previews, and codebase cleanup (`release/2.1`, build ~125). |
| **v2.2** | Apr 2025 | Major internal modularization extracting **`LuasAPI`** and **`LuasApp`** into Swift Packages (#30) and fixed jumping bottom toolbar height when departure counts change (#32) (`release/2.2`). |
| **v3.0** *(TestFlight)* | Dec 2026 | **Unified iOS + watchOS release** (`feature/luaswatch_ios`, TestFlight builds `131`–`137`): full native iOS app with dark LED departure board, Leave Now notifications, interactive TFI GTFS Network Map with smoothed twin-rail/one-way curves and snapped pins, above-the-fold Favourites rail, App Store–compliant onboarding & out-of-Dublin experience, Launch Screen skeleton, refreshed LED tram app icons across iOS/watchOS/Complications, background location freshness in specific-station mode, and 3-layer CloudKit deduplication across iOS and watchOS. |

---

## Versioning Notes
- Historical App Store releases are tagged as `v1.0`, `release/1.1` through `release/2.2`, and `v2.0`.
- TestFlight uploads are tagged automatically by Fastlane (`testflight-<n>` for watchOS builds and `testflight-ios-<n>` for unified iOS + watchOS 3.0 builds).
- The `v3.0` work lives on branch `feature/luaswatch_ios` (`MARKETING_VERSION = 3.0`, currently build `137`).
