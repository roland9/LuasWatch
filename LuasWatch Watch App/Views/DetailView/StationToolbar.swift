import LuasAPI
import SwiftData
import SwiftUI

struct StationToolbar: View {
  @Environment(\.modelContext) private var modelContext
  @Query private var favourites: [FavouriteStation]
  @State private var choosingDirection = false
  @Binding var direction: Direction
  let trainStation: TrainStation

  private var isFavourite: Bool {
    favourites.contains { $0.shortCode == trainStation.shortCode }
  }

  var body: some View {
    HStack(spacing: 6) {
      if trainStation.allowsSwitchingDirection {
        Button {
          choosingDirection = true
        } label: {
          HStack(spacing: 4) {
            Image(systemName: "line.3.horizontal.decrease")
            Text(direction == .both ? "Both" : direction.description)
              .font(.caption.weight(.medium))
          }
          .frame(maxWidth: .infinity, minHeight: 36)
          .background(.white.opacity(0.14), in: Capsule())
        }
        .accessibilityLabel("Direction")
        .accessibilityValue(direction.description)
        .sheet(isPresented: $choosingDirection) {
          NavigationStack {
            List(Direction.allCases, id: \.rawValue) { option in
              Button {
                direction = option
                modelContext.createOrUpdate(shortCode: trainStation.shortCode, to: option)
                choosingDirection = false
              } label: {
                HStack {
                  Text(option.description)
                  Spacer()
                  if option == direction { Image(systemName: "checkmark").foregroundStyle(Color.watchAmber) }
                }
              }
            }
            .navigationTitle("Direction")
          }
        }
      } else {
        Text(trainStation.route == .green ? "Green line" : "Red line")
          .font(.caption)
          .foregroundStyle(.secondary)
        Spacer()
      }

      Button {
        modelContext.toggleFavouriteStation(shortCode: trainStation.shortCode)
      } label: {
        Image(systemName: isFavourite ? "heart.fill" : "heart")
          .foregroundStyle(isFavourite ? Color.pink : Color.white)
          .frame(width: 36, height: 36)
          .background(.white.opacity(0.14), in: Circle())
      }
      .accessibilityLabel(isFavourite ? "Remove from favourites" : "Add to favourites")
    }
    .buttonStyle(.plain)
    .padding(.horizontal, 10)
  }
}
