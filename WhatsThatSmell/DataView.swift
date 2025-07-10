import SwiftUI

struct DataView: View {
    @ObservedObject var gameManager: GameManager

    var body: some View {
        VStack {
            AdminPageHeader(
                icon: "tray.full",
                title: "Data",
                description: "Import or export your game data. Use these tools to save or restore setups."
            )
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
}

private let dateFormatter: DateFormatter = {
    let formatter = DateFormatter()
    formatter.dateStyle = .medium
    formatter.timeStyle = .short
    return formatter
}()
