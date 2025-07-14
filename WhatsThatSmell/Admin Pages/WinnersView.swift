import SwiftUI

struct WinnersView: View {
    let players: [Player]
    @State private var winners: [Player] = []
    
    var body: some View {
        ScrollView(.vertical) {
            VStack {
                VStack {
                    AdminPageHeader(
                        icon: "rosette",
                        title: "Winners",
                        description: "Review and manage the list of game winners."
                    )
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.top, 16)
                .padding(.bottom, 18)
                VStack(alignment: .leading) {
                    Text("Winners")
                        .font(.title2.bold())
                    ForEach(winners) { winner in
                        HStack {
                            Text("\(winner.firstName) \(winner.lastName)")
                            Spacer()
                            Text("\(winner.score)")
                        }
                    }
                    Button("Pick Random Winner") {
                        let topScore = players.map { $0.score }.max() ?? 0
                        let topPlayers = players.filter { $0.score == topScore }
                        let remainingPlayers = topPlayers.filter { !winners.contains($0) }
                        if let winner = remainingPlayers.randomElement() {
                            winners.append(winner)
                        }
                    }
                    .padding(.vertical)
                    Button("Clear Winners") {
                        winners.removeAll()
                    }
                    .foregroundColor(.red)
                }
                .padding()
            }
            .padding(.horizontal)
        }
    }
}
