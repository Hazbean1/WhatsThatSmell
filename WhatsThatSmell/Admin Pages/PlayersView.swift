import SwiftUI

struct PlayersView: View {
    @ObservedObject var statisticsManager: StatisticsManager

    @State private var selectedPlayer: Player? = nil
    @State private var showEditSheet = false
    @State private var sortMode: SortMode = .firstName
    @State private var isEditing = false
    @State private var searchText: String = ""
    @State private var selection = Set<UUID>()

    // Sheet detent selection to start large
    @State private var playerEditDetent: PresentationDetent = .large

    enum SortMode: String, CaseIterable, Identifiable { case firstName, lastName, score, timeTaken; var id: String { rawValue } }

    private var filteredPlayers: [Player] {
        guard !searchText.isEmpty else { return statisticsManager.players }
        return statisticsManager.players.filter { p in
            p.firstName.localizedCaseInsensitiveContains(searchText) ||
            p.lastName.localizedCaseInsensitiveContains(searchText)
        }
    }

    private var sortedPlayers: [Player] {
        switch sortMode {
        case .firstName:
            return filteredPlayers.sorted { $0.firstName.localizedCaseInsensitiveCompare($1.firstName) == .orderedAscending }
        case .lastName:
            return filteredPlayers.sorted { $0.lastName.localizedCaseInsensitiveCompare($1.lastName) == .orderedAscending }
        case .score:
            return filteredPlayers.sorted { $0.score > $1.score }
        case .timeTaken:
            return filteredPlayers.sorted { ($0.timeTaken ?? .greatestFiniteMagnitude) < ($1.timeTaken ?? .greatestFiniteMagnitude) }
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            AdminPageHeader(
                icon: "person.3",
                title: "Players",
                description: "View and manage game players. Sort, edit, or review scores."
            ) {
                Menu {
                    Picker("Sort by", selection: $sortMode) {
                        ForEach(SortMode.allCases) { mode in
                            Text(modeTitle(mode)).tag(mode)
                        }
                    }
                    .pickerStyle(.inline)
                    Section {
                        Button("Delete Selected", role: .destructive) {
                            deleteSelection()
                        }
                        .disabled(selection.isEmpty)
                    }
                } label: {
                    Label("Options", systemImage: "ellipsis.circle")
                }
                .buttonStyle(.bordered)
                .padding(.trailing, 12)
                .padding(.top, 8)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.bottom, 18)

            List(selection: $selection) {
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
                        Button {
                            selectedPlayer = player
                            playerEditDetent = .large
                            showEditSheet = true
                        } label: {
                            Image(systemName: "pencil")
                        }
                        .buttonStyle(.plain)
                        .padding(.leading, 8)
                    }
                    .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                        Button(role: .destructive) {
                            statisticsManager.removePlayer(player)
                        } label: {
                            Label("Delete", systemImage: "trash")
                        }
                    }
                }
                .onDelete { idx in
                    let ids = idx.map { sortedPlayers[$0].id }
                    for id in ids {
                        if let p = statisticsManager.players.first(where: { $0.id == id }) {
                            statisticsManager.removePlayer(p)
                        }
                    }
                }
            }
            .environment(\.editMode, .constant(isEditing ? .active : .inactive))
            .searchable(text: $searchText, placement: .navigationBarDrawer(displayMode: .automatic))
            .toolbar {
                ToolbarItemGroup(placement: .bottomBar) {
                    Button {
                        isEditing.toggle()
                    } label: {
                        Label(isEditing ? "Done" : "Select", systemImage: isEditing ? "checkmark.circle" : "checkmark.circle.badge.plus")
                    }
                    Spacer()
                    Button {
                        deleteSelection()
                    } label: {
                        Label("Delete Selected", systemImage: "trash")
                    }
                    .disabled(selection.isEmpty)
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
                .presentationDetents([.medium, .large], selection: $playerEditDetent)
                .presentationCornerRadius(24)
                .presentationBackground(.thinMaterial)
                .presentationDragIndicator(.visible)
                .onAppear { playerEditDetent = .large }
            }
        }
    }

    private func deleteSelection() {
        let ids = selection
        selection.removeAll()
        for id in ids {
            if let p = statisticsManager.players.first(where: { $0.id == id }) {
                statisticsManager.removePlayer(p)
            }
        }
    }

    private func modeTitle(_ mode: SortMode) -> String {
        switch mode {
        case .firstName: return "First Name"
        case .lastName: return "Last Name"
        case .score: return "Score"
        case .timeTaken: return "Time"
        }
    }
}

struct PlayerEditSheet: View {
    @State var player: Player
    var onSave: (Player) -> Void
    var onCancel: () -> Void

    var body: some View {
        NavigationStack {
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
                Section(header: Text("Correct Answers (comma separated)")) {
                    TextField("Correct Answers", text: Binding(
                        get: { player.correctAnswers.joined(separator: ", ") },
                        set: { player.correctAnswers = $0.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) } }
                    ))
                }
                Section(header: Text("Incorrect Answers (comma separated)")) {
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
