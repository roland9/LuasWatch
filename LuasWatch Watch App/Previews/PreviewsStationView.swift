//
//  Created by Roland Gropmair on 21/01/2024.
//  Copyright © 2024 mApps.ie. All rights reserved.
//

import LuasAPI
import LuasApp
import SwiftUI

#if DEBUG
  #Preview("St. Stephen’s Green") {
    makeTabView(WatchBoardSample.green.state)
  }

  #Preview("Leopardstown Valley") {
    makeTabView(WatchBoardSample.longName.state)
  }

  #Preview("Service disruption") {
    makeTabView(WatchBoardSample.alert.state)
  }

  #Preview("Offline") {
    makeTabView(WatchBoardSample.offline.state)
  }

  #Preview("Phibs (not fav)") {
    makeTabView(.foundDueTimes(trainsGreen))
  }

  #Preview("1/1") {
    makeTabView(.foundDueTimes(trainsRed_1_1))
  }

  #Preview("2/1") {
    makeTabView(.foundDueTimes(trainsRed_2_1))
  }

  #Preview("3/2") {
    makeTabView(.foundDueTimes(trainsRed_3_2))
  }

  #Preview("4/4") {
    makeTabView(.foundDueTimes(trainsRed_4_4))
  }

  #Preview("0/4") {
    makeTabView(.foundDueTimes(trainsRed_0_4))
  }

  #Preview("7/7") {
    makeTabView(.foundDueTimes(trainsRed_7_7))
  }

  #Preview("OneWay") {
    makeTabView(.foundDueTimes(trainsOneWayStation))
  }

  #Preview("Final") {
    makeTabView(.foundDueTimes(trainsFinalStop))
  }
#endif
