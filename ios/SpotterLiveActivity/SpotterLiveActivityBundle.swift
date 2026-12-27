import SwiftUI
import WidgetKit

@main
struct SpotterLiveActivityBundle: WidgetBundle {
    var body: some Widget {
        WorkoutLiveActivity()
        WorkoutWidget()
        StreakWidget()
        RankWidget()
    }
}
