import Foundation
import Combine
import UIKit

struct Player: Identifiable, Codable, Equatable {
    let id: UUID
    var firstName: String
    var lastName: String
    var score: Int
}

struct RideLogo: Identifiable, Codable, Equatable, Hashable {
    let id: UUID
    var imageName: String
    var customImageData: Data? = nil
    var name: String
    var showName: Bool
    var backgroundColor: CodableColor
    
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

struct ScentBox: Identifiable, Codable, Equatable {
    let id: UUID
    var label: String
    var correctRide: RideLogo?
}

struct Winner: Identifiable, Codable, Equatable {
    let id: UUID
    let player: Player
}

struct GameSetup: Codable {
    var scentBoxes: [ScentBox]
    var rideLogos: [RideLogo]
    var winners: [Winner]
    
    enum CodingKeys: String, CodingKey {
        case scentBoxes
        case rideLogos
        case winners
    }
    
    init(scentBoxes: [ScentBox], rideLogos: [RideLogo], winners: [Winner]) {
        self.scentBoxes = scentBoxes
        self.rideLogos = rideLogos
        self.winners = winners
    }
    
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        scentBoxes = try container.decode([ScentBox].self, forKey: .scentBoxes)
        rideLogos = try container.decode([RideLogo].self, forKey: .rideLogos)
        winners = try container.decode([Winner].self, forKey: .winners)
    }
    
    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(scentBoxes, forKey: .scentBoxes)
        try container.encode(rideLogos, forKey: .rideLogos)
        try container.encode(winners, forKey: .winners)
    }
}

struct CodableColor: Codable, Equatable, Hashable {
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
    
    private var cancellables = Set<AnyCancellable>()
    
    init() {
        loadGameSetup()
        var addedBoxes = false
        if scentBoxes.count < 4 {
            let labels = ["Box One", "Box Two", "Box Three", "Box Four"]
            for i in scentBoxes.count..<4 {
                scentBoxes.append(ScentBox(id: UUID(), label: labels[i], correctRide: nil))
            }
            addedBoxes = true
        }
        if rideLogos.isEmpty {
            // Assuming defaultRideLogos() is a static method on RideLogo or provide fallback here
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
    
    func saveGameSetup() {
        let setup = GameSetup(scentBoxes: scentBoxes, rideLogos: rideLogos, winners: winners)
        do {
            let data = try JSONEncoder().encode(setup)
            UserDefaults.standard.set(data, forKey: "gameSetup")
            DispatchQueue.main.async {
                self.lastSaveDate = Date()
            }
        } catch {
            print("Failed to save game setup: \(error)")
        }
    }
    
    private func loadGameSetup() {
        guard let data = UserDefaults.standard.data(forKey: "gameSetup") else {
            return
        }
        do {
            let setup = try JSONDecoder().decode(GameSetup.self, from: data)
            scentBoxes = setup.scentBoxes
            rideLogos = setup.rideLogos
            winners = setup.winners
            // lastSaveDate is not part of GameSetup anymore, so do not set here
        } catch {
            print("Failed to load game setup: \(error)")
        }
    }
}
