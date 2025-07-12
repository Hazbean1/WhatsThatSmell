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

    @State private var showDeleteConfirmation = false
    @State private var deleteScentBoxes = false
    @State private var deleteRideLogos = false
    @State private var deleteWinners = false

    var body: some View {
        ScrollView(.vertical) {
            VStack {
                AdminPageHeader(
                    icon: "tray.full",
                    title: "Data",
                    description: "Import or export your game data. Use these tools to save or restore setups."
                )
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.top, 16)
                .padding(.bottom, 18)
                
                HStack {
                    Text("Game Data Management")
                        .font(.title2.bold())
                    Spacer()
                }
                // --- Modernized settings card ---
                ZStack {
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .fill(.ultraThinMaterial)
                        .shadow(radius: 2)
                    VStack(alignment: .leading, spacing: 18) {
                        Text(lastSaveText)
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                        Button {
                            gameManager.saveGameSetup()
                        } label: {
                            Label("Save Game Setup", systemImage: "tray.and.arrow.down")
                        }
                        .buttonStyle(.borderedProminent)
                        Button {
                            exportFile = makeExportedFile()
                        } label: {
                            Label("Export Game Settings", systemImage: "square.and.arrow.up")
                        }
                        .buttonStyle(.bordered)
                        Button {
                            importFilePresented = true
                        } label: {
                            Label("Import Game Settings", systemImage: "square.and.arrow.down")
                        }
                        .buttonStyle(.bordered)
                        if let errorMessage = importError {
                            Text(errorMessage)
                                .font(.footnote).bold()
                                .foregroundColor(.white)
                                .padding(.horizontal, 14)
                                .padding(.vertical, 7)
                                .background(Capsule().fill(.red))
                                .padding(.top, 4)
                                .frame(maxWidth: .infinity, alignment: .center)
                        }
                    }
                    .padding(20)
                }
                .padding(.vertical, 18)

                // --- Modernized delete card ---
                ZStack {
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .fill(.thinMaterial)
                        .shadow(radius: 2)
                    VStack(spacing: 14) {
                        Text("Delete Game Data")
                            .font(.headline)
                            .foregroundColor(.red)
                            .padding(.top, 4)
                        Toggle("Scent Boxes", isOn: $deleteScentBoxes)
                            .tint(.red)
                        Toggle("Ride Logos", isOn: $deleteRideLogos)
                            .tint(.red)
                        Toggle("Winners", isOn: $deleteWinners)
                            .tint(.red)
                        Button {
                            showDeleteConfirmation = true
                        } label: {
                            Label("Delete Selected Data", systemImage: "trash")
                                .frame(maxWidth: .infinity, minHeight: 44)
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(.red)
                        .disabled(!deleteScentBoxes && !deleteRideLogos && !deleteWinners)
                        .opacity((!deleteScentBoxes && !deleteRideLogos && !deleteWinners) ? 0.55 : 1.0)
                        .padding(.top, 6)
                    }
                    .padding(20)
                }
                .padding(.bottom, 18)

                // Keep the .confirmationDialog and all associated logic unchanged after this.
                .confirmationDialog(
                    "Are you sure you want to delete the selected data? This cannot be undone.",
                    isPresented: $showDeleteConfirmation,
                    titleVisibility: .visible
                ) {
                    Button("Delete", role: .destructive) {
                        deleteSelectedData()
                    }
                    Button("Cancel", role: .cancel) { }
                }
            }
            .padding(.horizontal)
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
                if let url = urls.first {
                    print("Importing from url: \(url)")
                    let didAccess = url.startAccessingSecurityScopedResource()
                    defer { if didAccess { url.stopAccessingSecurityScopedResource() } }
                    do {
                        let data = try Data(contentsOf: url)
                        let decoder = JSONDecoder()
                        let setup = try decoder.decode(GameSetup.self, from: data)
                        // Update gameManager properties with imported data
                        gameManager.scentBoxes = setup.scentBoxes
                        gameManager.rideLogos = setup.rideLogos
                        gameManager.winners = setup.winners
                        // Set timer properties from imported data
                        gameManager.timerEnabled = setup.timerEnabled
                        gameManager.timerDuration = setup.timerDuration
                        // Set lastSaveDate to now, since this is a logical update
                        gameManager.lastSaveDate = Date()
                        importError = nil
                    } catch {
                        print("Import failed: \(error.localizedDescription)")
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
        let setup = GameSetup(
            scentBoxes: gameManager.scentBoxes,
            rideLogos: rideLogos,
            winners: gameManager.winners,
            timerEnabled: gameManager.timerEnabled,
            timerDuration: gameManager.timerDuration
        )
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        if let data = try? encoder.encode(setup) {
            return GameSetupExportFile(data: data)
        } else {
            return GameSetupExportFile(data: Data())
        }
    }

    private func deleteSelectedData() {
        if deleteScentBoxes {
            gameManager.scentBoxes = []
        }
        if deleteRideLogos {
            gameManager.rideLogos = []
        }
        if deleteWinners {
            gameManager.winners = []
        }
        gameManager.saveGameSetup()
        importError = nil
        showDeleteConfirmation = false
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
