import SwiftUI

enum Branding: String, CaseIterable, Identifiable {
    case attractionSource = "AttractionSource"
    case towersTimes = "TowersTimes"
    var id: String { rawValue }
}

struct RideLogo: Identifiable, Hashable {
    let id = UUID()
    var imageName: String
    var customImageData: Data? = nil
    var name: String
    var showName: Bool
    var backgroundColor: Color = .blue

    init(imageName: String, name: String, showName: Bool, backgroundColor: Color = .blue, customImageData: Data? = nil) {
        self.imageName = imageName
        self.name = name
        self.showName = showName
        self.backgroundColor = backgroundColor
        self.customImageData = customImageData
    }

    var displayedImage: Image {
        if let data = customImageData, let uiImage = UIImage(data: data) {
            return Image(uiImage: uiImage)
        } else {
            return Image(imageName)
        }
    }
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
