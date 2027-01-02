import LuasApp
import SwiftUI

struct LuasMainScreen: View {
  @EnvironmentObject private var appModel: AppModel

  var body: some View {
    NavigationSplitView {
      SidebarView(selectedStation: $appModel.selectedStation)
        .onAppear { appModel.allowStationTabviewUpdates = false }
    } detail: {
      // The Crown scrolls departures. Both line directories are in the sidebar.
      StationView()
        .onAppear { appModel.allowStationTabviewUpdates = true }
        .onDisappear { appModel.allowStationTabviewUpdates = false }
    }
  }
}
