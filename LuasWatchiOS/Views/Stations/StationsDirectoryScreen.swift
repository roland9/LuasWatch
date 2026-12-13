//
//  StationsDirectoryScreen.swift
//  LuasWatchiOS
//

import CoreLocation
import LuasAPI
import LuasApp
import SwiftData
import SwiftUI

struct StationsDirectoryScreen: View {
  @EnvironmentObject private var appModel: AppModel
  @Environment(\.modelContext) private var modelContext

  @Query(sort: \FavouriteStation.dateAdded, order: .reverse)
  private var favouriteRecords: [FavouriteStation]

  let isOnboarding: Bool
  let locationStatus: LocationStatusModel
  let recentStore: RecentStationsStore
  let fetchPreview: (TrainStation) async throws -> TrainsByDirection
  let onSelectStation: (TrainStation, AppMode) -> Void
  let onSelectMode: (AppMode) -> Void
  let onRequestLocation: () -> Void
  let onRetryLocation: () -> Void
  let onOpenMap: () -> Void

  @State private var searchText = ""
  @State private var selectedBrowseRoute: Route = .green
  @State private var hapticCount = 0

  private let directory = TrainStations()

  private var locationPhase: OnboardingLocationPhase {
    locationStatus.phase(latestLocation: appModel.latestLocation, directory: directory)
  }

  private var isInDublinArea: Bool {
    StationDistanceHelper.isWithinDublinArea(appModel.latestLocation, directory: directory)
  }

  private var isOutsideDublin: Bool {
    appModel.latestLocation != nil && !isInDublinArea
  }

  private var closestDublinStation: TrainStation? {
    if case .foundInDublin(let station, _) = locationPhase {
      return station
    }
    return nil
  }

  private var favouriteShortCodes: Set<String> {
    Set(favouriteRecords.map(\.shortCode))
  }

  private var uniqueFavouriteRecords: [FavouriteStation] {
    var seen = Set<String>()
    return favouriteRecords.filter { seen.insert($0.shortCode).inserted }
  }

  private var favouriteStations: [TrainStation] {
    uniqueFavouriteRecords.compactMap { directory.station(shortCode: $0.shortCode) }
  }

  private var recentStations: [TrainStation] {
    recentStore.stations(from: directory)
  }

  private var filteredStations: [TrainStation] {
    Self.filterStations(directory.allStations, query: searchText)
  }

  private var browsedLineStations: [TrainStation] {
    switch selectedBrowseRoute {
    case .green: return directory.greenLineStations
    case .red: return directory.redLineStations
    }
  }

  /// Diacritic- and case-insensitive search across station name and 3-letter code.
  static func filterStations(_ stations: [TrainStation], query: String) -> [TrainStation] {
    let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !trimmed.isEmpty else { return stations }
    return stations.filter { station in
      station.name.localizedStandardContains(trimmed)
        || station.shortCode.localizedStandardContains(trimmed)
    }
  }

  var body: some View {
    NavigationStack {
      List {
        if !searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
          searchResultsSection
        } else {
          if isOnboarding {
            OnboardingStationsHeaderView(
              phase: locationPhase,
              userLocation: appModel.latestLocation,
              directory: directory,
              favouriteShortCodes: favouriteShortCodes,
              fetchPreview: fetchPreview,
              onSelectMode: { mode in
                hapticCount += 1
                onSelectMode(mode)
              },
              onSelectStation: { station, mode in
                hapticCount += 1
                onSelectStation(station, mode)
              },
              onToggleFavourite: { station in
                hapticCount += 1
                modelContext.toggleFavouriteStation(shortCode: station.shortCode)
              },
              onRequestLocation: {
                hapticCount += 1
                onRequestLocation()
              },
              onRetryLocation: {
                hapticCount += 1
                onRetryLocation()
              },
              onOpenMap: {
                hapticCount += 1
                onOpenMap()
              }
            )
          } else {
            autoLocationSection
          }

          if !favouriteStations.isEmpty {
            favouritesSection
          }

          if !recentStations.isEmpty {
            recentsSection
          }

          browseByLineSection

          aboutFooterSection
        }
      }
      .listStyle(.insetGrouped)
      .scrollContentBackground(.hidden)
      .background(LEDTheme.appBackground.ignoresSafeArea())
      .searchable(
        text: $searchText,
        placement: .navigationBarDrawer(displayMode: .always),
        prompt: "Search 67 Luas stops or codes"
      )
      .navigationTitle(isOnboarding ? "Choose Your Stop" : "Stations")
      .navigationBarTitleDisplayMode(.large)
      .toolbarBackground(LEDTheme.appBackground, for: .navigationBar)
      .sensoryFeedback(.selection, trigger: hapticCount)
    }
  }

  // MARK: - Search Results

  @ViewBuilder
  private var searchResultsSection: some View {
    if filteredStations.isEmpty {
      Section {
        ContentUnavailableView.search(text: searchText)
          .listRowBackground(LEDTheme.cardSurface)
      }
    } else {
      Section("Matching Stops (\(filteredStations.count))") {
        ForEach(filteredStations) { station in
          stationRow(station, mode: .specific(station))
        }
      }
    }
  }

  // MARK: - Auto Location Section

  private var autoLocationSection: some View {
    let automaticDisabled = appModel.locationDenied || isOutsideDublin

    return Section {
      Button {
        hapticCount += 1
        onSelectMode(.closest)
      } label: {
        HStack(spacing: 12) {
          Image(systemName: "location.fill.viewfinder")
            .foregroundStyle(automaticDisabled ? Color.secondary : LEDTheme.ledAmber)
            .frame(width: 24)
          VStack(alignment: .leading, spacing: 2) {
            Text("Closest Stop")
              .foregroundStyle(automaticDisabled ? Color.secondary : Color.white)
              .fontWeight(appModel.appMode == .closest ? .bold : .medium)
            if isInDublinArea,
              let loc = appModel.latestLocation,
              let closest = directory.closestStation(from: loc)
            {
              Text("\(closest.name) · \(StationDistanceHelper.formattedDistance(from: loc, to: closest))")
                .font(.caption)
                .foregroundStyle(.secondary)
            } else if locationStatus.isAcquiringLocation {
              HStack(spacing: 6) {
                ProgressView()
                  .tint(LEDTheme.ledAmber)
                  .scaleEffect(0.65)
                Text("Locating...")
                  .font(.caption)
                  .foregroundStyle(.secondary)
              }
            }
          }
          Spacer()
          if appModel.appMode == .closest && !automaticDisabled {
            Image(systemName: "checkmark")
              .font(.caption.weight(.bold))
              .foregroundStyle(LEDTheme.ledAmber)
          }
        }
      }
      .disabled(automaticDisabled)
      .listRowBackground(LEDTheme.cardSurface)

      Button {
        hapticCount += 1
        onSelectMode(.closestOtherLine)
      } label: {
        HStack(spacing: 12) {
          Image(systemName: "arrow.left.arrow.right.circle.fill")
            .foregroundStyle(automaticDisabled ? Color.secondary : LEDTheme.ledAmber.opacity(0.85))
            .frame(width: 24)
          VStack(alignment: .leading, spacing: 2) {
            Text("Closest Other Line")
              .foregroundStyle(automaticDisabled ? Color.secondary : Color.white)
              .fontWeight(appModel.appMode == .closestOtherLine ? .bold : .medium)
            if isInDublinArea,
              let loc = appModel.latestLocation,
              let closest = directory.closestStation(from: loc),
              let other = directory.closestStation(from: loc, route: closest.route.other)
            {
              Text("\(other.name) (\(LEDTheme.lineLabel(for: other.route))) · \(StationDistanceHelper.formattedDistance(from: loc, to: other))")
                .font(.caption)
                .foregroundStyle(.secondary)
            }
          }
          Spacer()
          if appModel.appMode == .closestOtherLine && !automaticDisabled {
            Image(systemName: "checkmark")
              .font(.caption.weight(.bold))
              .foregroundStyle(LEDTheme.ledAmber)
          }
        }
      }
      .disabled(automaticDisabled)
      .listRowBackground(LEDTheme.cardSurface)
    } header: {
      Text("Automatic")
    } footer: {
      if appModel.locationDenied {
        Text("Location access is disabled. You can still browse or search any stop below.")
      } else if isOutsideDublin {
        Text("You're currently outside the Dublin Luas area — browse or search any of the 67 stops below.")
      }
    }
  }

  // MARK: - Favourites Section

  private var favouritesSection: some View {
    Section {
      ForEach(uniqueFavouriteRecords) { record in
        if let station = directory.station(shortCode: record.shortCode) {
          stationRow(station, mode: .favourite(station))
        }
      }
      .onDelete { indexSet in
        for index in indexSet {
          if let record = uniqueFavouriteRecords[safe: index] {
            modelContext.deleteAllFavouriteStations(shortCode: record.shortCode)
          }
        }
      }
    } header: {
      HStack {
        Text("Favourites")
        Spacer()
        Label("iCloud", systemImage: "icloud")
          .font(.caption2)
          .foregroundStyle(.secondary)
          .textCase(.none)
      }
    }
  }

  // MARK: - Recents Section

  private var recentsSection: some View {
    Section {
      ForEach(recentStations) { station in
        stationRow(station, mode: .recents(station))
      }
    } header: {
      HStack {
        Text("Recently Viewed")
        Spacer()
        Button("Clear") {
          hapticCount += 1
          recentStore.clear()
        }
        .font(.caption2.weight(.semibold))
        .foregroundStyle(LEDTheme.ledAmber)
        .textCase(.none)
      }
    }
  }

  // MARK: - Browse by Line (Route Order with Transit Rail)

  private var browseByLineSection: some View {
    Section {
      Picker("Line", selection: $selectedBrowseRoute) {
        Text("Green Line (\(directory.greenLineStations.count))").tag(Route.green)
        Text("Red Line (\(directory.redLineStations.count))").tag(Route.red)
      }
      .pickerStyle(.segmented)
      .listRowBackground(Color.clear)
      .listRowInsets(EdgeInsets(top: 4, leading: 0, bottom: 8, trailing: 0))

      ForEach(Array(browsedLineStations.enumerated()), id: \.element.id) { index, station in
        lineRailRow(
          station: station,
          isFirst: index == 0,
          isLast: index == browsedLineStations.count - 1
        )
      }
    } header: {
      Text("All Stops by Line")
    }
  }

  // MARK: - Footer / Unofficial Disclaimer

  private var aboutFooterSection: some View {
    Section {
      EmptyView()
    } footer: {
      let shortVersion = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "2.2"
      let buildNumber = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"
      VStack(alignment: .leading, spacing: 4) {
        Text("Unofficial Dublin tram departure board. Not affiliated with or endorsed by Transdev, TII, or Transport for Ireland.")
        Text("Live forecast data via public Luas RTPI feed. Track shapes via Transport for Ireland GTFS (CC BY 4.0).")
        Text("Version \(shortVersion) (\(buildNumber))")
          .padding(.top, 2)
      }
      .font(.caption2)
      .foregroundStyle(.secondary)
    }
  }

  // MARK: - Row Builders

  private func stationRow(_ station: TrainStation, mode: AppMode) -> some View {
    let isFav = favouriteShortCodes.contains(station.shortCode)
    let isCurrent = appModel.selectedStation?.shortCode == station.shortCode

    return HStack(spacing: 12) {
      Button {
        hapticCount += 1
        onSelectStation(station, mode)
      } label: {
        HStack(spacing: 12) {
          Circle()
            .fill(LEDTheme.lineColor(for: station.route))
            .frame(width: 10, height: 10)

          VStack(alignment: .leading, spacing: 2) {
            Text(station.name)
              .font(.body.weight(isCurrent ? .bold : .regular))
              .foregroundStyle(isCurrent ? LEDTheme.ledAmberBright : .white)
            HStack(spacing: 6) {
              Text(station.shortCode)
                .font(.system(size: 10, weight: .bold, design: .monospaced))
              if isInDublinArea, let loc = appModel.latestLocation {
                Text("· \(StationDistanceHelper.formattedDistance(from: loc, to: station))")
                  .font(.caption2)
              }
            }
            .foregroundStyle(.secondary)
          }
          Spacer()
        }
        .contentShape(Rectangle())
      }
      .buttonStyle(.plain)

      Button {
        hapticCount += 1
        modelContext.toggleFavouriteStation(shortCode: station.shortCode)
      } label: {
        Image(systemName: isFav ? "heart.fill" : "heart")
          .foregroundStyle(isFav ? LEDTheme.ledAmber : .secondary)
          .padding(.leading, 8)
      }
      .buttonStyle(.plain)
    }
    .listRowBackground(LEDTheme.cardSurface)
  }

  private func lineRailRow(station: TrainStation, isFirst: Bool, isLast: Bool) -> some View {
    let isFav = favouriteShortCodes.contains(station.shortCode)
    let isCurrent = appModel.selectedStation?.shortCode == station.shortCode
    let color = LEDTheme.lineColor(for: station.route)

    return HStack(spacing: 12) {
      Button {
        hapticCount += 1
        onSelectStation(station, .specific(station))
      } label: {
        HStack(spacing: 12) {
          // Vertical transit line rail graphic
          ZStack {
            VStack(spacing: 0) {
              Rectangle()
                .fill(isFirst ? Color.clear : color.opacity(0.65))
                .frame(width: 3)
              Rectangle()
                .fill(isLast ? Color.clear : color.opacity(0.65))
                .frame(width: 3)
            }
            Circle()
              .fill(isCurrent ? LEDTheme.ledAmber : color)
              .frame(width: station.isFinalStop ? 12 : 9, height: station.isFinalStop ? 12 : 9)
              .overlay(
                Circle()
                  .strokeBorder(LEDTheme.cardSurface, lineWidth: 1.5)
              )
          }
          .frame(width: 16, height: 38)

          VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 6) {
              Text(station.name)
                .font(.body.weight(isCurrent ? .bold : .regular))
                .foregroundStyle(isCurrent ? LEDTheme.ledAmberBright : .white)
              if closestDublinStation?.shortCode == station.shortCode {
                Text("NEAREST")
                  .font(.system(size: 9, weight: .bold, design: .monospaced))
                  .foregroundStyle(.black)
                  .padding(.horizontal, 5)
                  .padding(.vertical, 1)
                  .background(Capsule().fill(LEDTheme.ledAmber))
              } else if station.isFinalStop {
                Text("END")
                  .font(.system(size: 9, weight: .bold, design: .monospaced))
                  .foregroundStyle(.secondary)
                  .padding(.horizontal, 5)
                  .padding(.vertical, 1)
                  .background(Capsule().fill(Color.white.opacity(0.08)))
              }
            }
            if isInDublinArea, let loc = appModel.latestLocation {
              Text(StationDistanceHelper.formattedDistance(from: loc, to: station))
                .font(.caption2)
                .foregroundStyle(.secondary)
            }
          }

          Spacer()
        }
        .contentShape(Rectangle())
      }
      .buttonStyle(.plain)

      Button {
        hapticCount += 1
        modelContext.toggleFavouriteStation(shortCode: station.shortCode)
      } label: {
        Image(systemName: isFav ? "heart.fill" : "heart")
          .foregroundStyle(isFav ? LEDTheme.ledAmber : .secondary)
          .padding(.leading, 8)
      }
      .buttonStyle(.plain)
    }
    .listRowInsets(EdgeInsets(top: 2, leading: 16, bottom: 2, trailing: 16))
    .listRowBackground(LEDTheme.cardSurface)
  }
}
