import SwiftUI

struct StatisticsView: View {
    @ObservedObject var statisticsManager: StatisticsManager

    var body: some View {
        ScrollView(.vertical) {
            VStack(alignment: .leading) {
                AdminPageHeader(icon: "chart.bar.xaxis",
                                title: "Statistics",
                                description: "Game statistics and player insights.")
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.bottom, 18)

                Text("Number of players: \(statisticsManager.players.count)")
                Text("Highest Score: \(statisticsManager.players.map { $0.score }.max() ?? 0)")
                if let fastest = statisticsManager.players.min(by: { ($0.timeTaken ?? .greatestFiniteMagnitude) < ($1.timeTaken ?? .greatestFiniteMagnitude) }), let time = fastest.timeTaken {
                    Text("Fastest Time: \(String(format: "%.1f", time))s by \(fastest.firstName) \(fastest.lastName)")
                }
                if let topCorrect = statisticsManager.players.max(by: { $0.correctAnswers.count < $1.correctAnswers.count }) {
                    Text("Most Correct Answers: \(topCorrect.correctAnswers.count) by \(topCorrect.firstName) \(topCorrect.lastName)")
                }
                if let topIncorrect = statisticsManager.players.max(by: { $0.incorrectAnswers.count < $1.incorrectAnswers.count }) {
                    Text("Most Incorrect Answers: \(topIncorrect.incorrectAnswers.count) by \(topIncorrect.firstName) \(topIncorrect.lastName)")
                }
                // Insert Swift Charts or graphs here as desired
            }
            .padding()
        }
    }
}
