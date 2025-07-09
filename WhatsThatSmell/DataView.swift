import SwiftUI

struct DataView: View {
    @ObservedObject var gameManager: GameManager

    var body: some View {
        VStack {
            if let lastSave = gameManager.lastSaveDate {
                Text("Last Save: \(lastSave, formatter: dateFormatter)")
                    .padding()
            }
            Button("Save Game Setup") {
                gameManager.saveGameSetup()
            }
            .padding()
        }
    }
}

private let dateFormatter: DateFormatter = {
    let formatter = DateFormatter()
    formatter.dateStyle = .medium
    formatter.timeStyle = .short
    return formatter
}()
