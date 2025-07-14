import SwiftUI

struct PlayersView: View {
    @ObservedObject var statisticsManager: StatisticsManager
    @State private var selectedPlayer: Player? = nil
    @State private var showEditSheet = false
    
    var body: some View {
        VStack(spacing: 16) {
            AdminPageHeader(
                icon: "person.3",
                title: "Players",
                description: "View and manage game players. Sort, edit, or review scores."
            )
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.top, 16)
            .padding(.bottom, 18)
            
            List {
                ForEach(statisticsManager.players) { player in
                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("\(player.firstName) \(player.lastName)")
                                .font(.headline)
                            if let time = player.timeTaken {
                                Text("Time: \(String(format: "%.1f", time))s")
                                    .font(.subheadline)
                                    .foregroundColor(.secondary)
                            }
                            if !player.correctAnswers.isEmpty || !player.incorrectAnswers.isEmpty {
                                HStack(spacing: 6) {
                                    if !player.correctAnswers.isEmpty {
                                        Text("Correct: \(player.correctAnswers.count)")
                                            .font(.caption2)
                                            .foregroundColor(.green)
                                    }
                                    if !player.incorrectAnswers.isEmpty {
                                        Text("Incorrect: \(player.incorrectAnswers.count)")
                                            .font(.caption2)
                                            .foregroundColor(.red)
                                    }
                                }
                            }
                        }
                        Spacer()
                        Text("Score: \(player.score)")
                            .font(.title3.bold())
                        Button(action: {
                            selectedPlayer = player
                            showEditSheet = true
                        }) {
                            Image(systemName: "pencil")
                        }
                        .buttonStyle(.plain)
                        .padding(.leading, 8)
                        Button(role: .destructive) {
                            statisticsManager.removePlayer(player)
                        } label: {
                            Image(systemName: "trash")
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .listStyle(.insetGrouped)
        }
        .sheet(isPresented: $showEditSheet) {
            if let player = selectedPlayer {
                PlayerEditSheet(player: player, onSave: { updated in
                    statisticsManager.updatePlayer(updated)
                    showEditSheet = false
                }, onCancel: {
                    showEditSheet = false
                })
            }
        }
    }
}

struct PlayerEditSheet: View {
    @State var player: Player
    var onSave: (Player) -> Void
    var onCancel: () -> Void
    
    var body: some View {
        NavigationView {
            Form {
                Section(header: Text("Player Info")) {
                    TextField("First Name", text: $player.firstName)
                    TextField("Last Name", text: $player.lastName)
                }
                Section(header: Text("Score & Time")) {
                    Stepper(value: $player.score, in: 0...1000) {
                        Text("Score: \(player.score)")
                    }
                    TextField("Time Taken (seconds)", value: $player.timeTaken, format: .number)
                        .keyboardType(.decimalPad)
                }
                Section(header: Text("Correct Answers (editable as comma list)")) {
                    TextField("Correct Answers", text: Binding(
                        get: { player.correctAnswers.joined(separator: ", ") },
                        set: { player.correctAnswers = $0.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) } }
                    ))
                }
                Section(header: Text("Incorrect Answers (editable as comma list)")) {
                    TextField("Incorrect Answers", text: Binding(
                        get: { player.incorrectAnswers.joined(separator: ", ") },
                        set: { player.incorrectAnswers = $0.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) } }
                    ))
                }
            }
            .navigationTitle("Edit Player")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { onSave(player) }
                        .disabled(player.firstName.isEmpty || player.lastName.isEmpty)
                }
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { onCancel() }
                }
            }
        }
    }
}
