import LuasAPI
import SwiftUI

struct StationTimesView: View {
  @Binding var direction: Direction
  let trainStation: TrainStation
  let trains: TrainsByDirection?

  @State private var showingAlert = false
  private var isGreen: Bool { trainStation.route == .green }
  private var line: String { isGreen ? "Green line" : "Red line" }

  private var alert: String? {
    guard let message = trains?.message?.trimmingCharacters(in: .whitespacesAndNewlines),
      !message.isEmpty, !message.localizedCaseInsensitiveContains("operating normally")
    else { return nil }
    return message
  }

  var body: some View {
    GeometryReader { viewport in
      ScrollView {
        VStack(alignment: .leading, spacing: 3) {
          if let trains {
            let groups = DepartureGroup.groups(for: trains, selection: direction)
            let later = groups.filter { $0.trains.count > 1 }
            VStack(alignment: .leading, spacing: 3) {
              header
              DoubleTimetableView(groups: groups, later: false)
              StationToolbar(direction: $direction, trainStation: trainStation)
                .padding(.top, 3)
            }
            // Keep the later heading below the first glance on taller watches.
            .frame(minHeight: groups.count == 2 ? viewport.size.height : nil, alignment: .top)

            if !later.isEmpty {
              Text("Later departures")
                .font(.footnote.weight(.semibold))
                .padding(.top, 10)
                .accessibilityAddTraits(.isHeader)
              DoubleTimetableView(groups: later, later: true)
            }
          } else {
            header
            TrainsViewLoading()
          }
        }
        .padding(.horizontal, 7)
        .padding(.bottom, 10)
      }
    }
    .background(alignment: .top) {
      LinearGradient(
        colors: [(isGreen ? Color.green : Color.red).opacity(0.24), .clear],
        startPoint: .top, endPoint: .bottom
      )
      .frame(height: 110)
      .ignoresSafeArea()
    }
    .id(trainStation.shortCode)
  }

  @ViewBuilder private var header: some View {
    if let alert {
      Button {
        showingAlert = true
      } label: {
        HStack {
          title
          Spacer(minLength: 0)
          Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(Color.watchAmber)
        }
      }
      .buttonStyle(.plain)
      .accessibilityLabel("\(trainStation.name), \(line), service alert")
      .sheet(isPresented: $showingAlert) {
        NavigationStack {
          ScrollView { Text(alert).padding(.horizontal) }
            .navigationTitle("Service alert")
        }
      }
    } else {
      title
    }
  }

  private var title: some View {
    HStack(spacing: 5) {
      Capsule()
        .fill(isGreen ? Color.mint : Color.red)
        .frame(width: 4)
      ViewThatFits(in: .horizontal) {
        Text(trainStation.name)
          .font(.system(.headline, design: .rounded))
          .fixedSize()
        Text(trainStation.name)
          .font(.system(.footnote, design: .rounded, weight: .bold))
          .fixedSize(horizontal: false, vertical: true)
      }
    }
    .fixedSize(horizontal: false, vertical: true)
    .accessibilityElement(children: .ignore)
    .accessibilityLabel("\(trainStation.name), \(line)")
    .accessibilityAddTraits(.isHeader)
  }
}
