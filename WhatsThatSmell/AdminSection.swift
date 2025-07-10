// Create this file to define the missing AdminSection type and iconName(for:) function.
// Import SwiftUI for icon usage and CaseIterable for allCases support.
import SwiftUI

enum AdminSection: String, CaseIterable, Identifiable {
    case gameSetup = "Game Setup"
    case players = "Players"
    case winners = "Winners"
    case statistics = "Statistics"
    case data = "Data"
    case options = "Options"
    
    var id: String { rawValue }
}

func iconName(for section: AdminSection) -> String {
    switch section {
    case .gameSetup:
        return "gamecontroller"
    case .players:
        return "person.3"
    case .winners:
        return "rosette"
    case .statistics:
        return "chart.bar.xaxis"
    case .data:
        return "tray.full"
    case .options:
        return "gearshape"
    }
}
