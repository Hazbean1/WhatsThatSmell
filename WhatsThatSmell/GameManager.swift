import SwiftUI
import Combine

class GameManager: ObservableObject {
    enum ViewState {
        case home
        case admin
        case game
    }

    @Published var currentView: ViewState = .home
    @Published var firstName: String = ""
    @Published var lastName: String = ""
    @Published var branding: Branding = .attractionSource
    @Published var rideLogos: [RideLogo] = []

    init() {
        if rideLogos.isEmpty {
            rideLogos = GameSetupView.defaultRideLogos
        }
    }

    func startGame() {
        // Add any setup logic for starting the game
        print("Game started for \(firstName) \(lastName)")
        currentView = .game
    }
}
