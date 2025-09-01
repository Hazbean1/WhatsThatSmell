// Uses the Player model from StatisticsManager.swift
import Foundation
import Combine
import UIKit
import SwiftUI

struct RideLogo: Identifiable, @preconcurrency Codable, Equatable, Hashable {
    let id: UUID
    var imageName: String
    var customImageData: Data? = nil
    var name: String
    var showName: Bool
    var backgroundColor: CodableColor
    
    // Added for persistence to mark if custom image data is stored on disk
    var customImageStored: Bool? = nil
    
    static func defaultRideLogos() -> [RideLogo] {
        return [
            RideLogo(id: UUID(), imageName: "altonmanor-logo", name: "The Curse at Alton Manor", showName: false, backgroundColor: CodableColor(UIColor.purple)),
            RideLogo(id: UUID(), imageName: "gangsta-logo", name: "Gangsta Granny", showName: false, backgroundColor: CodableColor(UIColor.yellow)),
            RideLogo(id: UUID(), imageName: "hex-logo", name: "Hex", showName: false, backgroundColor: CodableColor(UIColor.green)),
            RideLogo(id: UUID(), imageName: "splash-logo", name: "Splash Landings Hotel", showName: false, backgroundColor: CodableColor(UIColor.orange)),
            RideLogo(id: UUID(), imageName: "wickerman-logo", name: "Wicker Man", showName: false, backgroundColor: CodableColor(UIColor.red))
        ]
    }
}

struct ScentBox: Identifiable, @preconcurrency Codable, Equatable {
    let id: UUID
    var label: String
    /// The UUID of the correct ride logo for this box (from rideLogos array).
    var correctRideID: UUID?
}

struct GameSetup: @preconcurrency Codable {
    var scentBoxes: [ScentBox]
    var rideLogos: [RideLogo]
    var timerEnabled: Bool
    var timerDuration: Double
    var gameMode: String = "Stage"
    // Tie-breaker configuration
    var tieBreakerEnabled: Bool
    var tieBreakerQuestion: String
    var tieBreakerCorrectAnswer: Double?
    
    nonisolated enum CodingKeys: String, CodingKey {
        case scentBoxes
        case rideLogos
        case timerEnabled
        case timerDuration
        case gameMode
        case tieBreakerEnabled
        case tieBreakerQuestion
        case tieBreakerCorrectAnswer
    }
    
    init(
        scentBoxes: [ScentBox],
        rideLogos: [RideLogo],
        timerEnabled: Bool = true,
        timerDuration: Double = 60,
        gameMode: String = "Stage",
        tieBreakerEnabled: Bool = false,
        tieBreakerQuestion: String = "Enter the tie-breaker answer:",
        tieBreakerCorrectAnswer: Double? = nil
    ) {
        self.scentBoxes = scentBoxes
        self.rideLogos = rideLogos
        self.timerEnabled = timerEnabled
        self.timerDuration = timerDuration
        self.gameMode = gameMode
        self.tieBreakerEnabled = tieBreakerEnabled
        self.tieBreakerQuestion = tieBreakerQuestion
        self.tieBreakerCorrectAnswer = tieBreakerCorrectAnswer
    }
    
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        scentBoxes = try container.decode([ScentBox].self, forKey: .scentBoxes)
        rideLogos = try container.decode([RideLogo].self, forKey: .rideLogos)
        timerEnabled = (try? container.decode(Bool.self, forKey: .timerEnabled)) ?? true
        timerDuration = (try? container.decode(Double.self, forKey: .timerDuration)) ?? 60
        gameMode = (try? container.decode(String.self, forKey: .gameMode)) ?? "Stage"
        tieBreakerEnabled = (try? container.decode(Bool.self, forKey: .tieBreakerEnabled)) ?? false
        tieBreakerQuestion = (try? container.decode(String.self, forKey: .tieBreakerQuestion)) ?? "Enter the tie-breaker answer:"
        tieBreakerCorrectAnswer = try? container.decode(Double?.self, forKey: .tieBreakerCorrectAnswer)
    }
    
    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(scentBoxes, forKey: .scentBoxes)
        try container.encode(rideLogos, forKey: .rideLogos)
        try container.encode(timerEnabled, forKey: .timerEnabled)
        try container.encode(timerDuration, forKey: .timerDuration)
        try container.encode(gameMode, forKey: .gameMode)
        try container.encode(tieBreakerEnabled, forKey: .tieBreakerEnabled)
        try container.encode(tieBreakerQuestion, forKey: .tieBreakerQuestion)
        try container.encode(tieBreakerCorrectAnswer, forKey: .tieBreakerCorrectAnswer)
    }
}

struct CodableColor: @preconcurrency Codable, Equatable, Hashable {
    var red: Double
    var green: Double
    var blue: Double
    var opacity: Double
    
    init(_ color: UIColor) {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        color.getRed(&r, green: &g, blue: &b, alpha: &a)
        red = Double(r)
        green = Double(g)
        blue = Double(b)
        opacity = Double(a)
    }
    
    var color: UIColor {
        UIColor(red: CGFloat(red), green: CGFloat(green), blue: CGFloat(blue), alpha: CGFloat(opacity))
    }
}

// SwiftUI bridging helpers for CodableColor and RideLogo expected by UI code.
extension CodableColor {
    init(_ color: Color) {
        // Convert via UIColor to keep a single storage path
        self.init(UIColor(color))
    }
    var swiftUIColor: Color {
        Color(self.color)
    }
}

extension RideLogo {
    // Produce a SwiftUI.Image from either custom data or a bundled asset name.
    var displayedImage: Image {
        if let data = customImageData, let ui = UIImage(data: data) {
            return Image(uiImage: ui)
        }
        if !imageName.isEmpty, let ui = UIImage(named: imageName) {
            return Image(uiImage: ui)
        }
        // Fallback
        return Image(systemName: "photo")
    }
}

enum Branding: String, CaseIterable, Codable, Equatable {
    case attractionSource = "Attraction Source"
    case towerstimes = "TowersTimes"
}

enum CurrentView: String, Codable {
    case home
    case admin
    case gamePlay
}

class GameManager: ObservableObject {
    
    @Published var currentView: CurrentView = .home
    @Published var branding: Branding = .attractionSource
    @Published var scentBoxes: [ScentBox] = []
    @Published var rideLogos: [RideLogo] = []
    @Published var firstName: String = ""
    @Published var lastName: String = ""
    @Published var lastSaveDate: Date?
    
    @Published var timerEnabled: Bool = true
    @Published var timerDuration: Double = 60
    @Published var gameMode: String = "Stage"
    
    // Tie-breaker configuration
    @Published var tieBreakerEnabled: Bool = false
    @Published var tieBreakerQuestion: String = "Enter the tie-breaker answer:"
    @Published var tieBreakerCorrectAnswer: Double? = nil
    
    private var cancellables = Set<AnyCancellable>()
    
    init() {
        loadGameSetup()
        
        var addedBoxes = false
        if scentBoxes.count < 4 {
            let labels = ["Box One", "Box Two", "Box Three", "Box Four"]
            for i in scentBoxes.count..<4 {
                scentBoxes.append(ScentBox(id: UUID(), label: labels[i], correctRideID: nil))
            }
            addedBoxes = true
        }
        if rideLogos.isEmpty {
            rideLogos = RideLogo.defaultRideLogos()
        }
        if addedBoxes {
            saveGameSetup()
        }
        setupObservers()
    }
    
    private func setupObservers() {
        $scentBoxes
            .dropFirst()
            .sink { [weak self] (_: [ScentBox]) in
                self?.saveGameSetup()
            }
            .store(in: &cancellables)
        
        $rideLogos
            .dropFirst()
            .sink { [weak self] (_: [RideLogo]) in
                self?.saveGameSetup()
            }
            .store(in: &cancellables)
        
        $timerEnabled.dropFirst().sink { [weak self] _ in self?.saveGameSetup() }.store(in: &cancellables)
        $timerDuration.dropFirst().sink { [weak self] _ in self?.saveGameSetup() }.store(in: &cancellables)
        $gameMode.dropFirst().sink { [weak self] _ in self?.saveGameSetup() }.store(in: &cancellables)
        $tieBreakerEnabled.dropFirst().sink { [weak self] _ in self?.saveGameSetup() }.store(in: &cancellables)
        $tieBreakerQuestion.dropFirst().sink { [weak self] _ in self?.saveGameSetup() }.store(in: &cancellables)
        $tieBreakerCorrectAnswer.dropFirst().sink { [weak self] _ in self?.saveGameSetup() }.store(in: &cancellables)
    }
    
    // MARK: - Custom Image Persistence Helpers
    
    private func customImageURL(for logoID: UUID) -> URL {
        let dir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
        return dir.appendingPathComponent("rideLogo-\(logoID.uuidString).img")
    }
    
    private func saveCustomImage(_ data: Data, for logoID: UUID) {
        let url = customImageURL(for: logoID)
        try? data.write(to: url, options: .atomic)
    }
    
    func loadCustomImage(for logoID: UUID) -> Data? {
        let url = customImageURL(for: logoID)
        return try? Data(contentsOf: url)
    }
    
    private func deleteCustomImage(for logoID: UUID) {
        let url = customImageURL(for: logoID)
        try? FileManager.default.removeItem(at: url)
    }
    
    private func preparedLogosForSaving(_ rideLogos: [RideLogo]) -> [RideLogo] {
        var logosToSave: [RideLogo] = []
        for logo in rideLogos {
            var mutableLogo = logo
            if let customData = logo.customImageData {
                saveCustomImage(customData, for: logo.id)
                mutableLogo.customImageStored = true
                mutableLogo.customImageData = nil
            } else {
                if logo.customImageStored == true {
                    mutableLogo.customImageStored = true
                } else {
                    mutableLogo.customImageStored = false
                    deleteCustomImage(for: logo.id)
                }
            }
            logosToSave.append(mutableLogo)
        }
        return logosToSave
    }
    
    private func encodeGameSetup(_ setup: GameSetup) -> Data? {
        do {
            let data = try JSONEncoder().encode(setup)
            return data
        } catch {
            print("Failed to encode game setup: \(error)")
            return nil
        }
    }
    
    private func loadedRideLogos(from setup: GameSetup) -> [RideLogo] {
        var loadedRideLogos: [RideLogo] = []
        for var logo in setup.rideLogos {
            if logo.customImageStored == true {
                if let imageData = loadCustomImage(for: logo.id) {
                    logo.customImageData = imageData
                } else {
                    logo.customImageStored = false
                }
            } else {
                logo.customImageData = nil
            }
            loadedRideLogos.append(logo)
        }
        return loadedRideLogos
    }
    
    // MARK: - Save / Load Game Setup
    
    func saveGameSetup() {
        let logosToSave = preparedLogosForSaving(rideLogos)
        let setup = GameSetup(
            scentBoxes: scentBoxes,
            rideLogos: logosToSave,
            timerEnabled: timerEnabled,
            timerDuration: timerDuration,
            gameMode: gameMode,
            tieBreakerEnabled: tieBreakerEnabled,
            tieBreakerQuestion: tieBreakerQuestion,
            tieBreakerCorrectAnswer: tieBreakerCorrectAnswer
        )
        if let data = encodeGameSetup(setup) {
            UserDefaults.standard.set(data, forKey: "gameSetup")
            DispatchQueue.main.async {
                self.lastSaveDate = Date()
            }
        }
    }
    
    private func loadGameSetup() {
        guard let data = UserDefaults.standard.data(forKey: "gameSetup") else {
            return
        }
        do {
            let setup = try JSONDecoder().decode(GameSetup.self, from: data)
            scentBoxes = setup.scentBoxes
            rideLogos = loadedRideLogos(from: setup)
            timerEnabled = setup.timerEnabled
            timerDuration = setup.timerDuration
            gameMode = setup.gameMode
            tieBreakerEnabled = setup.tieBreakerEnabled
            tieBreakerQuestion = setup.tieBreakerQuestion
            tieBreakerCorrectAnswer = setup.tieBreakerCorrectAnswer
        } catch {
            print("Failed to load game setup: \(error)")
        }
    }
}

