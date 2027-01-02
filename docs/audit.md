# LuasWatch code audit · 2 January 2027

Reviewed revision `eca0287`. Scope includes the shared forecast and location packages, iOS Live, Map, Stations, onboarding and reminders, watchOS navigation and timetables, SwiftData sync, the complication, and test coverage. See the [roadmap](roadmap.md) for proposed work.

These are source findings unless marked as screenshot evidence or risks. The checks below describe how to reproduce or guard against each problem. Passing the existing suites does not exercise every case.

## High priority

| ID | Evidence and impact | Fix and regression check |
| --- | --- | --- |
| A1 | [APIParser.swift](../LuasAPI/Sources/LuasAPI/APIParser.swift#L60) compares the parser object's description with “No trams forecast” and force-unwraps the destination. A tram with minutes but no destination crashes either app. The final result is also force-unwrapped. | Validate the root and attributes, check the actual destination and throw a typed error for unusable data. Test missing destinations, placeholders with minutes, and unexpected roots. Preserve valid siblings. |
| A2 | [Watch fetch](../LuasWatch%20Watch%20App/Coordinator+LocationDelegate.swift#L125) accepts late successes and failures. [iOS fetch](../LuasWatchiOS/Coordinator+LocationDelegate.swift#L150) guards only a different explicit stop. An earlier request can overwrite a newer forecast, clear its cache or replace Nearest after a mode change. | Give each board request a generation and invalidate it on selection changes. Guard all state, cache and timestamp writes on the main actor. Finish A after B with success and failure, including two requests for the same stop. |
| A3 | [Reminder drafts](../LuasWatchiOS/Views/LiveBoard/LeaveNowReminderSheet.swift#L9) freeze minutes. [Scheduling](../LuasWatchiOS/Services/DepartureReminderManager.swift#L96) starts the full interval after authorization. Open a five-minute departure, wait two minutes, then select a three-minute warning. It fires about one minute before departure. Permission delay adds more drift. | Capture the departure estimate from the forecast timestamp. Recalculate remaining time after authorization and reject expired options. Test both delays with a controlled clock. |
| A4 | [Reminder replacement](../LuasWatchiOS/Services/DepartureReminderManager.swift#L104) cancels first, generates a fresh ID and tracks it only in memory. Relaunching loses the cancel control while the system request can survive. Failed replacement loses the previous alert. The sheet treats every failure as permission denial. | Use one stable request ID, reconcile pending requests on launch, disable repeated taps during submission and distinguish authorization from scheduling errors. Test schedule → relaunch → replace → cancel and a failed replacement. |

## Other defects

| ID | Evidence and impact | Fix and regression check |
| --- | --- | --- |
| A5 | [Board](../LuasWatchiOS/Views/LiveBoard/LEDDepartureBoardView.swift#L289) and [sheet](../LuasWatchiOS/Services/DepartureReminderManager.swift#L151) compare stop, destination and direction only. Two Broombridge trams at 3 and 17 minutes both match one reminder. | Share one matcher using estimated departure time. Mark only a unique nearest match within a tolerance. Keep the banner alone when ambiguous. Test countdown changes and ties. |
| A6 | [Watch location](../LuasWatch%20Watch%20App/Coordinator+LocationDelegate.swift#L67) expects nil when too far away. [Station lookup](../LuasAPI/Sources/LuasAPI/Models/TrainStations.swift#L125) returns the nearest stop at any distance for a nonempty directory. | Share the iOS 50 km rule for both automatic modes. Test inside and outside the boundary and retain manual selection abroad. |
| A7 | [42 mm screenshot](../screenshots/watch-series-12-42mm/01_watch_live_green.png) shows the menu covering the start of St. Stephen’s Green. [StationTimesView](../LuasWatch%20Watch%20App/Views/DetailView/StationTimesView.swift#L26) gives the title just 10 points of height. | Reserve space below the toolbar and let the title size naturally. Test both directions, long names and large type on the smallest supported screen. |
| A8 | [Train.id](../LuasAPI/Sources/LuasAPI/Models/Train.swift#L16) generates a UUID on every read. Both watch timetables use it for row identity. Even an unchanged row gets a different ID during redraw. | Give rendered rows stable keys within a forecast, distinguishing duplicates. Test repeated reads and two identical rows. Avoid using changing minute values alone as identity. |
| A9 | [Board status](../LuasWatchiOS/Views/LiveBoard/LEDDepartureBoardView.swift#L102) says OFFLINE for no service, GPS failure and outside Dublin. [Transport](../LuasAPI/Sources/LuasAPI/LuasAPI.swift) discards HTTP status, so server errors can appear as empty forecasts. | Preserve distinct service, transport, permission and location states. Test a valid empty forecast, HTTP 503, disabled GPS, distant location and disconnected network separately. |
| A10 | [Parser stack](../LuasAPI/Sources/LuasAPI/Parser.swift#L24) owns its delegates and each delegate strongly owns the stack. A parse failure before the closing tags can leave the cycle intact. | Make back references weak or clear the stack on every exit. Check deallocation after repeated truncated responses. |

## Risks requiring targeted tests

- **Location quality.** [Location.swift](../LuasApp/Sources/LuasApp/Location.swift) forwards recent fixes even with poor horizontal accuracy. Its stop condition accepts negative accuracy and depends on altitude accuracy. Simulate invalid and approximate fixes. Suppress precise walking hints when uncertainty exceeds the distance and bound GPS acquisition.
- **Sync conflicts.** Both copies of [ModelContext extensions](../LuasWatchiOS/Models/ModelContext+Extensions.swift) keep the first unsorted direction and suppress save errors. Test two offline devices choosing different directions and reconnecting in reverse order. Define a deterministic winner, surface failed saves and share the implementation.
- **Preview freshness.** [Map](../LuasWatchiOS/Views/Map/MapStationPreviewCard.swift#L169) and [onboarding](../LuasWatchiOS/Views/Stations/OnboardingStationsHeaderView.swift#L533) load once per stop and publish after awaiting without checking cancellation. Hold a preview for three minutes, then switch pins rapidly with delayed responses. Show age, refresh while visible and discard cancelled results.
- **Watch lifecycle.** [Coordinator](../LuasWatch%20Watch%20App/Coordinator.swift#L93) registers a strongly capturing observer without retaining the removal token. Mirror iOS teardown. Recreate the coordinator and verify one fetch per mode change. Add explicit SwiftData imports in StationToolbar, StationView and FavouritesHeaderView to resolve build warnings.
- **Coverage.** [Core navigation](../LuasWatchiOSUITests/LuasWatchiOSUITests.swift) can pass by switching tabs when On Map is absent. Use a fixed forecast and location, require the preview for that scenario, and test fallback navigation separately. Add a watch UI journey covering station changes, filtering and favourites.

## Verification

All 80 tests in the documented CI set passed locally on 2 January 2027.

| Suite | Passed | Environment |
| --- | ---: | --- |
| LuasAPI | 37 | Swift Package Manager |
| LuasApp | 18 | Swift Package Manager, serial |
| iOS unit | 14 | iPhone 18 Pro Max simulator |
| iOS core navigation | 1 | Same simulator, including the On Map path |
| watchOS unit | 10 | Series 12, 42 mm simulator |

The watch simulator reported no iCloud account. Paired-device sync, physical notification delivery, battery use, assistive technology and watch UI interactions remain unverified. Watch visual findings use the repository screenshots. This review did not change application behaviour.
