import SwiftUI
import Foundation
import Combine

struct StatisticsView: View {
    @Binding var scentBoxes: [ScentBox]
    @ObservedObject var statisticsManager: StatisticsManager
    var body: some View {
        ScrollView(.vertical) {
            VStack {
                VStack {
                    AdminPageHeader(
                        icon: "chart.bar.xaxis",
                        title: "Statistics",
                        description: "Game statistics and insights. View trends and performance at a glance."
                    )
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.top, 16)
                .padding(.bottom, 18)
                VStack(alignment: .leading) {
                    Text("Statistics")
                        .font(.title2.bold())
                    Text("Number of players: \(statisticsManager.players.count)")
                    Text("Best Guessed Scent: Box 1") // TODO: calculate dynamically
                    Text("Worst Guessed Scent: Box 3")
                    Text("Average Score: \(averageScore, specifier: "%.1f")")
                    // Insert Swift Charts or graphs here as desired
                }
                .padding()
            }
            .padding(.horizontal)
        }
    }
    var averageScore: Double {
        let players = statisticsManager.players
        guard !players.isEmpty else { return 0 }
        return Double(players.map { $0.highScore }.reduce(0, +)) / Double(players.count)
    }
}
