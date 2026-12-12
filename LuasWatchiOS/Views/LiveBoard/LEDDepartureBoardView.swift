//
//  LEDDepartureBoardView.swift
//  LuasWatchiOS
//

import LuasAPI
import LuasApp
import SwiftUI

/// Authentic recessed amber-on-black LED Passenger Information Display (PID)
/// modeled on Dublin Luas platform signs without official Luas/TFI branding.
struct LEDDepartureBoardView: View {
  let appState: AppState
  let direction: Direction
  let lastUpdated: Date?
  let walkMinutes: Int?
  let activeReminder: ActiveDepartureReminder?
  let onTapTrain: (TrainStation, Train, Int) -> Void
  let onRetry: () -> Void
  let onOpenStations: () -> Void
  let onOpenMap: () -> Void
  let onGrantLocation: () -> Void

  var body: some View {
    VStack(spacing: 0) {
      // Recessed dot-matrix LED screen
      VStack(alignment: .leading, spacing: 10) {
        boardTopBar

        Rectangle()
          .fill(LEDTheme.boardDivider)
          .frame(height: 1)

        boardContent
      }
      .padding(14)
      .background(LEDMatrixBackground(cornerRadius: 12))
      .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
    .padding(10)
    .background(
      RoundedRectangle(cornerRadius: 18, style: .continuous)
        .fill(
          LinearGradient(
            colors: [LEDTheme.boardHousing, Color(red: 0.067, green: 0.075, blue: 0.090)],
            startPoint: .top,
            endPoint: .bottom
          )
        )
        .overlay(
          RoundedRectangle(cornerRadius: 18, style: .continuous)
            .strokeBorder(LEDTheme.boardBezelHighlight, lineWidth: 1)
        )
        .shadow(color: .black.opacity(0.65), radius: 18, x: 0, y: 10)
    )
  }

  // MARK: - Top Status Bar (Live Clock & Feed Status)

  private var boardTopBar: some View {
    TimelineView(.periodic(from: .now, by: 1)) { context in
      HStack(spacing: 8) {
        Text(context.date, format: .dateTime.hour(.twoDigits(amPM: .omitted)).minute(.twoDigits))
          .font(.system(size: 13, weight: .bold, design: .monospaced))
          .monospacedDigit()
          .ledPhosphor(color: LEDTheme.ledAmberBright, glowRadius: 3)

        Spacer()

        HStack(spacing: 6) {
          Circle()
            .fill(statusDotColor)
            .frame(width: 6, height: 6)
            .shadow(color: statusDotColor.opacity(0.8), radius: 3)

          Text(statusText(now: context.date))
            .font(.system(size: 10, weight: .semibold, design: .monospaced))
            .tracking(0.6)
            .ledPhosphor(color: LEDTheme.ledAmberMuted, glowRadius: 1)
        }
      }
    }
  }

  private var statusDotColor: Color {
    switch appState {
    case .foundDueTimes:
      return LEDTheme.ledLiveGreen
    case .loadingDueTimes, .gettingLocation, .idle:
      return LEDTheme.ledAmber
    case .errorGettingDueTimes, .errorGettingLocation, .errorGettingStationTooFarAway, .locationAuthorizationUnknown:
      return LEDTheme.ledAlert
    }
  }

  private func statusText(now: Date) -> String {
    switch appState {
    case .loadingDueTimes:
      return "UPDATING"
    case .gettingLocation:
      return "LOCATING"
    case .idle:
      return "STARTING"
    case .errorGettingDueTimes, .errorGettingLocation, .errorGettingStationTooFarAway:
      return "OFFLINE"
    case .locationAuthorizationUnknown:
      return "GPS NEEDED"
    case .foundDueTimes:
      guard let lastUpdated else { return "LIVE" }
      let seconds = max(0, Int(now.timeIntervalSince(lastUpdated)))
      if seconds < 5 {
        return "LIVE · NOW"
      } else if seconds < 60 {
        return "LIVE · \(seconds)S AGO"
      } else {
        return "LIVE · \(seconds / 60)M AGO"
      }
    }
  }

  // MARK: - Main Board Content

  @ViewBuilder
  private var boardContent: some View {
    switch appState {
    case .idle:
      statusMessageView(
        headline: "INITIALISING DISPLAY...",
        detail: "Connecting to Dublin tram forecast feed"
      )

    case .gettingLocation:
      statusMessageView(
        headline: "LOCATING NEAREST STOP...",
        detail: "Finding the closest Luas platform to you"
      )

    case .locationAuthorizationUnknown:
      VStack(spacing: 14) {
        statusMessageView(
          headline: "LOCATION ACCESS NEEDED",
          detail: "Allow GPS to auto-detect your nearest stop, or choose any stop manually."
        )
        HStack(spacing: 10) {
          boardActionButton(title: "Enable GPS", systemImage: "location.fill", primary: true, action: onGrantLocation)
          boardActionButton(title: "Stations", systemImage: "list.bullet", primary: false, action: onOpenStations)
        }
      }

    case .errorGettingLocation(let message):
      VStack(spacing: 14) {
        statusMessageView(headline: "LOCATION UNAVAILABLE", detail: message, isAlert: true)
        HStack(spacing: 10) {
          boardActionButton(title: "Open Map", systemImage: "map.fill", primary: true, action: onOpenMap)
          boardActionButton(title: "All Stops", systemImage: "list.bullet", primary: false, action: onOpenStations)
        }
      }

    case .errorGettingStationTooFarAway(let message):
      VStack(spacing: 14) {
        statusMessageView(headline: "OUTSIDE DUBLIN AREA", detail: message, isAlert: false)
        HStack(spacing: 10) {
          boardActionButton(title: "Explore Map", systemImage: "map.fill", primary: true, action: onOpenMap)
          boardActionButton(title: "Choose Stop", systemImage: "list.bullet", primary: false, action: onOpenStations)
        }
      }

    case .loadingDueTimes(let station, let cachedTrains):
      if let cachedTrains {
        departuresContent(station: station, trains: cachedTrains, isLoading: true)
      } else {
        statusMessageView(
          headline: "FETCHING \(station.name.uppercased())...",
          detail: "Reading live tram arrivals"
        )
      }

    case .errorGettingDueTimes(_, let message):
      VStack(spacing: 14) {
        statusMessageView(headline: "SERVICE NOTICE", detail: message, isAlert: true)
        boardActionButton(title: "Retry Feed", systemImage: "arrow.clockwise", primary: true, action: onRetry)
      }

    case .foundDueTimes(let trains):
      departuresContent(station: trains.station, trains: trains, isLoading: false)
    }
  }

  // MARK: - Departures Table

  @ViewBuilder
  private func departuresContent(station: TrainStation, trains: TrainsByDirection, isLoading: Bool) -> some View {
    VStack(alignment: .leading, spacing: 10) {
      // Column headers
      HStack {
        Text("DESTINATION")
        Spacer()
        Text("MINS")
      }
      .font(.system(size: 11, weight: .bold, design: .monospaced))
      .tracking(1.1)
      .ledPhosphor(color: LEDTheme.ledAmberMuted, glowRadius: 1)

      if station.allowsSwitchingDirection {
        let showInbound = direction == .both || direction == .inbound
        let showOutbound = direction == .both || direction == .outbound
        let maxTrams = direction == .both ? 5 : 6

        VStack(alignment: .leading, spacing: 10) {
          if showInbound {
            directionSection(
              label: direction == .both ? "◀ INBOUND" : nil,
              station: station,
              trams: Array(trains.inbound.prefix(maxTrams))
            )
            .transition(.opacity.combined(with: .move(edge: .top)))
          }

          if showInbound && showOutbound {
            Rectangle()
              .fill(LEDTheme.boardDivider)
              .frame(height: 1)
              .transition(.opacity)
          }

          if showOutbound {
            directionSection(
              label: direction == .both ? "OUTBOUND ▶" : nil,
              station: station,
              trams: Array(trains.outbound.prefix(maxTrams))
            )
            .transition(.opacity.combined(with: .move(edge: .bottom)))
          }
        }
        .clipped()
      } else {
        let singleList = !trains.inbound.isEmpty ? trains.inbound : trains.outbound
        directionSection(
          label: !trains.inbound.isEmpty ? "◀ INBOUND" : (!trains.outbound.isEmpty ? "OUTBOUND ▶" : nil),
          station: station,
          trams: Array(singleList.prefix(6))
        )
      }

      // Live service message ticker (from XML API)
      if let message = trains.message,
        !message.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
      {
        LEDTickerView(message: message)
          .padding(.top, 4)
      }

      // Subtle interactive hint for Leave-Now reminders
      HStack(spacing: 5) {
        Image(systemName: "bell.badge")
          .font(.system(size: 10))
        Text("Tap any upcoming tram for a Leave Now reminder")
          .font(.system(size: 10, weight: .medium, design: .monospaced))
      }
      .foregroundStyle(LEDTheme.ledAmberMuted.opacity(0.75))
      .padding(.top, 2)
    }
    .opacity(isLoading ? 0.68 : 1.0)
    .animation(.easeInOut(duration: 0.2), value: isLoading)
    .animation(.spring(response: 0.36, dampingFraction: 0.86), value: direction)
  }

  @ViewBuilder
  private func directionSection(label: String?, station: TrainStation, trams: [Train]) -> some View {
    VStack(alignment: .leading, spacing: 6) {
      if let label {
        Text(label)
          .font(.system(size: 10, weight: .bold, design: .monospaced))
          .tracking(1.0)
          .ledPhosphor(color: LEDTheme.ledAmberMuted, glowRadius: 1)
          .transition(.opacity)
      }

      if trams.isEmpty {
        Text("NO TRAMS FORECAST")
          .font(.system(size: 15, weight: .semibold, design: .monospaced))
          .ledPhosphor(color: LEDTheme.ledAmberMuted, glowRadius: 2)
          .frame(maxWidth: .infinity, alignment: .leading)
          .padding(.vertical, 6)
      } else {
        ForEach(Array(trams.enumerated()), id: \.offset) { _, train in
          let dueMins = StationDistanceHelper.parsedDueMinutes(from: train.dueTime)
          let catchability = StationDistanceHelper.catchability(dueTime: train.dueTime, walkMinutes: walkMinutes)
          let hasReminder = activeReminder.map {
            $0.stationShortCode == station.shortCode
              && $0.destination == train.destinationDescription
              && $0.direction == train.direction
              && $0.fireDate > Date()
          } ?? false

          LEDTramRow(
            train: train,
            dueMinutes: dueMins,
            catchability: catchability,
            hasReminder: hasReminder
          ) {
            if let mins = dueMins, mins >= 2 {
              onTapTrain(station, train, mins)
            }
          }
          .transition(.opacity)
        }
      }
    }
    .fixedSize(horizontal: false, vertical: true)
  }

  private func statusMessageView(headline: String, detail: String, isAlert: Bool = false) -> some View {
    VStack(spacing: 8) {
      Text(headline)
        .font(.system(size: 15, weight: .bold, design: .monospaced))
        .tracking(0.8)
        .multilineTextAlignment(.center)
        .ledPhosphor(color: isAlert ? LEDTheme.ledAlert : LEDTheme.ledAmber, glowRadius: 4)

      Text(detail)
        .font(.system(size: 12, weight: .medium, design: .monospaced))
        .multilineTextAlignment(.center)
        .ledPhosphor(color: LEDTheme.ledAmber.opacity(0.75), glowRadius: 1)
    }
    .frame(maxWidth: .infinity, minHeight: 110)
    .padding(.vertical, 12)
  }

  private func boardActionButton(title: String, systemImage: String, primary: Bool, action: @escaping () -> Void) -> some View {
    Button(action: action) {
      Label(title, systemImage: systemImage)
        .font(.system(size: 12, weight: .semibold, design: .monospaced))
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity)
        .background(
          RoundedRectangle(cornerRadius: 8, style: .continuous)
            .fill(primary ? LEDTheme.ledAmber.opacity(0.18) : Color.white.opacity(0.06))
            .overlay(
              RoundedRectangle(cornerRadius: 8, style: .continuous)
                .strokeBorder(primary ? LEDTheme.ledAmber.opacity(0.6) : Color.white.opacity(0.16), lineWidth: 1)
            )
        )
        .foregroundStyle(primary ? LEDTheme.ledAmberBright : .white.opacity(0.85))
    }
    .buttonStyle(.plain)
  }
}

// MARK: - Individual LED Tram Row

private struct LEDTramRow: View {
  let train: Train
  let dueMinutes: Int?
  let catchability: StationDistanceHelper.Catchability
  let hasReminder: Bool
  let onTap: () -> Void

  private var isDue: Bool {
    train.dueTime.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() == "due"
  }

  private var isUnlikely: Bool {
    catchability == .unlikely
  }

  private var isTappable: Bool {
    (dueMinutes ?? 0) >= 2
  }

  var body: some View {
    Button(action: onTap) {
      HStack(spacing: 8) {
        Text(train.destinationDescription)
          .font(.system(size: 18, weight: .semibold, design: .monospaced))
          .lineLimit(1)
          .minimumScaleFactor(0.8)
          .ledPhosphor(
            color: isDue ? LEDTheme.ledAmberBright : LEDTheme.ledAmber,
            glowRadius: isDue ? 6 : 4,
            isDimmed: isUnlikely
          )

        if hasReminder {
          Image(systemName: "bell.fill")
            .font(.system(size: 12, weight: .bold))
            .ledPhosphor(color: LEDTheme.ledAmberBright, glowRadius: 4)
        } else if isUnlikely {
          Image(systemName: "figure.walk")
            .font(.system(size: 11, weight: .semibold))
            .foregroundStyle(LEDTheme.ledAmberMuted)
            .accessibilityLabel("Departs sooner than walking time")
        }

        Spacer(minLength: 6)

        if isDue {
          Text("DUE")
            .font(.system(size: 18, weight: .heavy, design: .monospaced))
            .tracking(1.0)
            .ledPhosphor(color: LEDTheme.ledAmberBright, glowRadius: 7, isDimmed: isUnlikely)
        } else {
          HStack(alignment: .firstTextBaseline, spacing: 3) {
            Text(train.dueTimeDescriptionShort)
              .font(.system(size: 19, weight: .bold, design: .monospaced))
              .monospacedDigit()
              .ledPhosphor(color: LEDTheme.ledAmber, glowRadius: 4, isDimmed: isUnlikely)
            Text("min")
              .font(.system(size: 11, weight: .semibold, design: .monospaced))
              .ledPhosphor(color: LEDTheme.ledAmberMuted, glowRadius: 1, isDimmed: isUnlikely)
          }
        }
      }
      .padding(.vertical, 4)
      .padding(.horizontal, 4)
      .background(
        RoundedRectangle(cornerRadius: 6, style: .continuous)
          .fill(hasReminder ? LEDTheme.ledAmber.opacity(0.08) : Color.clear)
      )
      .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .disabled(!isTappable)
  }
}
