import LuasAPI
import SwiftUI

struct DueView: View {
  let train: Train
  let direction: Direction
  let isNext: Bool

  private var time: String { train.dueTimeDescriptionShort }
  private var isDue: Bool { time == "Due" }
  private var spokenTime: String {
    isDue ? "Due" : "\(time) \(time == "1" ? "minute" : "minutes")"
  }

  var body: some View {
    HStack(alignment: .firstTextBaseline, spacing: 4) {
      Text(train.destinationDescription)
        .font(.system(isNext ? .body : .caption, design: .rounded, weight: isNext ? .semibold : .regular))
        .fixedSize(horizontal: false, vertical: true)
      Spacer(minLength: 0)
      Text(time)
        .font(.system(isNext ? .title3 : .body, design: .rounded, weight: .bold))
        .monospacedDigit()
        .fixedSize()
        .foregroundStyle(isDue ? .white : Color.watchAmber)
    }
    .foregroundStyle(Color.watchAmber.opacity(isNext ? 1 : 0.85))
    .accessibilityElement(children: .ignore)
    .accessibilityLabel("\(direction.description), \(train.destinationDescription), \(spokenTime)")
  }
}

extension Color {
  static let watchAmber = Color(red: 1, green: 0.77, blue: 0.18)
}
