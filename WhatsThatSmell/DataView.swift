import SwiftUI
import UniformTypeIdentifiers
import Combine

struct GameSetupExportFile: @preconcurrency FileDocument, Identifiable {
    static var readableContentTypes: [UTType] { [.json] }
    static var writableContentTypes: [UTType] { [.json] }

    let id = UUID()
    var data: Data

    init(data: Data) {
        self.data = data
    }

    nonisolated init(configuration: ReadConfiguration) throws {
        self.data = configuration.file.regularFileContents ?? Data()
    }

    nonisolated func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}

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
    @State private var exportFile: GameSetupExportFile? = nil
    
    @State private var importFilePresented = false
    @State private var importError: String? = nil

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
                Button("Export Game Settings") {
                    exportFile = makeExportedFile()
                }
                .padding()
                Button("Import Game Settings") {
                    importFilePresented = true
                }
                .padding()
                if let errorMessage = importError {
                    Text(errorMessage)
                        .foregroundColor(.red)
                        .padding(.top, 4)
                        .multilineTextAlignment(.center)
                }
            }
        }
        .fileExporter(
            isPresented: Binding(
                get: { exportFile != nil },
                set: { if !$0 { exportFile = nil } }
            ),
            document: exportFile,
            contentType: .json,
            defaultFilename: "game-setup.json",
            onCompletion: { _ in }
        )
        // File importer to import game setup JSON files
        .fileImporter(
            isPresented: $importFilePresented,
            allowedContentTypes: [.json],
            allowsMultipleSelection: false
        ) { result in
            switch result {
            case .success(let urls):
                if let url = urls.first, let data = try? Data(contentsOf: url) {
                    let decoder = JSONDecoder()
                    do {
                        let setup = try decoder.decode(GameSetup.self, from: data)
                        // Update gameManager properties with imported data
                        gameManager.scentBoxes = setup.scentBoxes
                        gameManager.rideLogos = setup.rideLogos
                        gameManager.winners = setup.winners
                        // Set lastSaveDate to now, since this is a logical update
                        gameManager.lastSaveDate = Date()
                        importError = nil
                    } catch {
                        importError = "Import failed: \(error.localizedDescription)"
                    }
                } else {
                    importError = "Could not read file contents."
                }
            case .failure(let error):
                importError = "Import failed: \(error.localizedDescription)"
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

    private func makeExportedFile() -> GameSetupExportFile {
        // Create copies of ride logos, ensuring customImageData is loaded if stored
        let rideLogos = gameManager.rideLogos.map { logo -> RideLogo in
            var copy = logo
            if copy.customImageData == nil, copy.customImageStored == true {
                if let data = gameManager.loadCustomImage(for: copy.id) {
                    copy.customImageData = data
                }
            }
            return copy
        }
        // Note: ScentBox now uses a ride logo ID (correctRideID) instead of an entire RideLogo object
        // Update scentBoxes directly from gameManager.scentBoxes, which carry correctRideID references
        let setup = GameSetup(scentBoxes: gameManager.scentBoxes, rideLogos: rideLogos, winners: gameManager.winners)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        if let data = try? encoder.encode(setup) {
            return GameSetupExportFile(data: data)
        } else {
            return GameSetupExportFile(data: Data())
        }
    }
}

private let dateFormatter: DateFormatter = {
    let formatter = DateFormatter()
    formatter.dateStyle = .medium
    formatter.timeStyle = .short
    return formatter
}()

extension DateFormatter {
    static let exportFileName: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd_HH-mm-ss"
        return f
    }()
}
