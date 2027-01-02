# LuasWatch roadmap

## 1. Protect departure accuracy

The [2 January audit](audit.md) identified ten issues locally. [GitHub Issues](https://github.com/roland9/LuasWatch/issues?q=is%3Aissue+is%3Aopen) had no open reports when checked that day. The order below is proposed. Each audit ID has a regression scenario.

- [x] **A1** — Validate the forecast root and tram attributes. Keep valid departures when a sibling is malformed.
- [x] **A2, A6** — Ignore superseded results and enforce the same 50 km boundary for both automatic modes on both devices.
- [x] **A3, A4** — Use the forecast timestamp, reject elapsed alerts, replace pending reminders by ID and restore newly scheduled reminders on launch.
- [ ] **Device checks** — Verify notification delivery after relaunch and cancellation on a physical iPhone. Confirm manual watch selection outside Dublin.
- [ ] **A5** — Distinguish two departures to the same destination when marking the active reminder.
- [ ] **A9** — Distinguish server errors, no service, no connection and unavailable location.
- [ ] **A10** — Verify parser deallocation under repeated failures after changing stack back-references to weak.

## 2. Refresh watchOS

Follow the [seven-step watchOS plan](watchos-refresh.md), including the title overlap (A7) and row identity (A8) fixes.

Start with the [42 mm board](../screenshots/watch-series-12-42mm/01_watch_live_green.png). The menu obscures the station name, the divider leaves riders to infer direction, and the minute values have no unit. Keep the amber departures on black. Use red or green as a small line marker alongside a text label so the board remains legible in grayscale.

### First glance

Proposed content order for the same stop, using illustrative times. Keep the system toolbar clear above the station.

```text
St. Stephen’s Green
Green line · Both          min
Inbound
Broombridge                  3
Broombridge                 17
Outbound
Brides Glen                  5
Brides Glen                 18
Updated 12s ago
```

- [ ] **A7** — Let the station title wrap. Use aligned monospaced minutes, emphasise the first departure in each direction and spell out “Due”. At large text sizes, prioritise one departure per direction before showing additional rows.
- [ ] Replace the arrow cycle with a labelled Both / Inbound / Outbound menu. Hide irrelevant controls at one-way stops. Keep the favourite toggle within reach and announce its current state.
- [ ] Let the Digital Crown reveal later departures in the same list. Move line browsing into the stop picker to avoid a page change while reading. Put Nearest and favourites first, then Other Line and all stops.
- [ ] On refresh, keep the last board steady and update the age. After two missed 12-second refreshes, label cached times as stale, show Retry and stop presenting old minutes as current. Replace the board immediately for a confirmed service suspension.
- [ ] Show a tappable service alert when the feed reports disruption alongside departures. Open the full text in a scrolling view. Offer Choose Stop when GPS fails.
- [ ] Keep the existing circular and corner launchers. Since [their content](../LuasWatchComplications/LuasWatchComplications.swift) is static, replace the five hourly entries with a single entry and verify launch from each family.

**Acceptance** — Test 40, 42, 46 and 49 mm layouts, including Leopardstown Valley, one-way stops, two trams to the same destination, no service and a cold launch offline. Check that VoiceOver reads “Inbound, Broombridge, 3 minutes” once and keeps focus through refresh. Verify the watch works away from the phone.

## 3. Refine iOS

- [ ] **Live** — Keep the compact navigation title when scrolling and reduce repeated station text at the top. Prioritise the first catchable tram. Pair dimming with “Tight” or “Unlikely” and explain that walking time uses straight-line distance.
- [ ] **Reminders** — Show the intended departure and alert clock times together. Explain when an alert replaces an existing one. For Due and one-minute rows, omit the reminder action and clarify the current “Tap any upcoming tram” hint.
- [ ] **Map and onboarding** — Refresh visible previews, show their age and give failures a retry action. Keep manual station selection available before asking for location. Test denied access, slow GPS and travel outside Dublin.
- [ ] **Stations** — Show line and favourite state in search results. Verify large type and VoiceOver with long stop names, diacritics and short codes.
- [ ] **Accessibility** — Scale small LED labels with Dynamic Type, make the reminder sheet scrollable at large sizes and verify tap targets with increased contrast enabled.

## 4. Release checks

- [ ] Run the [test suites](testing-and-ci.md) with the audit regression cases. Require map preview assertions and add a watch navigation test.
- [ ] On paired devices, change favourites and directions offline, reconnect in both orders and verify the same choices survive relaunch. Check that a save failure is visible.

### Continuous service ticker

The iOS [ticker](../LuasWatchiOS/DesignSystem/LEDTickerView.swift) now scrolls long messages right to left at 36 points per second with a 24-point gap between copies. It passed Swift type-checking. Visual verification is still open.

- [ ] Watch two complete loops on a narrow iPhone. Check for pauses, jumps or reversals where the copies meet.
- [ ] Let the board refresh after 12 seconds. An unchanged message should keep moving without restarting.
- [ ] Switch between a long alert and a short status message. Check that the old text disappears and the short message stays still.
- [ ] Rotate the device and check that scrolling stops when the message fits and resumes when it overflows.

- [ ] Verify that VoiceOver reads the message once, even while both copies are visible.
- [ ] With Reduce Motion enabled, provide a way to read the entire alert without automatic scrolling.
