# watchOS refresh plan

A rider raising their wrist should see the stop, direction and next tram without scrolling. Keep the amber departures on black and the existing favourites and direction preferences. Work through the steps in order, with one reviewable change per step.

## 1. Capture the baseline

- [ ] Build repeatable previews with fixed forecasts for St. Stephen’s Green, Leopardstown Valley, a terminus and a one-way stop. Include duplicate destinations, Due, empty directions, disruption and offline states.
- [ ] Capture the same scenes at 40, 42, 46 and 49 mm. Use the existing [42 mm board](../screenshots/watch-series-12-42mm/01_watch_live_green.png) and [filtered board](../screenshots/watch-series-12-42mm/02_watch_direction_filtered.png) as references.

**Done when** every layout can be reviewed without waiting for GPS or live data.

## 2. Fix the title and first glance

- [ ] In `StationTimesView`, remove the fixed 10-point title height. Keep the menu and clock clear, wrap long names, and move line colour into a small labelled accent.
- [ ] In `DueView`, use right-aligned monospaced minutes, a visible unit and a stronger weight for the next departure. Keep Due readable without relying on colour.
- [ ] In `DoubleTimetableView`, label the two directions. Show one row per direction before allocating space to later trams. Use a single group at a terminus.

**Done when** both next departures fit at default type on the smallest watch with a typical station name. Long names and large type can scroll without hiding content behind controls.

## 3. Make reading and switching predictable

- [ ] Replace the arrow cycle in `StationToolbar` with a menu showing the selected direction. Preserve the SwiftData setting per stop. Hide the filter when only one direction applies.
- [ ] In `LuasMainScreen`, give the Crown one job on the board, scrolling through later departures. Replace the vertical station page with line browsing in the existing picker. Remove overflow dots once all rows are reachable.
- [ ] Replace random row IDs with stable presentation keys that distinguish repeated destinations. Preserve scroll position and VoiceOver focus on unchanged refreshes.

**Done when** a rider can reach the last departure and return to the first without switching stops. A refresh during scrolling must preserve the current direction.

## 4. Simplify the stop picker

- [ ] Put Nearest and saved stops first in `SidebarView`, followed by Other Line and the Red and Green directories. Mark the current selection and keep the heart action on the board.
- [ ] Show Choose Stop when outside Dublin or when location is denied. Keep favourites and line browsing available in both cases.

**Done when** switching to a favourite takes two taps from the board and a manually selected stop survives relaunch abroad.

## 5. Show freshness and service changes

- [ ] Keep the last successful board visible during a refresh. Track its timestamp per stop. After two missed refresh intervals, replace live countdowns with a stale label, last update time and Retry.
- [ ] Show a disruption button when the feed contains both times and an alert. Open the full message in a scrollable view. A confirmed suspension replaces cached departures.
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
