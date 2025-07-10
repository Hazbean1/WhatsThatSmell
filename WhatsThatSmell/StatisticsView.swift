import SwiftUI
import Foundation
import Combine

struct StatisticsView: View {
    @Binding var scentBoxes: [ScentBox]
    @Binding var players: [Player]
    var body: some View {
        VStack {
            AdminPageHeader(
                icon: "chart.bar.xaxis",
                title: "Statistics",
                description: "Game statistics and insights. View trends and performance at a glance."
            )
            VStack(alignment: .leading) {
                Text("Statistics")
                    .font(.title2.bold())
                Text("Best Guessed Scent: Box 1") // TODO: calculate dynamically
                Text("Worst Guessed Scent: Box 3")
                Text("Average Score: \(averageScore, specifier: "%.1f")")
                // Insert Swift Charts or graphs here as desired
            }
            .padding()
        }
    }
    var averageScore: Double {
        guard !players.isEmpty else { return 0 }
        return Double(players.map { $0.score }.reduce(0, +)) / Double(players.count)
    }
}
