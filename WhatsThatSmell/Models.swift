import SwiftUI

enum Branding: String, CaseIterable, Identifiable {
    case attractionSource = "AttractionSource"
    case towersTimes = "TowersTimes"
    var id: String { rawValue }
}

struct RideLogo: Identifiable, Hashable {
    let id = UUID()
    var imageName: String
    var name: String
    var showName: Bool
}

struct ScentBox: Identifiable, Hashable {
    let id = UUID()
    var label: String
    var correctRide: RideLogo?
}

struct Player: Identifiable, Hashable {
    let id = UUID()
    var firstName: String
    var lastName: String
    var score: Int
}

struct Winner: Identifiable, Hashable {
    let id = UUID()
    var player: Player
}
