//
//  StationMapScreen.swift
//  LuasWatchiOS
//

import CoreLocation
import LuasAPI
import LuasApp
import MapKit
import SwiftData
import SwiftUI

struct StationMapScreen: View {
  @EnvironmentObject private var appModel: AppModel
  @Environment(\.modelContext) private var modelContext

  @Query(sort: \FavouriteStation.dateAdded, order: .reverse)
  private var favouriteRecords: [FavouriteStation]

  @Binding var focusedStation: TrainStation?

  let fetchPreview: (TrainStation) async throws -> TrainsByDirection
  let onOpenBoard: (TrainStation) -> Void

  enum LineFilter: String, CaseIterable, Identifiable {
    case all = "All"
    case green = "Green"
    case red = "Red"

    var id: String { rawValue }
  }

  private static let dublinCenter = CLLocationCoordinate2D(latitude: 53.3100, longitude: -6.2880)
  private static let dublinSpan = MKCoordinateSpan(latitudeDelta: 0.17, longitudeDelta: 0.34)

  private let directory = TrainStations()
  private let trackSegments: [LuasTrackSegment]
  private let snappedCoordinates: [String: CLLocationCoordinate2D]

  init(
    focusedStation: Binding<TrainStation?>,
    fetchPreview: @escaping (TrainStation) async throws -> TrainsByDirection,
    onOpenBoard: @escaping (TrainStation) -> Void
  ) {
    self._focusedStation = focusedStation
    self.fetchPreview = fetchPreview
    self.onOpenBoard = onOpenBoard
    let loadedSegments = LuasRouteGeometry.loadSegments()
    self.trackSegments = loadedSegments
    self.snappedCoordinates = LuasRouteGeometry.snappedStationCoordinates(
      for: TrainStations().allStations,
      segments: loadedSegments
    )
  }

  private func mapCoordinate(for station: TrainStation) -> CLLocationCoordinate2D {
    snappedCoordinates[station.shortCode] ?? station.location.coordinate
  }

  @State private var lineFilter: LineFilter = .all
  @State private var selectedShortCode: String?
  @State private var cameraPosition: MapCameraPosition = .region(
    MKCoordinateRegion(center: dublinCenter, span: dublinSpan)
  )
  @State private var hasInitializedCamera = false
  @State private var hapticCount = 0

  private var favouriteShortCodes: Set<String> {
    Set(favouriteRecords.map(\.shortCode))
  }

  private var visibleSegments: [LuasTrackSegment] {
    switch lineFilter {
    case .all: return trackSegments
    case .red: return trackSegments.filter { $0.route == .red }
    case .green: return trackSegments.filter { $0.route == .green }
    }
  }

  private var visibleStations: [TrainStation] {
    switch lineFilter {
    case .all: return directory.allStations
    case .red: return directory.redLineStations
    case .green: return directory.greenLineStations
    }
  }

  private var selectedStation: TrainStation? {
    guard let selectedShortCode else { return nil }
    return directory.station(shortCode: selectedShortCode)
  }

  var body: some View {
    NavigationStack {
      ZStack(alignment: .top) {
        Map(position: $cameraPosition, selection: $selectedShortCode) {
          UserAnnotation()

          // Real-world Dublin Luas track geometry layered across all segments so Y-junctions
          // merge seamlessly:
          // 1. Dark outer casings
          ForEach(visibleSegments) { segment in
            MapPolyline(coordinates: segment.coordinates)
              .stroke(
                Color.black.opacity(0.84),
                style: StrokeStyle(
                  lineWidth: segment.isOneWay ? 5.4 : 8.4,
                  lineCap: .round,
                  lineJoin: .round
                )
              )
          }

          // 2. Colored route fills
          ForEach(visibleSegments) { segment in
            MapPolyline(coordinates: segment.coordinates)
              .stroke(
                LEDTheme.lineColor(for: segment.route),
                style: StrokeStyle(
                  lineWidth: segment.isOneWay ? 2.8 : 5.6,
                  lineCap: .round,
                  lineJoin: .round
                )
              )
          }

          // 3. Crisp screen-space center divider groove on two-way sections so bidirectional tracks
          // read as twin parallel rails at every zoom level, splitting into single rails on one-way loops
          ForEach(visibleSegments.filter { !$0.isOneWay }) { segment in
            MapPolyline(coordinates: segment.coordinates)
              .stroke(
                Color.black.opacity(0.84),
                style: StrokeStyle(lineWidth: 1.35, lineCap: .butt, lineJoin: .round)
              )
          }

          // Interactive station annotations across all 67 stops
          ForEach(visibleStations) { station in
            let isSelected = selectedShortCode == station.shortCode
            let isActiveOnBoard = appModel.selectedStation?.shortCode == station.shortCode
            let isFav = favouriteShortCodes.contains(station.shortCode)

            Annotation(
              station.name,
              coordinate: mapCoordinate(for: station),
              anchor: .center
            ) {
              Button {
                hapticCount += 1
                withAnimation(.spring(duration: 0.25)) {
                  selectedShortCode = station.shortCode
                }
              } label: {
                stationPin(
                  station: station,
                  isSelected: isSelected,
                  isActiveOnBoard: isActiveOnBoard,
                  isFavourite: isFav
                )
              }
              .buttonStyle(.plain)
            }
            .annotationTitles(isSelected ? .visible : .automatic)
            .tag(station.shortCode)
          }
        }
        .mapStyle(.standard(elevation: .flat, emphasis: .muted, pointsOfInterest: .including([.publicTransport])))
        .mapControls {
          MapUserLocationButton()
          MapCompass()
          MapScaleView()
        }
        .ignoresSafeArea(edges: .bottom)

        // Floating top line filter pills
        HStack(spacing: 8) {
          ForEach(LineFilter.allCases) { filter in
            filterPill(filter)
          }
          Spacer()
        }
        .padding(.horizontal, 14)
        .padding(.top, 10)
      }
      .safeAreaInset(edge: .bottom) {
        if let station = selectedStation {
          MapStationPreviewCard(
            station: station,
            userLocation: appModel.latestLocation,
            isFavourite: favouriteShortCodes.contains(station.shortCode),
            fetchPreview: fetchPreview,
            onToggleFavourite: {
              hapticCount += 1
              modelContext.toggleFavouriteStation(shortCode: station.shortCode)
            },
            onOpenBoard: {
              hapticCount += 1
              onOpenBoard(station)
            },
            onDismiss: {
              withAnimation(.easeOut(duration: 0.2)) {
                selectedShortCode = nil
              }
            }
          )
          .padding(.horizontal, 14)
          .padding(.bottom, 10)
          .transition(.move(edge: .bottom).combined(with: .opacity))
        }
      }
      .navigationTitle("Network Map")
      .navigationBarTitleDisplayMode(.inline)
      .toolbarBackground(.visible, for: .navigationBar)
      .toolbarBackground(LEDTheme.appBackground.opacity(0.9), for: .navigationBar)
      .toolbar {
        ToolbarItem(placement: .topBarTrailing) {
          Button {
            hapticCount += 1
            withAnimation {
              cameraPosition = .region(MKCoordinateRegion(center: Self.dublinCenter, span: Self.dublinSpan))
            }
          } label: {
            Image(systemName: "arrow.up.left.and.arrow.down.right")
              .foregroundStyle(LEDTheme.ledAmber)
          }
          .accessibilityLabel("Fit Dublin Luas network")
        }
      }
      .onAppear {
        configureInitialCameraIfNeeded()
        handleFocusedStationIfNeeded()
      }
      .onChange(of: focusedStation?.shortCode) { _, _ in
        handleFocusedStationIfNeeded()
      }
      .sensoryFeedback(.selection, trigger: hapticCount)
    }
  }

  // MARK: - Custom Station Pin

  private func stationPin(
    station: TrainStation,
    isSelected: Bool,
    isActiveOnBoard: Bool,
    isFavourite: Bool
  ) -> some View {
    let lineColor = LEDTheme.lineColor(for: station.route)
    let size: CGFloat = isSelected ? 24 : (isActiveOnBoard ? 18 : 13)

    return ZStack(alignment: .topTrailing) {
      ZStack {
        if isSelected {
          Circle()
            .fill(LEDTheme.ledAmber.opacity(0.32))
            .frame(width: 36, height: 36)
        }

        Circle()
          .fill(isSelected ? LEDTheme.ledAmber : lineColor)
          .frame(width: size, height: size)
          .overlay(
            Circle()
              .strokeBorder(
                isSelected ? Color.black : Color.white.opacity(0.92),
                lineWidth: isSelected ? 2.5 : 2
              )
          )
          .shadow(color: .black.opacity(0.55), radius: 3, x: 0, y: 1)

        if isSelected || station.isFinalStop {
          Circle()
            .fill(isSelected ? Color.black : Color.white)
            .frame(width: isSelected ? 6 : 4, height: isSelected ? 6 : 4)
        }
      }

      if isFavourite {
        Image(systemName: "heart.fill")
          .font(.system(size: 8, weight: .bold))
          .foregroundStyle(LEDTheme.ledAmberBright)
          .padding(2)
          .background(Circle().fill(Color.black.opacity(0.85)))
          .offset(x: 4, y: -4)
      }
    }
    .padding(6) // generous hit target
  }

  private func filterPill(_ filter: LineFilter) -> some View {
    let isActive = lineFilter == filter
    let dotColor: Color? = {
      switch filter {
      case .all: return nil
      case .red: return Color("luasRed")
      case .green: return Color("luasGreen")
      }
    }()

    return Button {
      hapticCount += 1
      withAnimation(.easeInOut(duration: 0.2)) {
        lineFilter = filter
        if let selected = selectedStation {
          if (filter == .red && selected.route != .red) || (filter == .green && selected.route != .green) {
            selectedShortCode = nil
          }
        }
      }
    } label: {
      HStack(spacing: 5) {
        if let dotColor {
          Circle()
            .fill(dotColor)
            .frame(width: 8, height: 8)
        }
        Text(filter.rawValue)
          .font(.caption.weight(.bold))
          .foregroundStyle(isActive ? .black : .white.opacity(0.9))
      }
      .padding(.horizontal, 12)
      .padding(.vertical, 8)
      .background(
        Capsule()
          .fill(isActive ? LEDTheme.ledAmber : LEDTheme.cardSurface.opacity(0.92))
          .overlay(
            Capsule()
              .strokeBorder(isActive ? LEDTheme.ledAmber : LEDTheme.cardStroke, lineWidth: 1)
          )
      )
    }
    .buttonStyle(.plain)
  }

  // MARK: - Camera Positioning

  private func configureInitialCameraIfNeeded() {
    guard !hasInitializedCamera else { return }
    hasInitializedCamera = true

    if let focused = focusedStation {
      focusCamera(on: focused)
      return
    }

    if let loc = appModel.latestLocation {
      let dublinLoc = CLLocation(latitude: Self.dublinCenter.latitude, longitude: Self.dublinCenter.longitude)
      if loc.distance(from: dublinLoc) < 25_000 {
        cameraPosition = .region(
          MKCoordinateRegion(
            center: loc.coordinate,
            span: MKCoordinateSpan(latitudeDelta: 0.035, longitudeDelta: 0.035)
          )
        )
        return
      }
    }

    if let active = appModel.selectedStation {
      cameraPosition = .region(
        MKCoordinateRegion(
          center: active.location.coordinate,
          span: MKCoordinateSpan(latitudeDelta: 0.045, longitudeDelta: 0.045)
        )
      )
    }
  }

  private func handleFocusedStationIfNeeded() {
    guard let station = focusedStation else { return }
    lineFilter = .all
    focusCamera(on: station)
    focusedStation = nil
  }

  private func focusCamera(on station: TrainStation) {
    withAnimation(.easeInOut(duration: 0.35)) {
      selectedShortCode = station.shortCode
      cameraPosition = .region(
        MKCoordinateRegion(
          center: mapCoordinate(for: station),
          span: MKCoordinateSpan(latitudeDelta: 0.025, longitudeDelta: 0.025)
        )
      )
    }
  }
}
