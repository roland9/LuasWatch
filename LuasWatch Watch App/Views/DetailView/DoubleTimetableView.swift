import LuasAPI
import SwiftUI

/// A direction always has a place on the board, even when its forecast is empty.
struct DepartureGroup: Identifiable {
  let direction: Direction
  let trains: [Train]
  var id: Int { direction.rawValue }

  static func groups(for trains: TrainsByDirection, selection: Direction) -> [Self] {
    let inbound = Self(direction: .inbound, trains: trains.inbound)
    let outbound = Self(direction: .outbound, trains: trains.outbound)
    guard trains.station.allowsSwitchingDirection else {
      return [trains.inbound.isEmpty ? outbound : inbound]
    }
    switch selection {
    case .both: return [inbound, outbound]
    case .inbound: return [inbound]
    case .outbound: return [outbound]
    }
  }
}

struct DoubleTimetableView: View {
  let groups: [DepartureGroup]
  let later: Bool

  var body: some View {
    VStack(spacing: 2) {
      ForEach(groups) { group in
        if group.id != groups.first?.id { Divider() }
        SimpleTimetableView(
          trains: later ? group.trains.dropFirst() : group.trains.prefix(1),
          direction: group.direction, later: later)
      }
    }
  }
}
