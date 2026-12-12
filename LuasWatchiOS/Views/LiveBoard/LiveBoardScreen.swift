//
//  LiveBoardScreen.swift
//  LuasWatchiOS
//

import CoreLocation
import LuasAPI
import LuasApp
import SwiftData
import SwiftUI

struct LiveBoardScreen: View {
  @EnvironmentObject private var appModel: AppModel
  @Environment(\.modelContext) private var modelContext

  @Query(sort: \FavouriteStation.dateAdded, order: .reverse)
  private var favouriteRecords: [FavouriteStation]

  let feedStatus: LiveFeedStatus
  let reminderManager: DepartureReminderManager
  let onRefresh: () async -> Void
  let onSelectStation: (TrainStation, AppMode) -> Void
  let onSelectMode: (AppMode) -> Void
  let onShowOnMap: (TrainStation) -> Void
  let onOpenStations: () -> Void
  let onOpenMap: () -> Void

  @State private var direction: Direction = .both
  @State private var isFavourite: Bool = false
  @State private var reminderDraft: ReminderDraft?
  @State private var hapticCount = 0

  private let directory = TrainStations()
  private static let directionTransitionAnimation: Animation = .spring(response: 0.36, dampingFraction: 0.86)

  private var activeStation: TrainStation? {
    switch appModel.appState {
    case .foundDueTimes(let trains):
      return trains.station
    case .loadingDueTimes(let station, _), .errorGettingDueTimes(let station, _):
      return station
    default:
      return appModel.selectedStation
    }
  }

  private var walkMinutes: Int? {
    guard let station = activeStation, let loc = appModel.latestLocation else { return nil }
    return StationDistanceHelper.estimatedWalkMinutes(from: loc, to: station)
  }

  private var favouriteStations: [TrainStation] {
    favouriteRecords.compactMap { directory.station(shortCode: $0.shortCode) }
  }

  private var nearbyStations: [TrainStation] {
    guard let loc = appModel.latestLocation else { return [] }
    return Array(directory.closestStationsSorted(from: loc).prefix(5))
  }

  var body: some View {
    NavigationStack {
      ScrollView {
        VStack(alignment: .leading, spacing: 16) {
          if !favouriteStations.isEmpty {
            topQuickSwitchRail
          }

          VStack(alignment: .leading, spacing: 18) {
            if let station = activeStation {
              stationHeader(for: station)
            }

            LEDDepartureBoardView(
              appState: appModel.appState,
              direction: direction,
              lastUpdated: feedStatus.lastUpdated,
              walkMinutes: walkMinutes,
              activeReminder: reminderManager.activeReminder,
              onTapTrain: { station, train, dueMins in
                hapticCount += 1
                reminderDraft = ReminderDraft(
                  station: station,
                  train: train,
                  dueMinutes: dueMins,
                  walkMinutes: walkMinutes
                )
              },
              onRetry: {
                hapticCount += 1
                Task { await onRefresh() }
              },
              onOpenStations: onOpenStations,
              onOpenMap: onOpenMap,
              onGrantLocation: {
                appModel.appState = .gettingLocation
              }
            )

            if let reminder = reminderManager.activeReminder, reminder.fireDate > Date() {
              activeReminderBanner(reminder)
            }

            if let station = activeStation {
              directionControl(for: station)
            }

            nearbyQuickSection
          }
          .padding(.horizontal, 16)
        }
        .padding(.top, 8)
        .padding(.bottom, 28)
        .animation(Self.directionTransitionAnimation, value: direction)
      }
      .background(LEDTheme.appBackground.ignoresSafeArea())
      .refreshable {
        hapticCount += 1
        await onRefresh()
      }
      .navigationTitle("Live Departures")
      .navigationBarTitleDisplayMode(.inline)
      .toolbarBackground(LEDTheme.appBackground, for: .navigationBar)
      .toolbarTitleMenu {
        stationSwitcherMenuContent
      }
      .toolbar {
        ToolbarItem(placement: .topBarTrailing) {
          Button {
            hapticCount += 1
            Task { await onRefresh() }
          } label: {
            Image(systemName: "arrow.clockwise")
              .foregroundStyle(LEDTheme.ledAmber)
          }
          .accessibilityLabel("Refresh departure board")
        }
      }
      .onAppear {
        syncStationControls()
        reminderManager.pruneExpired()
      }
      .onChange(of: activeStation?.shortCode) { _, _ in
        syncStationControls()
      }
      .onChange(of: favouriteRecords.count) { _, _ in
        syncStationControls()
      }
      .sheet(item: $reminderDraft) { draft in
        LeaveNowReminderSheet(draft: draft, reminderManager: reminderManager)
      }
      .sensoryFeedback(.selection, trigger: hapticCount)
    }
  }

  // MARK: - Station Header & Action Pills

  private func stationHeader(for station: TrainStation) -> some View {
    VStack(alignment: .leading, spacing: 10) {
      HStack(alignment: .top, spacing: 10) {
        VStack(alignment: .leading, spacing: 6) {
          HStack(spacing: 8) {
            LineBadge(route: station.route)
            modeBadge
          }

          Text(station.name)
            .font(.system(size: 28, weight: .bold, design: .rounded))
            .foregroundStyle(.white)
            .lineLimit(2)
            .minimumScaleFactor(0.8)

          if let loc = appModel.latestLocation {
            let dist = StationDistanceHelper.formattedDistance(from: loc, to: station)
            HStack(spacing: 6) {
              Image(systemName: "figure.walk")
                .font(.caption.weight(.semibold))
              if let walk = walkMinutes {
                Text("\(dist) · ~\(walk) min walk")
              } else {
                Text(dist)
              }
            }
            .font(.subheadline)
            .foregroundStyle(.secondary)
          }
        }

        Spacer(minLength: 8)

        // Favourite toggle button
        Button {
          hapticCount += 1
          modelContext.toggleFavouriteStation(shortCode: station.shortCode)
          isFavourite.toggle()
        } label: {
          Image(systemName: isFavourite ? "heart.fill" : "heart")
            .font(.system(size: 18, weight: .semibold))
            .foregroundStyle(isFavourite ? LEDTheme.ledAmber : .white.opacity(0.75))
            .frame(width: 42, height: 42)
            .background(
              Circle()
                .fill(LEDTheme.cardSurface)
                .overlay(
                  Circle().strokeBorder(
                    isFavourite ? LEDTheme.ledAmber.opacity(0.55) : LEDTheme.cardStroke,
                    lineWidth: 1
                  )
                )
            )
        }
        .buttonStyle(.plain)
        .accessibilityLabel(isFavourite ? "Remove from favourites" : "Add to favourites")
      }

      // Quick station actions (Map, Walk Directions, Switch to Closest)
      HStack(spacing: 8) {
        actionChip(title: "On Map", systemImage: "map") {
          hapticCount += 1
          onShowOnMap(station)
        }

        actionChip(title: "Walk", systemImage: "arrow.triangle.turn.up.right.diamond") {
          hapticCount += 1
          StationDistanceHelper.openWalkingDirections(to: station)
        }

        if favouriteStations.isEmpty && appModel.appMode != .closest && !appModel.locationDenied {
          actionChip(title: "Nearest", systemImage: "location.fill") {
            hapticCount += 1
            onSelectMode(.closest)
          }
        }
      }
    }
  }

  private var modeBadge: some View {
    let text: String
    switch appModel.appMode {
    case .closest: text = "CLOSEST"
    case .closestOtherLine: text = "OTHER LINE"
    case .favourite: text = "FAVOURITE"
    case .nearby: text = "NEARBY"
    case .recents: text = "RECENT"
    case .specific: text = "SELECTED"
    }

    return Text(text)
      .font(.system(size: 10, weight: .semibold, design: .monospaced))
      .tracking(0.6)
      .foregroundStyle(.secondary)
      .padding(.horizontal, 8)
      .padding(.vertical, 4)
      .background(
        Capsule()
          .fill(LEDTheme.cardSurface)
          .overlay(Capsule().strokeBorder(LEDTheme.cardStroke, lineWidth: 1))
      )
  }

  private func actionChip(title: String, systemImage: String, action: @escaping () -> Void) -> some View {
    Button(action: action) {
      Label(title, systemImage: systemImage)
        .font(.system(size: 12, weight: .semibold))
        .foregroundStyle(.white.opacity(0.88))
        .padding(.horizontal, 12)
        .padding(.vertical, 7)
        .background(
          Capsule()
            .fill(LEDTheme.cardSurface)
            .overlay(Capsule().strokeBorder(LEDTheme.cardStroke, lineWidth: 1))
        )
    }
    .buttonStyle(.plain)
  }

  // MARK: - Active Reminder Banner

  private func activeReminderBanner(_ reminder: ActiveDepartureReminder) -> some View {
    TimelineView(.periodic(from: .now, by: 15)) { context in
      let remainingMins = max(1, Int(ceil(reminder.fireDate.timeIntervalSince(context.date) / 60)))
      HStack(spacing: 12) {
        Image(systemName: "bell.badge.fill")
          .font(.title3)
          .ledPhosphor(color: LEDTheme.ledAmberBright, glowRadius: 4)

        VStack(alignment: .leading, spacing: 2) {
          Text("Leave Now alert in ~\(remainingMins) min")
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(.white)
          Text("\(reminder.stationName) → \(reminder.destination)")
            .font(.caption)
            .foregroundStyle(.secondary)
        }

        Spacer()

        Button("Cancel") {
          hapticCount += 1
          reminderManager.cancelActiveReminder()
        }
        .font(.caption.weight(.semibold))
        .foregroundStyle(LEDTheme.ledAlert)
      }
      .padding(12)
      .background(
        RoundedRectangle(cornerRadius: 12, style: .continuous)
          .fill(LEDTheme.cardSurface)
          .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
              .strokeBorder(LEDTheme.ledAmber.opacity(0.45), lineWidth: 1)
          )
      )
    }
  }

  // MARK: - Direction Filter Control

  @ViewBuilder
  private func directionControl(for station: TrainStation) -> some View {
    if station.allowsSwitchingDirection {
      Picker("Direction", selection: $direction.animation(Self.directionTransitionAnimation)) {
        Text("Both").tag(Direction.both)
        Text("Inbound").tag(Direction.inbound)
        Text("Outbound").tag(Direction.outbound)
      }
      .pickerStyle(.segmented)
      .onChange(of: direction) { _, newValue in
        hapticCount += 1
        modelContext.createOrUpdate(shortCode: station.shortCode, to: newValue)
      }
    } else {
      HStack(spacing: 6) {
        Image(systemName: "arrow.right.circle")
          .font(.caption)
        Text(station.isFinalStop ? "Terminus stop — single departure direction" : "One-way city centre stop")
          .font(.caption)
      }
      .foregroundStyle(.secondary)
    }
  }

  // MARK: - Top Quick-Switch Rail & Nav Title Menu (Option 2 + Option 4)

  private var topQuickSwitchRail: some View {
    ScrollViewReader { proxy in
      ScrollView(.horizontal, showsIndicators: false) {
        HStack(spacing: 8) {
          if !appModel.locationDenied {
            let isNearestActive = appModel.appMode == .closest
            Button {
              hapticCount += 1
              onSelectMode(.closest)
            } label: {
              HStack(spacing: 5) {
                Image(systemName: "location.fill")
                  .font(.system(size: 11, weight: .semibold))
                  .foregroundStyle(isNearestActive ? LEDTheme.ledAmberBright : .secondary)
                Text("Nearest")
                  .font(.subheadline.weight(isNearestActive ? .bold : .medium))
                  .foregroundStyle(isNearestActive ? LEDTheme.ledAmberBright : .white.opacity(0.88))
              }
              .padding(.horizontal, 12)
              .padding(.vertical, 7)
              .background(
                Capsule()
                  .fill(isNearestActive ? LEDTheme.cardSurfaceElevated : LEDTheme.cardSurface)
                  .overlay(
                    Capsule()
                      .strokeBorder(
                        isNearestActive ? LEDTheme.ledAmber.opacity(0.70) : LEDTheme.cardStroke,
                        lineWidth: 1
                      )
                  )
              )
            }
            .buttonStyle(.plain)
            .id("nearest")
          }

          ForEach(favouriteStations) { station in
            let isSelected = activeStation?.shortCode == station.shortCode && appModel.appMode != .closest
            Button {
              hapticCount += 1
              onSelectStation(station, .favourite(station))
            } label: {
              HStack(spacing: 6) {
                Circle()
                  .fill(LEDTheme.lineColor(for: station.route))
                  .frame(width: 7, height: 7)
                Text(station.name)
                  .font(.subheadline.weight(isSelected ? .bold : .medium))
                  .foregroundStyle(isSelected ? LEDTheme.ledAmberBright : .white.opacity(0.90))
              }
              .padding(.horizontal, 12)
              .padding(.vertical, 7)
              .background(
                Capsule()
                  .fill(isSelected ? LEDTheme.cardSurfaceElevated : LEDTheme.cardSurface)
                  .overlay(
                    Capsule()
                      .strokeBorder(
                        isSelected ? LEDTheme.ledAmber.opacity(0.70) : LEDTheme.cardStroke,
                        lineWidth: 1
                      )
                  )
              )
            }
            .buttonStyle(.plain)
            .id(station.shortCode)
          }
        }
        .padding(.horizontal, 16)
      }
      .onChange(of: activeStation?.shortCode) { _, newCode in
        withAnimation(.easeInOut(duration: 0.25)) {
          if appModel.appMode == .closest {
            proxy.scrollTo("nearest", anchor: .leading)
          } else if let newCode {
            proxy.scrollTo(newCode, anchor: .center)
          }
        }
      }
      .onChange(of: appModel.appMode) { _, newMode in
        if newMode == .closest {
          withAnimation(.easeInOut(duration: 0.25)) {
            proxy.scrollTo("nearest", anchor: .leading)
          }
        }
      }
    }
  }

  @ViewBuilder
  private var stationSwitcherMenuContent: some View {
    if !appModel.locationDenied {
      Button {
        hapticCount += 1
        onSelectMode(.closest)
      } label: {
        Label(
          "Nearest Stop",
          systemImage: appModel.appMode == .closest ? "checkmark" : "location.fill"
        )
      }

      if appModel.latestLocation != nil {
        Button {
          hapticCount += 1
          onSelectMode(.closestOtherLine)
        } label: {
          Label(
            "Closest Other Line",
            systemImage: appModel.appMode == .closestOtherLine ? "checkmark" : "arrow.left.arrow.right"
          )
        }
      }
    }

    if !favouriteStations.isEmpty {
      Section("Favourites") {
        ForEach(favouriteStations) { station in
          let isSelected = activeStation?.shortCode == station.shortCode && appModel.appMode != .closest
          Button {
            hapticCount += 1
            onSelectStation(station, .favourite(station))
          } label: {
            Label(
              "\(station.name) (\(station.route == .red ? "Red" : "Green"))",
              systemImage: isSelected ? "checkmark" : "heart.fill"
            )
          }
        }
      }
    } else {
      Section("Favourites") {
        Text("Tap ♡ on any stop to save")
      }
    }

    Divider()

    Button {
      hapticCount += 1
      onOpenStations()
    } label: {
      Label("Browse All 67 Stops", systemImage: "list.bullet")
    }
  }

  // MARK: - Quick Switch: Nearby & Interchange

  private var nearbyQuickSection: some View {
    VStack(alignment: .leading, spacing: 10) {
      HStack {
        Text("NEARBY STOPS")
          .font(.system(size: 11, weight: .bold, design: .monospaced))
          .tracking(1.0)
          .foregroundStyle(.secondary)

        Spacer()

        if !appModel.locationDenied && appModel.latestLocation != nil {
          Button {
            hapticCount += 1
            onSelectMode(.closestOtherLine)
          } label: {
            Label("Other Line", systemImage: "arrow.left.arrow.right")
              .font(.caption.weight(.semibold))
              .foregroundStyle(LEDTheme.ledAmber)
          }
          .buttonStyle(.plain)
        }
      }

      if let userLocation = appModel.latestLocation, !nearbyStations.isEmpty {
        VStack(spacing: 0) {
          ForEach(Array(nearbyStations.enumerated()), id: \.element.id) { index, station in
            let isSelected = activeStation?.shortCode == station.shortCode
            Button {
              hapticCount += 1
              onSelectStation(station, .nearby(station))
            } label: {
              HStack(spacing: 12) {
                RoundedRectangle(cornerRadius: 2)
                  .fill(LEDTheme.lineColor(for: station.route))
                  .frame(width: 4, height: 26)

                VStack(alignment: .leading, spacing: 2) {
                  Text(station.name)
                    .font(.subheadline.weight(isSelected ? .bold : .medium))
                    .foregroundStyle(isSelected ? LEDTheme.ledAmberBright : .white)
                  Text(LEDTheme.lineLabel(for: station.route))
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                }

                Spacer()

                Text(StationDistanceHelper.formattedDistance(from: userLocation, to: station))
                  .font(.system(size: 13, weight: .semibold, design: .monospaced))
                  .foregroundStyle(.secondary)

                Image(systemName: "chevron.right")
                  .font(.caption2.weight(.bold))
                  .foregroundStyle(.tertiary)
              }
              .padding(.horizontal, 14)
              .padding(.vertical, 11)
              .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            if index < nearbyStations.count - 1 {
              Divider()
                .overlay(LEDTheme.cardStroke)
                .padding(.leading, 30)
            }
          }
        }
        .background(
          RoundedRectangle(cornerRadius: 14, style: .continuous)
            .fill(LEDTheme.cardSurface)
            .overlay(
              RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(LEDTheme.cardStroke, lineWidth: 1)
            )
        )
      } else {
        HStack(spacing: 12) {
          Image(systemName: "location.slash")
            .foregroundStyle(.secondary)
          Text("Enable Location Services to see walking distances and closest stops, or browse all 67 stops on the Map.")
            .font(.caption)
            .foregroundStyle(.secondary)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
          RoundedRectangle(cornerRadius: 14, style: .continuous)
            .fill(LEDTheme.cardSurface)
            .overlay(
              RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(LEDTheme.cardStroke, lineWidth: 1)
            )
        )
      }
    }
  }

  // MARK: - State Sync (Fixes stale direction & favourite bug)

  private func syncStationControls() {
    guard let station = activeStation else { return }
    direction = modelContext.directionConsideringStationType(for: station.shortCode)
    isFavourite = modelContext.doesFavouriteStationExist(shortCode: station.shortCode)
  }
}
