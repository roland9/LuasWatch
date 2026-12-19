//
//  MapStationPreviewCard.swift
//  LuasWatchiOS
//

import CoreLocation
import LuasAPI
import SwiftData
import SwiftUI

/// Floating dark LED mini-board card presented at the bottom of the Map tab when tapping a station.
struct MapStationPreviewCard: View {
  let station: TrainStation
  let userLocation: CLLocation?
  let isFavourite: Bool
  let fetchPreview: (TrainStation) async throws -> TrainsByDirection
  let onToggleFavourite: () -> Void
  let onOpenBoard: () -> Void
  let onDismiss: () -> Void

  private enum LoadState {
    case loading
    case loaded(TrainsByDirection)
    case failed(String)
  }

  @State private var loadState: LoadState = .loading

  var body: some View {
    VStack(alignment: .leading, spacing: 12) {
      // Header
      HStack(alignment: .top, spacing: 10) {
        VStack(alignment: .leading, spacing: 4) {
          HStack(spacing: 6) {
            LineBadge(route: station.route, compact: true)
            Text(station.shortCode)
              .font(.system(size: 10, weight: .bold, design: .monospaced))
              .foregroundStyle(.secondary)
            if let userLocation, StationDistanceHelper.isWithinDublinArea(userLocation) {
              Text("· \(StationDistanceHelper.formattedDistance(from: userLocation, to: station))")
                .font(.caption2.weight(.semibold))
                .foregroundStyle(.secondary)
            }
          }

          Text(station.name)
            .font(.title3.weight(.bold))
            .foregroundStyle(.white)
            .lineLimit(1)
        }

        Spacer(minLength: 4)

        Button(action: onToggleFavourite) {
          Image(systemName: isFavourite ? "heart.fill" : "heart")
            .font(.system(size: 16, weight: .semibold))
            .foregroundStyle(isFavourite ? LEDTheme.ledAmber : .white.opacity(0.75))
            .frame(width: 34, height: 34)
            .background(Circle().fill(LEDTheme.cardSurfaceElevated))
        }
        .buttonStyle(.plain)

        Button(action: onDismiss) {
          Image(systemName: "xmark")
            .font(.system(size: 12, weight: .bold))
            .foregroundStyle(.secondary)
            .frame(width: 30, height: 30)
            .background(Circle().fill(LEDTheme.cardSurfaceElevated))
        }
        .buttonStyle(.plain)
      }

      // Compact LED mini-board
      VStack(alignment: .leading, spacing: 6) {
        switch loadState {
        case .loading:
          HStack(spacing: 8) {
            ProgressView()
              .tint(LEDTheme.ledAmber)
              .scaleEffect(0.8)
            Text("FETCHING LIVE TIMES...")
              .font(.system(size: 12, weight: .semibold, design: .monospaced))
              .ledPhosphor(color: LEDTheme.ledAmberMuted, glowRadius: 1)
          }
          .frame(maxWidth: .infinity, alignment: .leading)
          .padding(.vertical, 8)

        case .failed(let message):
          Text(message.uppercased())
            .font(.system(size: 12, weight: .semibold, design: .monospaced))
            .ledPhosphor(color: LEDTheme.ledAlert, glowRadius: 2)
            .lineLimit(2)
            .padding(.vertical, 6)

        case .loaded(let trains):
          let inboundTop = Array(trains.inbound.prefix(2))
          let outboundTop = Array(trains.outbound.prefix(2))

          if inboundTop.isEmpty && outboundTop.isEmpty {
            Text("NO TRAMS FORECAST")
              .font(.system(size: 13, weight: .semibold, design: .monospaced))
              .ledPhosphor(color: LEDTheme.ledAmberMuted, glowRadius: 1)
              .padding(.vertical, 6)
          } else {
            if !inboundTop.isEmpty {
              miniDirectionBlock(title: "◀ INBOUND", trains: inboundTop)
            }
            if !inboundTop.isEmpty && !outboundTop.isEmpty {
              Rectangle()
                .fill(LEDTheme.boardDivider)
                .frame(height: 1)
            }
            if !outboundTop.isEmpty {
              miniDirectionBlock(title: "OUTBOUND ▶", trains: outboundTop)
            }
          }
        }
      }
      .padding(11)
      .background(LEDMatrixBackground(cornerRadius: 10))

      // Primary actions
      HStack(spacing: 10) {
        Button(action: onOpenBoard) {
          Label("View Full Board", systemImage: "tram.fill")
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

        if StationDistanceHelper.isWithinDublinArea(userLocation) {
          Button {
            StationDistanceHelper.openWalkingDirections(to: station)
          } label: {
            Image(systemName: "figure.walk")
              .font(.subheadline.weight(.bold))
              .foregroundStyle(.white)
              .frame(width: 44, height: 42)
              .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                  .fill(LEDTheme.cardSurfaceElevated)
                  .overlay(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                      .strokeBorder(LEDTheme.cardStroke, lineWidth: 1)
                  )
              )
          }
          .buttonStyle(.plain)
          .accessibilityLabel("Walking directions in Apple Maps")
        }
      }
    }
    .padding(14)
    .background(
      RoundedRectangle(cornerRadius: 18, style: .continuous)
        .fill(LEDTheme.cardSurface.opacity(0.96))
        .overlay(
          RoundedRectangle(cornerRadius: 18, style: .continuous)
            .strokeBorder(LEDTheme.cardStroke, lineWidth: 1)
        )
        .shadow(color: .black.opacity(0.6), radius: 18, x: 0, y: 8)
    )
    .task(id: station.shortCode) {
      loadState = .loading
      do {
        let result = try await fetchPreview(station)
        loadState = .loaded(result)
      } catch let apiError as APIError {
        switch apiError {
        case .noTrainsButMessageFromAPI(let msg):
          loadState = .failed(msg)
        case .noTrains:
          loadState = .failed("No trams forecast right now")
        case .invalidXML:
          loadState = .failed("Feed temporarily unavailable")
        }
      } catch {
        loadState = .failed("Unable to reach live feed")
      }
    }
  }

  private func miniDirectionBlock(title: String, trains: [Train]) -> some View {
    VStack(alignment: .leading, spacing: 4) {
      Text(title)
        .font(.system(size: 9, weight: .bold, design: .monospaced))
        .ledPhosphor(color: LEDTheme.ledAmberMuted, glowRadius: 1)

      ForEach(Array(trains.enumerated()), id: \.offset) { _, train in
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
  }
}
