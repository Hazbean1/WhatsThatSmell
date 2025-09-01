import SwiftUI
import UniformTypeIdentifiers
import Combine
import os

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

// Backward-compatible export wrapper. Import will accept either this wrapper or raw GameSetup JSON.
private struct ExportEnvelope: Codable {
    var schemaVersion: Int
    var appVersion: String
    var exportedAt: Date
    var payload: GameSetup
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
    @State private var exportMode: ExportMode = .wrapped
    @State private var isExporting = false

    @State private var importFilePresented = false
    @State private var importError: String? = nil
    @State private var importSuccess: String? = nil
    @State private var isImporting = false

    @State private var showDeleteConfirmation = false
    @State private var deleteScentBoxes = false
    @State private var deleteRideLogos = false
    @State private var deleteWinners = false

    private let logger = Logger(subsystem: "com.whats-that-smell", category: "admin.data")

    enum ExportMode: String, CaseIterable, Identifiable {
        case wrapped = "Export (with metadata)"
        case raw = "Export (raw JSON)"
        var id: String { rawValue }
    }

    var body: some View {
        ScrollView(.vertical) {
            VStack {
                AdminPageHeader(
                    icon: "tray.full",
                    title: "Data",
                    description: "Import or export your game data. Use these tools to save or restore setups."
                ) {
                    Menu {
                        Picker("Export Mode", selection: $exportMode) {
                            ForEach(ExportMode.allCases) { mode in
                                Text(mode.rawValue).tag(mode)
                            }
                        }
                    } label: {
                        Label("Options", systemImage: "ellipsis.circle")
                    }
                    .buttonStyle(.bordered)
                    .padding(.trailing, 12)
                    .padding(.top, 8)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.top, 16)
                .padding(.bottom, 18)

                HStack {
                    Text("Game Data Management")
                        .font(.title2.bold())
                    Spacer()
                }

                AdminCard(title: "Save / Import / Export", icon: "externaldrive", tint: .accentColor) {
                    VStack(alignment: .leading, spacing: 14) {
                        Text(lastSaveText)
                            .font(.subheadline)
                            .foregroundColor(.secondary)

                        HStack(spacing: 12) {
                            Button {
                                Task { await saveNow() }
                            } label: {
                                Label(isExporting ? "Saving…" : "Save Game Setup", systemImage: "tray.and.arrow.down")
                            }
                            .buttonStyle(.borderedProminent)
                            .disabled(isExporting || isImporting)

                            Button {
                                Task { await exportNow() }
                            } label: {
                                Label(isExporting ? "Preparing…" : "Export Game Settings", systemImage: "square.and.arrow.up")
                            }
                            .buttonStyle(.bordered)
                            .disabled(isExporting || isImporting)

                            Button {
                                importFilePresented = true
                            } label: {
                                Label(isImporting ? "Importing…" : "Import Game Settings", systemImage: "square.and.arrow.down")
                            }
                            .buttonStyle(.bordered)
                            .disabled(isExporting || isImporting)
                        }

                        if let success = importSuccess {
                            Text(success)
                                .font(.footnote.weight(.semibold))
                                .foregroundColor(.green)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 6)
                                .background(Capsule().fill(Color.green.opacity(0.15)))
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .accessibilityLabel("Import succeeded. \(success)")
                        }

                        if let errorMessage = importError {
                            Text(errorMessage)
                                .font(.footnote.weight(.semibold))
                                .foregroundColor(.white)
                                .padding(.horizontal, 14)
                                .padding(.vertical, 7)
                                .background(Capsule().fill(.red))
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .accessibilityLabel("Import failed. \(errorMessage)")
                        }
                    }
                }
                .padding(.vertical, 18)

                AdminCard(title: "Delete Game Data", icon: "trash", tint: .red) {
                    VStack(spacing: 12) {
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
                }
                .padding(.bottom, 18)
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
            defaultFilename: defaultExportFilename,
            onCompletion: { _ in
                isExporting = false
            }
        )
        .fileImporter(
            isPresented: $importFilePresented,
            allowedContentTypes: [.json],
            allowsMultipleSelection: false
        ) { result in
            handleImport(result: result)
        }
        .animation(.default, value: importError)
        .animation(.default, value: importSuccess)
    }

    private var defaultExportFilename: String {
        let dateStr = DateFormatter.exportFileName.string(from: Date())
        return "game-setup_\(dateStr).json"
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
        let setup = currentSetupWithImages()
        switch exportMode {
        case .raw:
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            if let data = try? encoder.encode(setup) {
                return GameSetupExportFile(data: data)
            } else {
                return GameSetupExportFile(data: Data())
            }
        case .wrapped:
            let envelope = ExportEnvelope(
                schemaVersion: 1,
                appVersion: Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0",
                exportedAt: Date(),
                payload: setup
            )
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            if let data = try? encoder.encode(envelope) {
                return GameSetupExportFile(data: data)
            } else {
                return GameSetupExportFile(data: Data())
            }
        }
    }

    private func currentSetupWithImages() -> GameSetup {
        let rideLogos = gameManager.rideLogos.map { logo -> RideLogo in
            var copy = logo
            if copy.customImageData == nil, copy.customImageStored == true {
                if let data = gameManager.loadCustomImage(for: copy.id) {
                    copy.customImageData = data
                }
            }
            return copy
        }
        return GameSetup(
            scentBoxes: gameManager.scentBoxes,
            rideLogos: rideLogos,
            timerEnabled: gameManager.timerEnabled,
            timerDuration: gameManager.timerDuration,
            gameMode: gameManager.gameMode,
            tieBreakerEnabled: gameManager.tieBreakerEnabled,
            tieBreakerQuestion: gameManager.tieBreakerQuestion,
            tieBreakerCorrectAnswer: gameManager.tieBreakerCorrectAnswer
        )
    }

    private func handleImport(result: Result<[URL], Error>) {
        switch result {
        case .success(let urls):
            guard let url = urls.first else {
                importError = "Could not read file contents."
                importSuccess = nil
                return
            }
            let didAccess = url.startAccessingSecurityScopedResource()
            defer { if didAccess { url.stopAccessingSecurityScopedResource() } }
            Task { await importFromURL(url) }
        case .failure(let error):
            importError = "Import failed: \(error.localizedDescription)"
            importSuccess = nil
        }
    }

    private func importFromURL(_ url: URL) async {
        isImporting = true
        defer { isImporting = false }
        do {
            let data = try Data(contentsOf: url)
            let decoder = JSONDecoder()
            // Try wrapped first
            if let envelope = try? decoder.decode(ExportEnvelope.self, from: data) {
                applyImportedSetup(envelope.payload)
                importSuccess = "Imported setup (v\(envelope.schemaVersion)) from \(envelope.exportedAt.formatted(date: .abbreviated, time: .shortened)))."
                importError = nil
                notifySuccess()
                logger.log("Imported wrapped setup successfully.")
                return
            }
            // Fallback to raw GameSetup
            let setup = try decoder.decode(GameSetup.self, from: data)
            applyImportedSetup(setup)
            importSuccess = "Imported setup."
            importError = nil
            notifySuccess()
            logger.log("Imported raw setup successfully.")
        } catch {
            logger.error("Import failed: \(error.localizedDescription)")
            importError = "Import failed: \(error.localizedDescription)"
            importSuccess = nil
            notifyFailure()
        }
    }

    private func applyImportedSetup(_ setup: GameSetup) {
        // Update gameManager properties with imported data
        gameManager.scentBoxes = setup.scentBoxes
        gameManager.rideLogos = setup.rideLogos
        gameManager.timerEnabled = setup.timerEnabled
        gameManager.timerDuration = setup.timerDuration
        gameManager.gameMode = setup.gameMode

        // Tie-breaker configuration
        gameManager.tieBreakerEnabled = setup.tieBreakerEnabled
        gameManager.tieBreakerQuestion = setup.tieBreakerQuestion
        gameManager.tieBreakerCorrectAnswer = setup.tieBreakerCorrectAnswer

        gameManager.lastSaveDate = Date()
    }

    private func deleteSelectedData() {
        if deleteScentBoxes {
            gameManager.scentBoxes = []
        }
        if deleteRideLogos {
            gameManager.rideLogos = []
        }
        if deleteWinners {
            // winners not persisted currently
        }
        gameManager.saveGameSetup()
        importError = nil
        importSuccess = "Deleted selected data."
        showDeleteConfirmation = false
        notifySuccess()
        logger.log("Deleted selected data.")
    }

    private func saveNow() async {
        isExporting = true
        defer { isExporting = false }
        gameManager.saveGameSetup()
        notifyLight()
    }

    private func exportNow() async {
        isExporting = true
        defer { isExporting = false }
        exportFile = makeExportedFile()
        notifyLight()
    }

    private func notifySuccess() {
        #if os(iOS)
        let gen = UINotificationFeedbackGenerator()
        gen.notificationOccurred(.success)
        #endif
    }

    private func notifyFailure() {
        #if os(iOS)
        let gen = UINotificationFeedbackGenerator()
        gen.notificationOccurred(.error)
        #endif
    }

    private func notifyLight() {
        #if os(iOS)
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        #endif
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
