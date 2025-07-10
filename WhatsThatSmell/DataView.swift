import SwiftUI

extension Date {
    func timeAgoString(reference: Date = Date()) -> String {
        let seconds = Int(reference.timeIntervalSince(self))
        if seconds < 60 {
            return "\(seconds) second\(seconds == 1 ? "" : "s") ago"
        } else if seconds < 3600 {
            let mins = seconds / 60
            return "\(mins) minute\(mins == 1 ? "" : "s") ago"
        } else if seconds < 86400 {
            let hours = seconds / 3600
            return "\(hours) hour\(hours == 1 ? "" : "s") ago"
        } else {
            let days = seconds / 86400
            return "\(days) day\(days == 1 ? "" : "s") ago"
        }
    }
}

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
                Text(lastSaveText)
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                    .padding(.bottom, 8)
                Button("Save Game Setup") {
                    gameManager.saveGameSetup()
                }
                .padding()
            }
        }
    }
    
    private var lastSaveText: String {
        if let lastDate = gameManager.lastSaveDate {
            let ago = lastDate.timeAgoString()
            let formatted = dateFormatter.string(from: lastDate)
            return "Last saved \(ago) – \(formatted)"
        } else {
            return "Last saved: Never"
        }
    }
}

private let dateFormatter: DateFormatter = {
    let formatter = DateFormatter()
    formatter.dateStyle = .medium
    formatter.timeStyle = .short
    return formatter
}()
