import Foundation
import Combine
import UIKit

struct Player: Identifiable, @preconcurrency Codable, Equatable {
    let id: UUID
    var firstName: String
    var lastName: String
    var score: Int
}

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
            RideLogo(id: UUID(), imageName: "altonmanor-logo", name: "The Curse at Alton Manor", showName: false, backgroundColor: CodableColor(.purple)),
            RideLogo(id: UUID(), imageName: "gangsta-logo", name: "Gangsta Granny", showName: false, backgroundColor: CodableColor(.yellow)),
            RideLogo(id: UUID(), imageName: "hex-logo", name: "Hex", showName: false, backgroundColor: CodableColor(.green)),
            RideLogo(id: UUID(), imageName: "splash-logo", name: "Splash Landings Hotel", showName: false, backgroundColor: CodableColor(.orange)),
            RideLogo(id: UUID(), imageName: "wickerman-logo", name: "Wicker Man", showName: false, backgroundColor: CodableColor(.red))
        ]
    }
}

struct ScentBox: Identifiable, @preconcurrency Codable, Equatable {
    let id: UUID
    var label: String
    /// The UUID of the correct ride logo for this box (from rideLogos array).
    var correctRideID: UUID?
}

struct Winner: Identifiable, @preconcurrency Codable, Equatable {
    let id: UUID
    let player: Player
}

struct GameSetup: @preconcurrency Codable {
    var scentBoxes: [ScentBox]
    var rideLogos: [RideLogo]
    var winners: [Winner]
    var timerEnabled: Bool
    var timerDuration: Double
    var gameMode: String = "Stage"
    
    nonisolated enum CodingKeys: String, CodingKey {
        case scentBoxes
        case rideLogos
        case winners
        case timerEnabled
        case timerDuration
        case gameMode
    }
    
    init(scentBoxes: [ScentBox], rideLogos: [RideLogo], winners: [Winner], timerEnabled: Bool = true, timerDuration: Double = 60, gameMode: String = "Stage") {
        self.scentBoxes = scentBoxes
        self.rideLogos = rideLogos
        self.winners = winners
        self.timerEnabled = timerEnabled
        self.timerDuration = timerDuration
        self.gameMode = gameMode
    }
    
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        scentBoxes = try container.decode([ScentBox].self, forKey: .scentBoxes)
        rideLogos = try container.decode([RideLogo].self, forKey: .rideLogos)
        winners = try container.decode([Winner].self, forKey: .winners)
        timerEnabled = (try? container.decode(Bool.self, forKey: .timerEnabled)) ?? true
        timerDuration = (try? container.decode(Double.self, forKey: .timerDuration)) ?? 60
        gameMode = (try? container.decode(String.self, forKey: .gameMode)) ?? "Stage"
    }
    
    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(scentBoxes, forKey: .scentBoxes)
        try container.encode(rideLogos, forKey: .rideLogos)
        try container.encode(winners, forKey: .winners)
        try container.encode(timerEnabled, forKey: .timerEnabled)
        try container.encode(timerDuration, forKey: .timerDuration)
        try container.encode(gameMode, forKey: .gameMode)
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
    @Published var winners: [Winner] = []
    @Published var firstName: String = ""
    @Published var lastName: String = ""
    @Published var lastSaveDate: Date?
    
    @Published var timerEnabled: Bool = true
    @Published var timerDuration: Double = 60
    @Published var gameMode: String = "Stage"
    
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
            .sink { [weak self] (newValue: [ScentBox]) in
                self?.saveGameSetup()
            }
            .store(in: &cancellables)
        
        $rideLogos
            .dropFirst()
            .sink { [weak self] (newValue: [RideLogo]) in
                self?.saveGameSetup()
            }
            .store(in: &cancellables)
        
        $winners
            .dropFirst()
            .sink { [weak self] (newValue: [Winner]) in
                self?.saveGameSetup()
            }
            .store(in: &cancellables)
    }
    
    // MARK: - Custom Image Persistence Helpers
    
    // Returns the file URL for storing custom image data for a RideLogo
    private func customImageURL(for logoID: UUID) -> URL {
        let dir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
        return dir.appendingPathComponent("rideLogo-\(logoID.uuidString).img")
    }
    
    private func saveCustomImage(_ data: Data, for logoID: UUID) {
        let url = customImageURL(for: logoID)
        // Save data atomically to disk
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
    
    // MARK: - Helpers for save/load refactoring
    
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
    
    // MARK: - Save / Load Game Setup with custom image data persistence
    
    func saveGameSetup() {
        let logosToSave = preparedLogosForSaving(rideLogos)
        let setup = GameSetup(scentBoxes: scentBoxes, rideLogos: logosToSave, winners: winners, timerEnabled: timerEnabled, timerDuration: timerDuration, gameMode: gameMode)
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
            winners = setup.winners
            
            timerEnabled = setup.timerEnabled
            timerDuration = setup.timerDuration
            
            gameMode = setup.gameMode
        } catch {
            print("Failed to load game setup: \(error)")
        }
    }
}
