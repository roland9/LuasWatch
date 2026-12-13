//
//  LuasRouteGeometry.swift
//  LuasWatchiOS
//
//

import CoreLocation
import Foundation
import LuasAPI

struct LuasTrackSegment: Identifiable {
  let id: String
  let route: Route
  let coordinates: [CLLocationCoordinate2D]
  let isOneWay: Bool
}

enum LuasRouteGeometry {
  private struct RawShapesFile: Decodable {
    let source: String?
    let red: [[[Double]]]
    let green: [[[Double]]]
    let redOneWay: [[[Double]]]?
    let greenOneWay: [[[Double]]]?
  }

  /// Loads high-accuracy Dublin Luas Red & Green Line track geometry bundled from TFI GTFS shapes.txt,
  /// smoothed with distance-clamped quadratic Bezier corner fillets so curves render cleanly at street zoom.
  static func loadSegments(bundle: Bundle = .main) -> [LuasTrackSegment] {
    if let url = bundle.url(forResource: "luasTrackShapes", withExtension: "json"),
      let data = try? Data(contentsOf: url),
      let decoded = try? JSONDecoder().decode(RawShapesFile.self, from: data)
    {
      var segments: [LuasTrackSegment] = []

      func appendRaw(_ rawGroups: [[[Double]]], prefix: String, route: Route, isOneWay: Bool) {
        for (index, rawCoords) in rawGroups.enumerated() {
          let coords = rawCoords.compactMap { pair -> CLLocationCoordinate2D? in
            guard pair.count == 2 else { return nil }
            return CLLocationCoordinate2D(latitude: pair[0], longitude: pair[1])
          }
          if coords.count >= 2 {
            segments.append(
              LuasTrackSegment(
                id: "\(prefix)-\(index)",
                route: route,
                coordinates: smoothedCoordinates(coords),
                isOneWay: isOneWay
              )
            )
          }
        }
      }

      appendRaw(decoded.red, prefix: "red", route: .red, isOneWay: false)
      appendRaw(decoded.redOneWay ?? [], prefix: "red-oneway", route: .red, isOneWay: true)
      appendRaw(decoded.green, prefix: "green", route: .green, isOneWay: false)
      appendRaw(decoded.greenOneWay ?? [], prefix: "green-oneway", route: .green, isOneWay: true)

      if !segments.isEmpty {
        return segments
      }
    }

    return fallbackStationSegments()
  }

  /// Smooths polygonal track vertices using distance-clamped quadratic Bezier corner fillets.
  /// Straight sections stay laser-straight, endpoints/junctions stay pinned, and bends become
  /// tangent-continuous arcs sized to real Luas tram turning radii without overshooting streets.
  static func smoothedCoordinates(
    _ coordinates: [CLLocationCoordinate2D],
    subdivisions: Int = 8
  ) -> [CLLocationCoordinate2D] {
    guard coordinates.count >= 3, subdivisions >= 2 else { return coordinates }

    let metersPerLat = 111_320.0
    var result: [CLLocationCoordinate2D] = [coordinates[0]]
    result.reserveCapacity(coordinates.count * (subdivisions + 1))

    for i in 1 ..< (coordinates.count - 1) {
      let a = coordinates[i - 1]
      let b = coordinates[i]
      let c = coordinates[i + 1]

      let cosLat = cos(b.latitude * .pi / 180.0)
      let metersPerLon = metersPerLat * cosLat

      let abX = (a.longitude - b.longitude) * metersPerLon
      let abY = (a.latitude - b.latitude) * metersPerLat
      let cbX = (c.longitude - b.longitude) * metersPerLon
      let cbY = (c.latitude - b.latitude) * metersPerLat

      let lenAB = hypot(abX, abY)
      let lenCB = hypot(cbX, cbY)
      guard lenAB > 1.0, lenCB > 1.0 else {
        result.append(b)
        continue
      }

      // Unit vectors pointing away from vertex B toward A and C
      let uX = abX / lenAB
      let uY = abY / lenAB
      let vX = cbX / lenCB
      let vY = cbY / lenCB

      // Turn angle: 0° = straight ahead (dot = -1), 90° = right angle (dot = 0), 180° = U-turn (dot = 1)
      let dot = max(-1.0, min(1.0, uX * vX + uY * vY))
      let turnAngleRadians = acos(-dot)
      let turnDegrees = turnAngleRadians * 180.0 / .pi

      if turnDegrees < 3.0 {
        result.append(b)
        continue
      }

      // Real Luas tram turning radius: sweeping curves on gentle bends, tight ~16m fillets at 90° street corners
      let maxFilletMeters: Double
      if turnDegrees < 35.0 {
        maxFilletMeters = 42.0
      } else if turnDegrees < 75.0 {
        maxFilletMeters = 26.0
      } else {
        maxFilletMeters = 16.0
      }

      let fillet = min(maxFilletMeters, lenAB * 0.42, lenCB * 0.42)
      guard fillet >= 1.5 else {
        result.append(b)
        continue
      }

      let p1 = CLLocationCoordinate2D(
        latitude: b.latitude + (uY * fillet) / metersPerLat,
        longitude: b.longitude + (uX * fillet) / metersPerLon
      )
      let p2 = CLLocationCoordinate2D(
        latitude: b.latitude + (vY * fillet) / metersPerLat,
        longitude: b.longitude + (vX * fillet) / metersPerLon
      )

      for step in 0 ... subdivisions {
        let t = Double(step) / Double(subdivisions)
        let oneMinusT = 1.0 - t
        let w0 = oneMinusT * oneMinusT
        let w1 = 2.0 * oneMinusT * t
        let w2 = t * t
        let pt = CLLocationCoordinate2D(
          latitude: w0 * p1.latitude + w1 * b.latitude + w2 * p2.latitude,
          longitude: w0 * p1.longitude + w1 * b.longitude + w2 * p2.longitude
        )
        result.append(pt)
      }
    }

    result.append(coordinates[coordinates.count - 1])
    return result
  }

  /// Projects each station onto the nearest point on its route's smoothed track polyline
  /// so map pins sit dead-center on the track (avoiding platform-side offset when zoomed in)
  /// without distorting straight track geometry.
  static func snappedStationCoordinates(
    for stations: [TrainStation],
    segments: [LuasTrackSegment],
    maxSnapMeters: Double = 30.0
  ) -> [String: CLLocationCoordinate2D] {
    var result: [String: CLLocationCoordinate2D] = [:]
    result.reserveCapacity(stations.count)

    for station in stations {
      let origin = station.location.coordinate
      let matching = segments.filter { $0.route == station.route }
      var bestCoord = origin
      var bestDist = Double.greatestFiniteMagnitude

      for segment in matching where segment.coordinates.count >= 2 {
        for i in 0 ..< (segment.coordinates.count - 1) {
          let (projected, dist) = closestPointOnSegment(
            point: origin,
            start: segment.coordinates[i],
            end: segment.coordinates[i + 1]
          )
          if dist < bestDist {
            bestDist = dist
            bestCoord = projected
          }
        }
      }

      result[station.shortCode] = bestDist <= maxSnapMeters ? bestCoord : origin
    }

    return result
  }

  private static func closestPointOnSegment(
    point p: CLLocationCoordinate2D,
    start a: CLLocationCoordinate2D,
    end b: CLLocationCoordinate2D
  ) -> (CLLocationCoordinate2D, Double) {
    let lat0 = (a.latitude + b.latitude) / 2.0
    let cosLat = cos(lat0 * .pi / 180.0)
    let mLat = 111_320.0
    let mLon = mLat * cosLat

    let ax = a.longitude * mLon
    let ay = a.latitude * mLat
    let bx = b.longitude * mLon
    let by = b.latitude * mLat
    let px = p.longitude * mLon
    let py = p.latitude * mLat

    let dx = bx - ax
    let dy = by - ay
    let denom = dx * dx + dy * dy
    let t: Double = denom == 0 ? 0 : max(0.0, min(1.0, ((px - ax) * dx + (py - ay) * dy) / denom))

    let projLat = a.latitude + t * (b.latitude - a.latitude)
    let projLon = a.longitude + t * (b.longitude - a.longitude)
    let dist = hypot(px - (ax + t * dx), py - (ay + t * dy))
    return (CLLocationCoordinate2D(latitude: projLat, longitude: projLon), dist)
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

    let greenNorth = coords(["BRO", "CAB", "PHI", "GRA", "BRD", "DOM"])
    let greenEastLoop = coords(["DOM", "PAR", "MAR", "TRY", "DAW"])
    let greenWestLoop = coords(["DAW", "WES", "OGP", "OUP", "DOM"])
    let greenSouth = coords([
      "DAW", "STS", "HAR", "CHA", "RAN", "BEE", "COW", "MIL", "WIN", "DUN",
      "BAL", "KIL", "STI", "SAN", "CPK", "GLE", "GAL", "LEO", "BAW", "CCK",
      "LAU", "CHE", "BRI"
    ])

    return [
      LuasTrackSegment(id: "fallback-red-main", route: .red, coordinates: smoothedCoordinates(redMain), isOneWay: false),
      LuasTrackSegment(id: "fallback-red-saggart", route: .red, coordinates: smoothedCoordinates(redSaggart), isOneWay: false),
      LuasTrackSegment(id: "fallback-red-connolly", route: .red, coordinates: smoothedCoordinates(redConnolly), isOneWay: false),
      LuasTrackSegment(id: "fallback-green-north", route: .green, coordinates: smoothedCoordinates(greenNorth), isOneWay: false),
      LuasTrackSegment(id: "fallback-green-east", route: .green, coordinates: smoothedCoordinates(greenEastLoop), isOneWay: true),
      LuasTrackSegment(id: "fallback-green-west", route: .green, coordinates: smoothedCoordinates(greenWestLoop), isOneWay: true),
      LuasTrackSegment(id: "fallback-green-south", route: .green, coordinates: smoothedCoordinates(greenSouth), isOneWay: false),
    ].filter { $0.coordinates.count >= 2 }
  }
}
