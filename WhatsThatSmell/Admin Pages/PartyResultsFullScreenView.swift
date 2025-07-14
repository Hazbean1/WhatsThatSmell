import SwiftUI

struct PartyResultsFullScreenView: View {
    let score: Int
    let total: Int
    let timeTaken: TimeInterval?
    let boxResults: [(ScentBox, RideLogo?, Bool)]
    let onFinish: () -> Void
    let recordStats: () -> Void
    let mode: String
    
    @EnvironmentObject var statisticsManager: StatisticsManager
    @EnvironmentObject var gameManager: GameManager
    
    @State private var showConfetti = false
    @State private var showStinkClouds = false
    
    var body: some View {
        ZStack {
            Color(.systemBackground)
                .ignoresSafeArea()
            VStack(spacing: 24) {
                if mode == "Party" {
                    Text("Party Mode Results")
                        .font(.largeTitle.bold())
                        .padding(.top)
                    Text("You scored \(score) out of \(total)")
                        .font(.title2)
                        .padding(.bottom, 8)
                    if let timeTaken {
                        Text(String(format: "Time: %.1f seconds", timeTaken))
                            .font(.headline)
                    }
                    resultIcon
                        .padding(.vertical, 12)
                    resultsSummary
                    Spacer()
                } else {
                    Spacer()
                    Text("Thanks for playing \(gameManager.firstName)")
                        .font(.largeTitle.bold())
                    Spacer()
                }
                Button(action: {
                    // Fixes EnvironmentObject and method error:
                    // Replace statisticsManager.recordResult with logic to find or add player and record game result
                    let correctIDs = boxResults.filter { $0.2 == true }.map { $0.0.label }
                    let incorrectIDs = boxResults.filter { $0.2 == false }.map { $0.0.label }
                    
                    if let player = statisticsManager.players.first(where: { $0.firstName == gameManager.firstName && $0.lastName == gameManager.lastName }) {
                        statisticsManager.recordGameResult(for: player.id, score: score, timeTaken: timeTaken, correct: correctIDs, incorrect: incorrectIDs)
                    } else {
                        statisticsManager.addPlayer(firstName: gameManager.firstName, lastName: gameManager.lastName)
                        if let player = statisticsManager.players.first(where: { $0.firstName == gameManager.firstName && $0.lastName == gameManager.lastName }) {
                            statisticsManager.recordGameResult(for: player.id, score: score, timeTaken: timeTaken, correct: correctIDs, incorrect: incorrectIDs)
                        }
                    }
                    
                    gameManager.currentView = .home
                    onFinish()
                }) {
                    Text("Finish and Return Home")
                        .font(.title3.bold())
                        .padding()
                        .frame(maxWidth: .infinity)
                        .background(Color.accentColor)
                        .foregroundColor(.white)
                        .cornerRadius(16)
                }
                .padding(.bottom, 32)
            }
            .frame(maxWidth: 480)
            .padding()
            .onAppear {
                // Decide which effect to show
                if mode == "Party" {
                    if Double(score) / Double(total) >= 0.7 {
                        showConfetti = true
                        showStinkClouds = false
                    } else {
                        showConfetti = false
                        showStinkClouds = true
                    }
                } else {
                    showConfetti = false
                    showStinkClouds = false
                }
                // Immediately record stats
                recordStats()
            }
            .animation(.easeInOut, value: showConfetti)
            .animation(.easeInOut, value: showStinkClouds)
            // Confetti or stink overlay:
            if showConfetti {
                ConfettiView()
                    .transition(.opacity)
            }
            if showStinkClouds {
                StinkCloudsView()
                    .transition(.opacity)
            }
        }
    }
    
    @ViewBuilder
    private var resultIcon: some View {
        if showConfetti {
            Image(systemName: "sparkles")
                .font(.system(size: 70))
                .foregroundColor(.yellow)
        } else {
            Image(systemName: "cloud")
                .font(.system(size: 70))
                .foregroundColor(.gray)
        }
    }
    
    private var resultsSummary: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(boxResults.indices, id: \.self) { idx in
                let (box, ride, isCorrect) = boxResults[idx]
                HStack {
                    Text(box.label)
                        .font(.headline)
                    Spacer()
                    if isCorrect {
                        Image(systemName: "checkmark.circle.fill").foregroundColor(.green)
                    } else {
                        Image(systemName: "xmark.circle.fill").foregroundColor(.red)
                    }
                    if let ride {
                        Text(ride.name).font(.subheadline)
                    }
                }
            }
        }
        .padding(.vertical)
    }
}

// Simple confetti placeholder
struct ConfettiView: View {
    var body: some View {
        GeometryReader { geo in
            ForEach(0..<30) { i in
                Circle()
                    .fill(Color(hue: Double(i)/30.0, saturation: 0.85, brightness: 1.0))
                    .frame(width: 10, height: 10)
                    .position(x: CGFloat.random(in: 0...geo.size.width), y: CGFloat.random(in: 0...geo.size.height))
                    .opacity(0.7)
            }
        }.ignoresSafeArea()
    }
}

// Simple stink clouds placeholder
struct StinkCloudsView: View {
    var body: some View {
        GeometryReader { geo in
            ForEach(0..<7) { i in
                Ellipse()
                    .fill(Color.green.opacity(0.18))
                    .frame(width: CGFloat.random(in: 85...160), height: CGFloat.random(in: 35...70))
                    .position(x: CGFloat.random(in: 0...geo.size.width), y: CGFloat.random(in: geo.size.height*0.6...geo.size.height))
                    .blur(radius: 16)
            }
        }.ignoresSafeArea()
    }
}

#Preview {
    Group {
        PartyResultsFullScreenView(score: 2, total: 5, timeTaken: 55, boxResults: [], onFinish: {}, recordStats: {}, mode: "Party")
            .environmentObject(StatisticsManager())
            .environmentObject(GameManager())
        PartyResultsFullScreenView(score: 2, total: 5, timeTaken: 55, boxResults: [], onFinish: {}, recordStats: {}, mode: "Stage")
            .environmentObject(StatisticsManager())
            .environmentObject(GameManager())
    }
}
