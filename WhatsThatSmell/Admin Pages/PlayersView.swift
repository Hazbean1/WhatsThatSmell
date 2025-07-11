import SwiftUI

struct PlayersView: View {
    @Binding var players: [Player]
    @State private var sortKey: String = "Score"
    var body: some View {
        ScrollView(.vertical) {
            VStack {
                AdminPageHeader(
                    icon: "person.3",
                    title: "Players",
                    description: "View and manage game players. Sort, edit, or review scores."
                )
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.top, 16)
                .padding(.bottom, 18)
                VStack(alignment: .leading) {
                    HStack {
                        Text("Players")
                            .font(.title2.bold())
                        Spacer()
                        Picker("Sort by", selection: $sortKey) {
                            Text("First Name").tag("First Name")
                            Text("Last Name").tag("Last Name")
                            Text("Score").tag("Score")
                        }
                        .pickerStyle(.segmented)
                    }
                    List(sortedPlayers) { player in
                        HStack {
                            Text("\(player.firstName) \(player.lastName)")
                            Spacer()
                            Text("\(player.score)")
                        }
                    }
                }
                .padding()
            }
            .padding(.horizontal)
        }
    }
    var sortedPlayers: [Player] {
        switch sortKey {
        case "First Name":
            return players.sorted { $0.firstName < $1.firstName }
        case "Last Name":
            return players.sorted { $0.lastName < $1.lastName }
        case "Score":
            return players.sorted { $0.score > $1.score }
        default: return players
        }
    }
}
