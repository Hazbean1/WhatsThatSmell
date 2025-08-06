import SwiftUI

struct PlayersView: View {
    @ObservedObject var statisticsManager: StatisticsManager
    @State private var selectedPlayer: Player? = nil
    @State private var showEditSheet = false
    
    @State private var sortMode: SortMode = .firstName
    @State private var isEditing = false
    enum SortMode { case firstName, lastName, score, timeTaken }
    
    private var sortedPlayers: [Player] {
        switch sortMode {
        case .firstName:
            return statisticsManager.players.sorted { $0.firstName.localizedCaseInsensitiveCompare($1.firstName) == .orderedAscending }
        case .lastName:
            return statisticsManager.players.sorted { $0.lastName.localizedCaseInsensitiveCompare($1.lastName) == .orderedAscending }
        case .score:
            return statisticsManager.players.sorted { $0.score > $1.score }
        case .timeTaken:
            return statisticsManager.players.sorted { ($0.timeTaken ?? .greatestFiniteMagnitude) < ($1.timeTaken ?? .greatestFiniteMagnitude) }
        }
    }
    
    var body: some View {
        ScrollView(.vertical) {
            VStack(spacing: 16) {
                VStack(alignment: .leading, spacing: 8) {
                    AdminPageHeader(
                        icon: "person.3",
                        title: "Players",
                        description: "View and manage game players. Sort, edit, or review scores."
                    )
                    .frame(maxWidth: .infinity, alignment: .leading)
                    
                    HStack {
                        Picker("Sort by", selection: $sortMode) {
                            Text("First Name").tag(SortMode.firstName)
                            Text("Last Name").tag(SortMode.lastName)
                            Text("Score").tag(SortMode.score)
                            Text("Time").tag(SortMode.timeTaken)
                        }
                        .pickerStyle(.segmented)
                        
                        EditButton()
                            .padding(.leading)
                    }
                }
                .padding(.top, 16)
                .padding(.bottom, 18)
                .padding(.horizontal)
                
                VStack(spacing: 12) {
                    ForEach(sortedPlayers) { player in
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
                            
                            if isEditing {
                                Button(action: {
                                    statisticsManager.removePlayer(player)
                                }) {
                                    Image(systemName: "trash")
                                        .foregroundColor(.red)
                                }
                                .buttonStyle(.plain)
                                .padding(.leading, 8)
                            }
                        }
                        .padding(.horizontal)
                    }
                }
            }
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
