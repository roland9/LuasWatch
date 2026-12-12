//
//  OnboardingStationsHeaderView.swift
//  LuasWatchiOS
//

import CoreLocation
import LuasAPI
import LuasApp
import SwiftUI

/// Onboarding hero section rendered at the top of `StationsDirectoryScreen` on first launch.
/// Dynamically reacts to async GPS resolution (including the 1–8s warm-up window) and fetches
/// an animated live 1–2 tram LED preview for the highlighted closest stop (or featured Dublin
/// stop when reviewing/browsing from outside Dublin).
struct OnboardingStationsHeaderView: View {
  let phase: OnboardingLocationPhase
  let userLocation: CLLocation?
  let directory: TrainStations
  let favouriteShortCodes: Set<String>
  let fetchPreview: (TrainStation) async throws -> TrainsByDirection
  let onSelectMode: (AppMode) -> Void
  let onSelectStation: (TrainStation, AppMode) -> Void
  let onToggleFavourite: (TrainStation) -> Void
  let onRequestLocation: () -> Void
  let onRetryLocation: () -> Void
  let onOpenMap: () -> Void

  private var popularStations: [TrainStation] {
    StationDistanceHelper.popularStations(from: directory)
  }

  private var featuredDublinStation: TrainStation? {
    directory.station(shortCode: "STS") ?? popularStations.first
  }

  var body: some View {
    Section {
      VStack(alignment: .leading, spacing: 14) {
        // Concise welcome header
        VStack(alignment: .leading, spacing: 4) {
          Text("Pick your starting Luas stop")
            .font(.headline.weight(.bold))
            .foregroundStyle(.white)
          Text("Tap a stop to open its live LED board, or tap ♡ to save your daily stops as favourites.")
            .font(.caption)
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
        }

        // Dynamic GPS-aware hero card
        Group {
          switch phase {
          case .awaitingPermission:
            awaitingPermissionCard
              .transition(.opacity.combined(with: .scale(scale: 0.98)))

          case .locating:
            locatingCard
              .transition(.opacity.combined(with: .scale(scale: 0.98)))

          case .foundInDublin(let station, let distanceMeters):
            closestDublinHeroCard(station: station, distanceMeters: distanceMeters)
              .transition(.opacity.combined(with: .move(edge: .top)))

          case .outsideDublin:
            outsideDublinHeroCard
              .transition(.opacity.combined(with: .move(edge: .top)))

          case .denied:
            fallbackHeroCard(
              headline: "Browse all 67 Dublin stops",
              detail: "Location access is off — pick a popular stop below, search any station, or explore the Dublin track map.",
              showRetryGPS: false
            )
            .transition(.opacity.combined(with: .scale(scale: 0.98)))

          case .timedOut:
            fallbackHeroCard(
              headline: "GPS is taking a moment",
              detail: "Pick a popular stop below, search all 67 stops, or retry GPS whenever you're ready.",
              showRetryGPS: true
            )
            .transition(.opacity.combined(with: .scale(scale: 0.98)))
          }
        }
        .animation(.spring(response: 0.42, dampingFraction: 0.86), value: phase)
      }
      .padding(.vertical, 4)
      .listRowInsets(EdgeInsets(top: 8, leading: 0, bottom: 8, trailing: 0))
      .listRowBackground(Color.clear)
    }
  }

  // MARK: - Phase Cards

  private var awaitingPermissionCard: some View {
    VStack(alignment: .leading, spacing: 12) {
      HStack(spacing: 10) {
        Image(systemName: "location.circle.fill")
          .font(.title2)
          .foregroundStyle(LEDTheme.ledAmber)
        VStack(alignment: .leading, spacing: 2) {
          Text("Highlight your closest stop")
            .font(.subheadline.weight(.bold))
            .foregroundStyle(.white)
          Text("Use location to automatically surface the nearest Red or Green Line platform.")
            .font(.caption)
            .foregroundStyle(.secondary)
        }
      }

      HStack(spacing: 10) {
        Button(action: onRequestLocation) {
          Text("Continue")
            .font(.subheadline.weight(.bold))
            .foregroundStyle(.black)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 10)
            .background(
              RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(LEDTheme.ledAmber)
            )
        }
        .buttonStyle(.plain)

        mapButton
      }
    }
    .padding(14)
    .background(cardBackground(highlighted: true))
  }

  private var locatingCard: some View {
    VStack(alignment: .leading, spacing: 12) {
      HStack(spacing: 12) {
        ZStack {
          Circle()
            .fill(LEDTheme.ledAmber.opacity(0.16))
            .frame(width: 40, height: 40)
          ProgressView()
            .tint(LEDTheme.ledAmber)
        }

        VStack(alignment: .leading, spacing: 3) {
          Text("Finding your closest stop...")
            .font(.subheadline.weight(.bold))
            .foregroundStyle(.white)
          Text("This can take a few seconds — or pick any stop below right now.")
            .font(.caption)
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
        }
      }

      mapButton
    }
    .padding(14)
    .background(cardBackground(highlighted: true))
  }

  private func closestDublinHeroCard(station: TrainStation, distanceMeters: CLLocationDistance) -> some View {
    let isFav = favouriteShortCodes.contains(station.shortCode)
    let distanceText = StationDistanceHelper.formattedDistance(meters: distanceMeters)
    let walkMins = StationDistanceHelper.estimatedWalkMinutes(meters: distanceMeters)

    return VStack(alignment: .leading, spacing: 12) {
      HStack(alignment: .top, spacing: 10) {
        VStack(alignment: .leading, spacing: 5) {
          HStack(spacing: 6) {
            HStack(spacing: 4) {
              Image(systemName: "location.fill")
                .font(.system(size: 9, weight: .bold))
              Text("NEAREST TO YOU")
                .font(.system(size: 10, weight: .bold, design: .monospaced))
                .tracking(0.6)
            }
            .foregroundStyle(.black)
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(Capsule().fill(LEDTheme.ledAmber))

            LineBadge(route: station.route, compact: true)
          }

          Text(station.name)
            .font(.title3.weight(.bold))
            .foregroundStyle(.white)

          HStack(spacing: 5) {
            Image(systemName: "figure.walk")
              .font(.caption2.weight(.semibold))
            if let walkMins {
              Text("\(distanceText) · ~\(walkMins) min walk")
            } else {
              Text(distanceText)
            }
          }
          .font(.caption)
          .foregroundStyle(.secondary)
        }

        Spacer(minLength: 4)

        Button {
          onToggleFavourite(station)
        } label: {
          Image(systemName: isFav ? "heart.fill" : "heart")
            .font(.system(size: 16, weight: .semibold))
            .foregroundStyle(isFav ? LEDTheme.ledAmber : .white.opacity(0.75))
            .frame(width: 36, height: 36)
            .background(Circle().fill(LEDTheme.cardSurfaceElevated))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(isFav ? "Remove from favourites" : "Add to favourites")
      }

      // Async animated live LED departure preview so the user sees the board in action
      OnboardingLiveMiniPreview(station: station, fetchPreview: fetchPreview)

      // Primary action: start in automatic Closest Stop mode
      Button {
        onSelectMode(.closest)
      } label: {
        Label("Start with Closest Stop (Auto)", systemImage: "tram.fill")
          .font(.subheadline.weight(.bold))
          .foregroundStyle(.black)
          .frame(maxWidth: .infinity)
          .padding(.vertical, 12)
          .background(
            RoundedRectangle(cornerRadius: 11, style: .continuous)
              .fill(LEDTheme.ledAmber)
          )
      }
      .buttonStyle(.plain)
      .accessibilityIdentifier("OnboardingStartClosestButton")

      // Secondary quick option: other line or map
      HStack(spacing: 10) {
        if let other = directory.closestStation(
          from: userLocation ?? station.location,
          route: station.route.other
        ) {
          Button {
            onSelectMode(.closestOtherLine)
          } label: {
            HStack(spacing: 5) {
              Circle()
                .fill(LEDTheme.lineColor(for: other.route))
                .frame(width: 7, height: 7)
              Text("\(other.name)")
                .lineLimit(1)
            }
            .font(.caption.weight(.semibold))
            .foregroundStyle(.white.opacity(0.9))
            .frame(maxWidth: .infinity)
            .padding(.vertical, 9)
            .padding(.horizontal, 10)
            .background(
              RoundedRectangle(cornerRadius: 9, style: .continuous)
                .fill(LEDTheme.cardSurfaceElevated)
                .overlay(
                  RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .strokeBorder(LEDTheme.cardStroke, lineWidth: 1)
                )
            )
          }
          .buttonStyle(.plain)
        }

        mapButton
      }
    }
    .padding(14)
    .background(cardBackground(highlighted: true))
  }

  private var outsideDublinHeroCard: some View {
    VStack(alignment: .leading, spacing: 12) {
      HStack(spacing: 6) {
        Image(systemName: "tram.fill")
          .font(.system(size: 10, weight: .bold))
          .foregroundStyle(.black)
        Text("DUBLIN TRAM NETWORK")
          .font(.system(size: 10, weight: .bold, design: .monospaced))
          .tracking(0.6)
          .foregroundStyle(.black)
      }
      .padding(.horizontal, 8)
      .padding(.vertical, 3)
      .background(Capsule().fill(LEDTheme.ledAmber))

      VStack(alignment: .leading, spacing: 3) {
        Text("You're outside the Dublin area")
          .font(.subheadline.weight(.bold))
          .foregroundStyle(.white)
        Text("Live departures are ready for all 67 stops. Start with a popular city-centre stop or explore the network map.")
          .font(.caption)
          .foregroundStyle(.secondary)
          .fixedSize(horizontal: false, vertical: true)
      }

      // Featured live Dublin stop preview so out-of-Dublin users / App Store reviewers
      // immediately see real live tram data animating
      if let featured = featuredDublinStation {
        VStack(alignment: .leading, spacing: 8) {
          HStack(spacing: 6) {
            LineBadge(route: featured.route, compact: true)
            Text(featured.name)
              .font(.subheadline.weight(.bold))
              .foregroundStyle(.white)
            Spacer()
            Text("CITY CENTRE")
              .font(.system(size: 9, weight: .bold, design: .monospaced))
              .foregroundStyle(.secondary)
          }

          OnboardingLiveMiniPreview(station: featured, fetchPreview: fetchPreview)

          Button {
            onSelectStation(featured, .specific(featured))
          } label: {
            Label("View \(featured.name)", systemImage: "tram.fill")
              .font(.subheadline.weight(.bold))
              .foregroundStyle(.black)
              .frame(maxWidth: .infinity)
              .padding(.vertical, 11)
              .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                  .fill(LEDTheme.ledAmber)
              )
          }
          .buttonStyle(.plain)
          .accessibilityIdentifier("OnboardingFeaturedStopButton")
        }
      }

      popularStopsChips(excluding: featuredDublinStation?.shortCode)

      mapButton
    }
    .padding(14)
    .background(cardBackground(highlighted: true))
  }

  private func fallbackHeroCard(headline: String, detail: String, showRetryGPS: Bool) -> some View {
    VStack(alignment: .leading, spacing: 12) {
      VStack(alignment: .leading, spacing: 3) {
        Text(headline)
          .font(.subheadline.weight(.bold))
          .foregroundStyle(.white)
        Text(detail)
          .font(.caption)
          .foregroundStyle(.secondary)
          .fixedSize(horizontal: false, vertical: true)
      }

      popularStopsChips(excluding: nil)

      HStack(spacing: 10) {
        mapButton

        if showRetryGPS {
          Button(action: onRetryLocation) {
            Label("Retry GPS", systemImage: "location.fill")
              .font(.caption.weight(.semibold))
              .foregroundStyle(LEDTheme.ledAmber)
              .frame(maxWidth: .infinity)
              .padding(.vertical, 9)
              .background(
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                  .fill(LEDTheme.ledAmber.opacity(0.14))
                  .overlay(
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                      .strokeBorder(LEDTheme.ledAmber.opacity(0.45), lineWidth: 1)
                  )
              )
          }
          .buttonStyle(.plain)
        }
      }
    }
    .padding(14)
    .background(cardBackground(highlighted: false))
  }

  // MARK: - Reusable Subcomponents

  private func popularStopsChips(excluding excludedShortCode: String?) -> some View {
    let stops = popularStations.filter { $0.shortCode != excludedShortCode }
    return VStack(alignment: .leading, spacing: 6) {
      Text("POPULAR DUBLIN STOPS")
        .font(.system(size: 10, weight: .bold, design: .monospaced))
        .tracking(0.8)
        .foregroundStyle(.secondary)

      ScrollView(.horizontal, showsIndicators: false) {
        HStack(spacing: 8) {
          ForEach(stops) { stop in
            Button {
              onSelectStation(stop, .specific(stop))
            } label: {
              HStack(spacing: 6) {
                Circle()
                  .fill(LEDTheme.lineColor(for: stop.route))
                  .frame(width: 7, height: 7)
                Text(stop.name)
                  .font(.caption.weight(.semibold))
                  .foregroundStyle(.white.opacity(0.92))
              }
              .padding(.horizontal, 11)
              .padding(.vertical, 8)
              .background(
                Capsule()
                  .fill(LEDTheme.cardSurfaceElevated)
                  .overlay(Capsule().strokeBorder(LEDTheme.cardStroke, lineWidth: 1))
              )
            }
            .buttonStyle(.plain)
          }
        }
      }
    }
  }

  private var mapButton: some View {
    Button(action: onOpenMap) {
      Label("Explore Map", systemImage: "map.fill")
        .font(.caption.weight(.semibold))
        .foregroundStyle(.white.opacity(0.9))
        .frame(maxWidth: .infinity)
        .padding(.vertical, 9)
        .padding(.horizontal, 10)
        .background(
          RoundedRectangle(cornerRadius: 9, style: .continuous)
            .fill(LEDTheme.cardSurfaceElevated)
            .overlay(
              RoundedRectangle(cornerRadius: 9, style: .continuous)
                .strokeBorder(LEDTheme.cardStroke, lineWidth: 1)
            )
        )
    }
    .buttonStyle(.plain)
  }

  private func cardBackground(highlighted: Bool) -> some View {
    RoundedRectangle(cornerRadius: 16, style: .continuous)
      .fill(LEDTheme.cardSurface)
      .overlay(
        RoundedRectangle(cornerRadius: 16, style: .continuous)
          .strokeBorder(
            highlighted ? LEDTheme.ledAmber.opacity(0.55) : LEDTheme.cardStroke,
            lineWidth: highlighted ? 1.2 : 1
          )
      )
  }
}

// MARK: - Animated Async Live Mini LED Preview

private struct OnboardingLiveMiniPreview: View {
  let station: TrainStation
  let fetchPreview: (TrainStation) async throws -> TrainsByDirection

  private enum PreviewState: Equatable {
    case loading
    case loaded([Train])
    case unavailable
  }

  @State private var state: PreviewState = .loading

  var body: some View {
    VStack(alignment: .leading, spacing: 5) {
      switch state {
      case .loading:
        HStack(spacing: 8) {
          ProgressView()
            .tint(LEDTheme.ledAmber)
            .scaleEffect(0.75)
          Text("LOADING LIVE TRAMS...")
            .font(.system(size: 11, weight: .semibold, design: .monospaced))
            .tracking(0.5)
            .ledPhosphor(color: LEDTheme.ledAmberMuted, glowRadius: 1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 4)
        .transition(.opacity)

      case .loaded(let trams):
        VStack(alignment: .leading, spacing: 5) {
          HStack(spacing: 6) {
            Circle()
              .fill(LEDTheme.ledLiveGreen)
              .frame(width: 6, height: 6)
              .shadow(color: LEDTheme.ledLiveGreen.opacity(0.8), radius: 3)
            Text("LIVE DEPARTURES")
              .font(.system(size: 9, weight: .bold, design: .monospaced))
              .tracking(0.8)
              .ledPhosphor(color: LEDTheme.ledAmberMuted, glowRadius: 1)
          }

          ForEach(Array(trams.enumerated()), id: \.offset) { _, train in
            let isDue = train.dueTime.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() == "due"
            HStack {
              Text(train.destinationDescription)
                .font(.system(size: 14, weight: .semibold, design: .monospaced))
                .lineLimit(1)
                .ledPhosphor(color: isDue ? LEDTheme.ledAmberBright : LEDTheme.ledAmber, glowRadius: 3)
              Spacer()
              Text(isDue ? "DUE" : "\(train.dueTimeDescriptionShort) min")
                .font(.system(size: 14, weight: .bold, design: .monospaced))
                .monospacedDigit()
                .ledPhosphor(color: isDue ? LEDTheme.ledAmberBright : LEDTheme.ledAmber, glowRadius: 3)
            }
          }
        }
        .transition(.opacity.combined(with: .move(edge: .top)))

      case .unavailable:
        Text("TAP BELOW TO LOAD FULL BOARD")
          .font(.system(size: 11, weight: .semibold, design: .monospaced))
          .ledPhosphor(color: LEDTheme.ledAmberMuted, glowRadius: 1)
          .frame(maxWidth: .infinity, alignment: .leading)
          .padding(.vertical, 2)
          .transition(.opacity)
      }
    }
    .padding(.horizontal, 11)
    .padding(.vertical, 9)
    .background(LEDMatrixBackground(cornerRadius: 10))
    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
    .animation(.spring(response: 0.36, dampingFraction: 0.86), value: state)
    .task(id: station.shortCode) {
      state = .loading
      do {
        let trains = try await fetchPreview(station)
        let summary = Self.pickPreviewTrams(from: trains)
        withAnimation(.spring(response: 0.36, dampingFraction: 0.86)) {
          state = summary.isEmpty ? .unavailable : .loaded(summary)
        }
      } catch {
        withAnimation(.easeInOut(duration: 0.2)) {
          state = .unavailable
        }
      }
    }
  }

  /// Picks up to 2 representative upcoming trams (1 inbound + 1 outbound on two-way stops,
  /// or up to 2 from whichever direction is available).
  private static func pickPreviewTrams(from trains: TrainsByDirection) -> [Train] {
    var result: [Train] = []
    if let firstIn = trains.inbound.first {
      result.append(firstIn)
    }
    if let firstOut = trains.outbound.first {
      result.append(firstOut)
    }
    if result.count < 2 {
      let extras = (trains.inbound.dropFirst() + trains.outbound.dropFirst())
      for tram in extras where result.count < 2 {
        result.append(tram)
      }
    }
    return result
  }
}
