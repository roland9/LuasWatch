import LuasAPI
import SwiftUI

struct SimpleTimetableView: View {
  let trains: ArraySlice<Train>
  let direction: Direction
  let later: Bool

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      HStack {
        Text(direction.description)
        Spacer()
        Text("min")
      }
      .font(.system(.caption2, design: .rounded, weight: .semibold))
      .foregroundStyle(.secondary)
      .accessibilityHidden(!trains.isEmpty)

      if trains.isEmpty {
        Text("No trams").font(.caption).foregroundStyle(.secondary)
      } else {
        // Position within this direction stays stable when the minute values change.
        ForEach(trains.indices, id: \.self) { index in
          DueView(train: trains[index], direction: direction, isNext: !later && index == trains.startIndex)
        }
      }
    }
  }
}
