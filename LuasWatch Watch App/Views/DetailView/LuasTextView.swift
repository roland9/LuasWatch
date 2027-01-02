import LuasApp
import SwiftUI

struct LuasTextView: View {
  let text: String
  var stationName: String?

  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 8) {
        if let stationName {
          Text(stationName)
            .font(.system(.headline, design: .rounded))
            .accessibilityAddTraits(.isHeader)
        }
        if text == LuasStrings.errorNoInternet {
          Label("Offline", systemImage: "wifi.slash")
            .font(.headline)
            .foregroundStyle(Color.watchAmber)
          Text("Check your connection. Departures refresh automatically.")
            .font(.caption)
        } else {
          Text(text)
            .font(.body)
            .foregroundStyle(Color.watchAmber)
        }
      }
      .fixedSize(horizontal: false, vertical: true)
      .frame(maxWidth: .infinity, alignment: .leading)
      .padding(.horizontal, 7)
    }
  }
}
