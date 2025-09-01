import SwiftUI
import Foundation
import Combine

struct Player: Identifiable, @preconcurrency Codable, Equatable {
    let id: UUID
    var firstName: String
    var lastName: String
    var score: Int
    var timeTaken: TimeInterval?
    var correctAnswers: [String]  // You can use [UUID] or other type depending on your context
    var incorrectAnswers: [String]
    // New metadata for latest result
    var lastPlayedAt: Date?       // when this score was recorded
    var lastMode: String?         // e.g., "Party", "Stage"
    // Snapshot of setup at play time: [boxLabel: rideName]
    var lastBoxSnapshot: [String: String]?  // preserves historical mapping independent of current setup
    // Player’s actual picks at play time: [boxLabel: pickedRideName]
    var lastPickedRides: [String: String]?  // what the player chose for each box
    // NEW: Tie-breaker raw numeric answer
    var tieBreakerAnswer: Double?

    init(
        id: UUID = UUID(),
        firstName: String,
        lastName: String,
        score: Int = 0,
        timeTaken: TimeInterval? = nil,
        correctAnswers: [String] = [],
        incorrectAnswers: [String] = [],
        lastPlayedAt: Date? = nil,
        lastMode: String? = nil,
        lastBoxSnapshot: [String: String]? = nil,
        lastPickedRides: [String: String]? = nil,
        tieBreakerAnswer: Double? = nil
    ) {
        self.id = id
        self.firstName = firstName
        self.lastName = lastName
        self.score = score
        self.timeTaken = timeTaken
        self.correctAnswers = correctAnswers
        self.incorrectAnswers = incorrectAnswers
        self.lastPlayedAt = lastPlayedAt
        self.lastMode = lastMode
        self.lastBoxSnapshot = lastBoxSnapshot
        self.lastPickedRides = lastPickedRides
        self.tieBreakerAnswer = tieBreakerAnswer
    }
}

@MainActor
final class StatisticsManager: ObservableObject {
    // MARK: - Published Properties
    @Published private(set) var players: [Player] = []
    
    // MARK: - Persistence Key
    private let playersKey = "StatisticsManager.players"
    
    // MARK: - Initialization
    init() {
        loadPlayers()
    }
    
    // MARK: - Player Management
    func addPlayer(firstName: String, lastName: String) {
        let newPlayer = Player(firstName: firstName, lastName: lastName)
        players.append(newPlayer)
        savePlayers()
    }
    
    func updatePlayer(_ player: Player) {
        if let idx = players.firstIndex(where: { $0.id == player.id }) {
            players[idx] = player
            savePlayers()
        }
    }
    
    func removePlayer(_ player: Player) {
        players.removeAll(where: { $0.id == player.id })
        savePlayers()
    }
    
    // MARK: - Record Game Result
    func recordGameResult(
        for playerID: UUID,
        score: Int,
        timeTaken: TimeInterval?,
        correct: [String],
        incorrect: [String],
        mode: String,
        snapshot: [String: String]? = nil,
        picked: [String: String]? = nil,
        tieBreakerAnswer: Double? = nil
    ) {
        if let idx = players.firstIndex(where: { $0.id == playerID }) {
            players[idx].score = score
            players[idx].timeTaken = timeTaken
            players[idx].correctAnswers = correct
            players[idx].incorrectAnswers = incorrect
            players[idx].lastPlayedAt = Date()
            players[idx].lastMode = mode
            players[idx].lastBoxSnapshot = snapshot
            players[idx].lastPickedRides = picked
            players[idx].tieBreakerAnswer = tieBreakerAnswer
            savePlayers()
        }
    }
    
    // MARK: - Persistence
    private func savePlayers() {
        let encoder = JSONEncoder()
        if let playersData = try? encoder.encode(players) {
            UserDefaults.standard.set(playersData, forKey: playersKey)
        }
    }
    
    private func loadPlayers() {
        let decoder = JSONDecoder()
        if
            let playersData = UserDefaults.standard.data(forKey: playersKey),
            let decodedPlayers = try? decoder.decode([Player].self, from: playersData)
        {
            players = decodedPlayers
        }
    }
}
