# watchOS refresh plan

A rider raising their wrist should see the stop, direction and next tram without scrolling. Keep the amber departures on black and the existing favourites and direction preferences. Work through the steps in order, with one reviewable change per step.

## First board comparison

These simulator captures use identical sample forecasts at default text size. Open a size to compare the original board with the refresh.

| Watch | Before | Refresh |
| --- | --- | --- |
| 40 mm | [Original](watchos/before-40.png) | [Updated](watchos/board-40.png) |
| 42 mm | [Original](watchos/before-42.png) | [Updated](watchos/board-42.png) |
| 46 mm | [Original](watchos/before-46.png) | [Updated](watchos/board-46.png) |
| 49 mm | [Original](watchos/before-49.png) | [Updated](watchos/board-49.png) |

To reproduce, launch a Debug watch build with `-watchBoard green`. Other samples are `longName`, `terminus`, `oneWay`, `emptyDirection`, `alert` and `offline`. Remove the argument to resume live updates. Use a fresh simulator for the default direction and favourite state.

## 1. Capture the baseline

- [x] Build repeatable previews with fixed forecasts for St. Stephen’s Green, Leopardstown Valley, a terminus and a one-way stop. Include duplicate destinations, Due, empty directions, disruption and offline states.
- [ ] Complete the full set of scenes at 40, 42, 46 and 49 mm. Use the existing [42 mm board](../screenshots/watch-series-12-42mm/01_watch_live_green.png) and [filtered board](../screenshots/watch-series-12-42mm/02_watch_direction_filtered.png) as references.

**Done when** every layout can be reviewed without waiting for GPS or live data.

## 2. Fix the title and first glance

- [x] In `StationTimesView`, remove the fixed 10-point title height. Keep the menu and clock clear, wrap long names, and move line colour into a small labelled accent.
- [x] In `DueView`, use right-aligned monospaced minutes, a visible unit and a stronger weight for the next departure. Keep Due readable without relying on colour.
- [x] In `DoubleTimetableView`, label the two directions. Show one row per direction before allocating space to later trams. Use a single group at a terminus.

**Done when** both next departures fit at default type on the smallest watch with a typical station name. Long names and large type can scroll without hiding content behind controls.

## 3. Make reading and switching predictable

- [x] Replace the arrow cycle in `StationToolbar` with a selection sheet showing the selected direction. Preserve the SwiftData setting per stop. Hide the filter when only one direction applies.
- [x] In `LuasMainScreen`, give the Crown one job on the board, scrolling through later departures. Replace the vertical station page with line browsing in the existing picker. Remove overflow dots once all rows are reachable.
- [x] Use direction and row position within each group to distinguish repeated destinations across unchanged refreshes.
- [ ] Verify scroll position and VoiceOver focus during live refreshes.

**Done when** a rider can reach the last departure and return to the first without switching stops. A refresh during scrolling must preserve the current direction.

## 4. Simplify the stop picker

- [ ] Put Nearest and saved stops first in `SidebarView`, followed by Other Line and the Red and Green directories. Mark the current selection and keep the heart action on the board.
- [ ] Show Choose Stop when outside Dublin or when location is denied. Keep favourites and line browsing available in both cases.

**Done when** switching to a favourite takes two taps from the board and a manually selected stop survives relaunch abroad.

## 5. Show freshness and service changes

- [ ] Keep the last successful board visible during a refresh. Track its timestamp per stop. After two missed refresh intervals, replace live countdowns with a stale label, last update time and Retry.
- [x] Show a disruption button when the feed contains both times and an alert. Open the full message in a scrollable view.
- [ ] Verify a confirmed suspension replaces cached departures.
- [ ] Test wake from background, airplane mode, recovery, rapid stop changes and a late failure after a newer success.

**Done when** each screen distinguishes a current forecast, a stale forecast, a service message and a connection failure.

## 6. Verify accessibility and complications

- [ ] Combine each row into one VoiceOver announcement such as “Inbound, Broombridge, 3 minutes”. Label the filter, heart state and stop picker. Check large type, grayscale, increased contrast and Reduce Motion.
- [ ] Keep the circular and corner launchers. Use one static timeline entry for the unchanged artwork and verify both launch paths.

**Done when** VoiceOver users can select, filter and favourite a stop without losing focus, and both complications open the board.

## 7. Release checks

- [ ] Add a watch UI test for stop selection → filter → favourite → relaunch. Run the [test suites](testing-and-ci.md) and repeat the step 1 screenshot matrix.
- [ ] On a paired watch and phone, change preferences offline and reconnect in both orders. Check standalone launch with the phone unavailable. Compare refresh frequency and energy use with the baseline.
- [ ] Review the before-and-after screenshots and test on a small physical watch before TestFlight. Record any remaining issues in the [roadmap](roadmap.md).
