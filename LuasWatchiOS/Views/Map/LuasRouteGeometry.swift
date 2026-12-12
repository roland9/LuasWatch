//
//  LuasRouteGeometry.swift
//  LuasWatchiOS
//

import CoreLocation
import Foundation
import LuasAPI

struct LuasTrackSegment: Identifiable {
  let id: String
  let route: Route
  let coordinates: [CLLocationCoordinate2D]
}

enum LuasRouteGeometry {
  private struct RawShapesFile: Decodable {
    let source: String?
    let red: [[[Double]]]
    let green: [[[Double]]]
  }

  /// Loads high-accuracy Dublin Luas Red & Green Line track geometry bundled from TFI GTFS shapes.txt,
  /// falling back to station-ordered polylines if the resource cannot be read.
  static func loadSegments(bundle: Bundle = .main) -> [LuasTrackSegment] {
    if let url = bundle.url(forResource: "luasTrackShapes", withExtension: "json"),
      let data = try? Data(contentsOf: url),
      let decoded = try? JSONDecoder().decode(RawShapesFile.self, from: data)
    {
      var segments: [LuasTrackSegment] = []
      for (index, rawCoords) in decoded.red.enumerated() {
        let coords = rawCoords.compactMap { pair -> CLLocationCoordinate2D? in
          guard pair.count == 2 else { return nil }
          return CLLocationCoordinate2D(latitude: pair[0], longitude: pair[1])
        }
        if coords.count >= 2 {
          segments.append(LuasTrackSegment(id: "red-\(index)", route: .red, coordinates: coords))
        }
      }
      for (index, rawCoords) in decoded.green.enumerated() {
        let coords = rawCoords.compactMap { pair -> CLLocationCoordinate2D? in
          guard pair.count == 2 else { return nil }
          return CLLocationCoordinate2D(latitude: pair[0], longitude: pair[1])
        }
        if coords.count >= 2 {
          segments.append(LuasTrackSegment(id: "green-\(index)", route: .green, coordinates: coords))
        }
      }
      if !segments.isEmpty {
        return segments
      }
    }

    return fallbackStationSegments()
  }

  /// Deterministic fallback connecting stations in route order if bundled JSON is unavailable.
  static func fallbackStationSegments(directory: TrainStations = TrainStations()) -> [LuasTrackSegment] {
    func coords(_ codes: [String]) -> [CLLocationCoordinate2D] {
      codes.compactMap { directory.station(shortCode: $0)?.location.coordinate }
    }

    let redMain = coords([
      "TAL", "HOS", "COO", "BEL", "KIN", "RED", "KYL", "BLU", "BLA", "DRI",
      "GOL", "SUI", "RIA", "FAT", "JAM", "HEU", "MUS", "SMI", "FOU", "JER",
      "ABB", "BUS", "GDK", "MYS", "SDK", "TPT"
    ])
    let redSaggart = coords(["SAG", "FOR", "CIT", "CVN", "FET", "BEL"])
    let redConnolly = coords(["BUS", "CON"])

    let greenMain = coords([
      "BRO", "CAB", "PHI", "GRA", "BRD", "DOM", "PAR", "MAR", "TRY", "DAW",
      "STS", "HAR", "CHA", "RAN", "BEE", "COW", "MIL", "WIN", "DUN", "BAL",
      "KIL", "STI", "SAN", "CPK", "GLE", "GAL", "LEO", "BAW", "CCK", "LAU",
      "CHE", "BRI"
    ])
    let greenLoop = coords(["DAW", "WES", "OGP", "OUP", "DOM"])

    return [
      LuasTrackSegment(id: "fallback-red-main", route: .red, coordinates: redMain),
      LuasTrackSegment(id: "fallback-red-saggart", route: .red, coordinates: redSaggart),
      LuasTrackSegment(id: "fallback-red-connolly", route: .red, coordinates: redConnolly),
      LuasTrackSegment(id: "fallback-green-main", route: .green, coordinates: greenMain),
      LuasTrackSegment(id: "fallback-green-loop", route: .green, coordinates: greenLoop),
    ].filter { $0.coordinates.count >= 2 }
  }
}
