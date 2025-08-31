import SwiftUI

struct PlayersView: View {
    @ObservedObject var statisticsManager: StatisticsManager

    @State private var selectedPlayer: Player? = nil
    @State private var sortMode: SortMode = .mostRecent
    @State private var isEditing = false
    @State private var searchText: String = ""
    @State private var selection = Set<UUID>()
    @State private var showDuplicatesOnly: Bool = false
    @State private var modeFilter: ModeFilter = .all

    // Sheet detent selection to start large
    @State private var playerEditDetent: PresentationDetent = .large

    // Per-chip popover presentation states (anchor popover to the exact button tapped)
    @State private var showModePopover = false
    @State private var showSortPopover = false
    @State private var showPlayersPopover = false

    enum SortMode: String, CaseIterable, Identifiable {
        case firstName, lastName, score, timeTaken, mostRecent, oldest
        var id: String { rawValue }
    }

    enum ModeFilter: String, CaseIterable, Identifiable {
        case all = "All"
        case party = "Party"
        case stage = "Stage"
        var id: String { rawValue }
        func matches(_ mode: String?) -> Bool {
            switch self {
            case .all: return true
            case .party: return (mode?.lowercased() == "party")
            case .stage: return (mode?.lowercased() == "stage")
            }
        }
    }

    // Step 1: Apply search
    private var filteredPlayers: [Player] {
        let base = statisticsManager.players
        let searched: [Player]
        if searchText.isEmpty {
            searched = base
        } else {
            searched = base.filter { p in
                p.firstName.localizedCaseInsensitiveContains(searchText) ||
                p.lastName.localizedCaseInsensitiveContains(searchText)
            }
        }
        // Step 1b: Apply mode filter
        return searched.filter { modeFilter.matches($0.lastMode) }
    }

    // Step 2: If duplicates-only, keep only players whose (first,last) occurs > 1 in the filtered set
    private var dedupedFilteredPlayers: [Player] {
        guard showDuplicatesOnly else { return filteredPlayers }

        func nameKey(for p: Player) -> String {
            let first = p.firstName.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
            let last = p.lastName.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
            return "\(first)|\(last)"
        }

        let keyCounts: [String: Int] = Dictionary(grouping: filteredPlayers, by: { nameKey(for: $0) })
            .mapValues { $0.count }

        return filteredPlayers.filter { p in
            (keyCounts[nameKey(for: p)] ?? 0) > 1
        }
    }

    // Step 3: Sort the remaining set
    private var sortedPlayers: [Player] {
        switch sortMode {
        case .firstName:
            return dedupedFilteredPlayers.sorted { $0.firstName.localizedCaseInsensitiveCompare($1.firstName) == .orderedAscending }
        case .lastName:
            return dedupedFilteredPlayers.sorted { $0.lastName.localizedCaseInsensitiveCompare($1.lastName) == .orderedAscending }
        case .score:
            // Keep using stored score order; visual score equals correct count per requirements
            return dedupedFilteredPlayers.sorted { $0.score > $1.score }
        case .timeTaken:
            return dedupedFilteredPlayers.sorted { ($0.timeTaken ?? .greatestFiniteMagnitude) < ($1.timeTaken ?? .greatestFiniteMagnitude) }
        case .mostRecent:
            return dedupedFilteredPlayers.sorted {
                ($0.lastPlayedAt ?? .distantPast) > ($1.lastPlayedAt ?? .distantPast)
            }
        case .oldest:
            return dedupedFilteredPlayers.sorted {
                ($0.lastPlayedAt ?? .distantFuture) < ($1.lastPlayedAt ?? .distantFuture)
            }
        }
    }

    // Optional: Build groups when showing duplicates to make it easier to see clusters
    private var duplicateGroups: [(name: String, players: [Player])] {
        let grouped = Dictionary(grouping: sortedPlayers, by: { "\($0.firstName) \($0.lastName)" })
            .filter { $0.value.count > 1 }

        return grouped.keys.sorted { $0.localizedCaseInsensitiveCompare($1) == .orderedAscending }
            .map { key in (name: key, players: grouped[key] ?? []) }
    }

    // Summary helpers
    private var summaryModeText: String {
        switch modeFilter {
        case .all: return "All Modes"
        case .party: return "Party"
        case .stage: return "Stage"
        }
    }
    private var summarySortText: String {
        switch sortMode {
        case .firstName: return "First Name"
        case .lastName: return "Last Name"
        case .score: return "Score"
        case .timeTaken: return "Time"
        case .mostRecent: return "Most Recent"
        case .oldest: return "Oldest"
        }
    }
    private var summaryDuplicatesText: String {
        showDuplicatesOnly ? "Duplicates Only" : "All Players"
    }
    private var summarySearchText: String? {
        searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : "“\(searchText)”"
    }

    private func resetAllFilters() {
        sortMode = .mostRecent
        modeFilter = .all
        showDuplicatesOnly = false
        searchText = ""
    }

    var body: some View {
        VStack(spacing: 0) {
            // Header (AdminPageHeader manages consistent spacing in the component)
            AdminPageHeader(
                icon: "person.3",
                title: "Players",
                description: "View and manage game players. Sort, edit, or review scores."
            )

            // Search field and filters
            VStack(spacing: 10) {
                HStack(spacing: 10) {
                    Image(systemName: "magnifyingglass").foregroundColor(.secondary)
                    TextField("Search players by name", text: $searchText)
                        .textFieldStyle(.plain)
                        .autocorrectionDisabled()
                        .textInputAutocapitalization(.words)
                    if !searchText.isEmpty {
                        Button {
                            withAnimation(.easeInOut) {
                                searchText = ""
                            }
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .foregroundColor(.secondary)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Clear search")
                    }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .background(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(Color(.secondarySystemBackground))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.08))
                )
                .padding(.horizontal)

                FiltersSummaryView(
                    modeText: summaryModeText,
                    sortText: summarySortText,
                    duplicatesText: summaryDuplicatesText,
                    searchText: summarySearchText,
                    countText: "\(sortedPlayers.count) shown",
                    isModePopoverPresented: $showModePopover,
                    isSortPopoverPresented: $showSortPopover,
                    isPlayersPopoverPresented: $showPlayersPopover
                ) {
                    ModeOnlyPanel(modeFilter: $modeFilter)
                        .padding(.vertical, 16)
                        .padding(.horizontal, 16)
                        .frame(minWidth: 300)
                } sortContent: {
                    SortOnlyPanel(sortMode: $sortMode)
                        .padding(.vertical, 16)
                        .padding(.horizontal, 16)
                        .frame(minWidth: 320)
                } playersContent: {
                    ScrollView {
                        PlayersPanel(
                            sortMode: $sortMode,
                            modeFilter: $modeFilter,
                            showDuplicatesOnly: $showDuplicatesOnly,
                            onResetAll: { resetAllFilters() },
                            onExit: { showPlayersPopover = false }
                        )
                        .padding(.vertical, 22)
                        .padding(.horizontal, 18)
                    }
                    .frame(idealWidth: 380, maxWidth: 440, maxHeight: 460)
                }
                .padding(.horizontal)
                .padding(.bottom, 6)
            }
            .padding(.bottom, 6)

            // Lists
            if showDuplicatesOnly {
                List(selection: $selection) {
                    if duplicateGroups.isEmpty {
                        Text("No duplicate names found.")
                            .foregroundColor(.secondary)
                            .listRowBackground(Color.clear)
                    } else {
                        ForEach(duplicateGroups, id: \.name) { group in
                            Section(header: Text(group.name).font(.headline)) {
                                ForEach(group.players) { player in
                                    playerRow(for: player)
                                }
                                .onDelete { idx in
                                    let ids = idx.map { group.players[$0].id }
                                    for id in ids {
                                        if let p = statisticsManager.players.first(where: { $0.id == id }) {
                                            statisticsManager.removePlayer(p)
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
                .listStyle(.insetGrouped)
                .scrollContentBackground(.hidden)
                .background(Color.clear)
                .environment(\.editMode, .constant(isEditing ? .active : .inactive))
                .toolbar { bottomToolbar }
            } else {
                List(selection: $selection) {
                    ForEach(sortedPlayers) { player in
                        playerRow(for: player)
                    }
                    .onDelete { idx in
                        let ids = idx.map { sortedPlayers[$0].id }
                        for id in ids {
                            if let p = statisticsManager.players.first(where: { $0.id == id }) {
                                statisticsManager.removePlayer(p)
                            }
                        }
                    }
                }
                .listStyle(.plain)
                .scrollContentBackground(.hidden)
                .background(Color.clear)
                .environment(\.editMode, .constant(isEditing ? .active : .inactive))
                .toolbar { bottomToolbar }
            }
        }
        // Player edit sheet
        .sheet(item: $selectedPlayer, onDismiss: {
            playerEditDetent = .large
        }) { player in
            PlayerEditSheet(player: player, onSave: { updated in
                statisticsManager.updatePlayer(updated)
                selectedPlayer = nil
            }, onCancel: {
                selectedPlayer = nil
            })
            .presentationDetents([.medium, .large], selection: $playerEditDetent)
            .presentationCornerRadius(24)
            .presentationBackground(.thinMaterial)
            .presentationDragIndicator(.visible)
            .onAppear { playerEditDetent = .large }
        }
    }

    // MARK: - Bottom toolbar with a single, tidy Sort & Filter menu
    @ToolbarContentBuilder
    private var bottomToolbar: some ToolbarContent {
        ToolbarItemGroup(placement: .bottomBar) {
            Button {
                isEditing.toggle()
            } label: {
                Label(isEditing ? "Done" : "Select", systemImage: isEditing ? "checkmark.circle" : "checkmark.circle.badge.plus")
            }

            Spacer()

            Menu {
                // Sort picker
                Picker("Sort by", selection: $sortMode) {
                    Label("Most Recent", systemImage: "clock.arrow.circlepath").tag(SortMode.mostRecent)
                    Label("Oldest", systemImage: "clock").tag(SortMode.oldest)
                    Divider()
                    Label("First Name", systemImage: "textformat.abc").tag(SortMode.firstName)
                    Label("Last Name", systemImage: "textformat.abc.dottedunderline").tag(SortMode.lastName)
                    Label("Score", systemImage: "rosette").tag(SortMode.score)
                    Label("Time", systemImage: "timer").tag(SortMode.timeTaken)
                }

                // Mode filter submenu
                Menu("Mode") {
                    Picker("Mode", selection: $modeFilter) {
                        Text("All").tag(ModeFilter.all)
                        Text("Party").tag(ModeFilter.party)
                        Text("Stage").tag(ModeFilter.stage)
                    }
                }

                // Duplicates toggle
                Toggle(isOn: $showDuplicatesOnly) {
                    Label("Show Duplicates", systemImage: "rectangle.3.group.bubble.left")
                }

                // Reset all filters action (secondary access point)
                Button {
                    resetAllFilters()
                } label: {
                    Label("Reset All Filters", systemImage: "arrow.counterclockwise")
                }
            } label: {
                Label("Sort & Filter", systemImage: "line.3.horizontal.decrease.circle")
            }

            Button {
                deleteSelection()
            } label: {
                Label("Delete Selected", systemImage: "trash")
            }
            .disabled(selection.isEmpty)
        }
    }

    // MARK: - Row View
    @ViewBuilder
    private func playerRow(for player: Player) -> some View {
        PlayerRowView(
            player: player,
            onEdit: {
                selectedPlayer = player
                playerEditDetent = .large
            },
            onDelete: {
                statisticsManager.removePlayer(player)
            }
        )
        .listRowBackground(Color.clear)
        .contentShape(Rectangle())
        .contextMenu {
            Button {
                selectedPlayer = player
                playerEditDetent = .large
            } label: {
                Label("Edit", systemImage: "pencil")
            }
            Button(role: .destructive) {
                statisticsManager.removePlayer(player)
            } label: {
                Label("Delete", systemImage: "trash")
            }
        }
        .swipeActions(edge: .trailing, allowsFullSwipe: true) {
            Button(role: .destructive) {
                statisticsManager.removePlayer(player)
            } label: {
                Label("Delete", systemImage: "trash")
            }
        }
    }

    private func deleteSelection() {
        let ids = selection
        selection.removeAll()
        for id in ids {
            if let p = statisticsManager.players.first(where: { $0.id == id }) {
                statisticsManager.removePlayer(p)
            }
        }
    }

    private func modeTitle(_ mode: SortMode) -> String {
        switch mode {
        case .firstName: return "First Name"
        case .lastName: return "Last Name"
        case .score: return "Score"
        case .timeTaken: return "Time"
        case .mostRecent: return "Most Recent"
        case .oldest: return "Oldest"
        }
    }
}

// MARK: - Single-line compact Player Row with aligned columns

private struct PlayerRowView: View {
    let player: Player
    var onEdit: () -> Void
    var onDelete: () -> Void

    // Fixed widths to align columns across rows (tweak as needed)
    private let nameColumnMinWidth: CGFloat = 220
    private let nameColumnMaxWidth: CGFloat = 380
    private let modeColumnWidth: CGFloat = 28
    private let timeColumnWidth: CGFloat = 86
    private let incorrectColumnWidth: CGFloat = 64
    private let correctColumnWidth: CGFloat = 64
    private let editColumnWidth: CGFloat = 28

    private var correctCount: Int { player.correctAnswers.count }
    private var incorrectCount: Int { player.incorrectAnswers.count }

    private var timeText: String? {
        guard let t = player.timeTaken else { return nil }
        return String(format: "%.1fs", t)
    }

    private var modeIconName: String? {
        guard let mode = player.lastMode?.lowercased() else { return nil }
        switch mode {
        case "stage": return "theatermasks"
        case "party": return "music.mic"
        default: return nil
        }
    }

    var body: some View {
        HStack(spacing: 12) {
            // Name column (explicit .primary to avoid selection color changes)
            Text("\(player.firstName) \(player.lastName)")
                .font(.headline)
                .foregroundColor(.primary)
                .lineLimit(1)
                .truncationMode(.tail)
                .frame(minWidth: nameColumnMinWidth, maxWidth: nameColumnMaxWidth, alignment: .leading)

            // Mode icon column (fixed width to keep alignment)
            Group {
                if let icon = modeIconName {
                    Image(systemName: icon)
                        .foregroundColor(.accentColor)
                        .frame(maxWidth: .infinity, alignment: .center)
                } else {
                    Color.clear.frame(maxWidth: .infinity, alignment: .center)
                }
            }
            .frame(width: modeColumnWidth, alignment: .center)

            // Time column (fixed width)
            Group {
                if let t = timeText {
                    HStack(spacing: 4) {
                        Image(systemName: "timer")
                            .foregroundColor(.secondary)
                        Text(t)
                            .foregroundColor(.secondary)
                            .font(.subheadline)
                    }
                    .lineLimit(1)
                    .frame(maxWidth: .infinity, alignment: .leading)
                } else {
                    // keep alignment
                    Color.clear.frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .frame(width: timeColumnWidth, alignment: .leading)

            // Incorrect column (cross + number; grey when zero) — appears before correct
            Group {
                HStack(spacing: 6) {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundColor(incorrectCount > 0 ? .red : .gray)
                    Text("\(incorrectCount)")
                        .font(.headline)
                        .foregroundColor(incorrectCount > 0 ? .red : .gray)
                        .lineLimit(1)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(width: incorrectColumnWidth, alignment: .leading)

            // Correct column (tick + number; grey when zero)
            Group {
                HStack(spacing: 6) {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundColor(correctCount > 0 ? .green : .gray)
                    Text("\(correctCount)")
                        .font(.headline)
                        .foregroundColor(correctCount > 0 ? .green : .gray)
                        .lineLimit(1)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(width: correctColumnWidth, alignment: .leading)

            Spacer(minLength: 6)

            // Edit column (does not change color on selection)
            Button(action: onEdit) {
                Image(systemName: "pencil")
                    .font(.body)
                    .foregroundColor(.primary)
            }
            .buttonStyle(.plain)
            .frame(width: editColumnWidth, alignment: .trailing)
            .accessibilityLabel("Edit player")
        }
        .padding(.vertical, 6)
        .padding(.horizontal, 10)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(.ultraThinMaterial)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(.white.opacity(0.06))
        )
        .shadow(color: .black.opacity(0.04), radius: 2, y: 1)
    }
}

private struct SortOnlyPanel: View {
    @Binding var sortMode: PlayersView.SortMode
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Sort")
                .font(.headline)
            Picker("Sort by", selection: $sortMode) {
                Text("Most Recent").tag(PlayersView.SortMode.mostRecent)
                Text("Oldest").tag(PlayersView.SortMode.oldest)
                Text("First Name").tag(PlayersView.SortMode.firstName)
                Text("Last Name").tag(PlayersView.SortMode.lastName)
                Text("Score").tag(PlayersView.SortMode.score)
                Text("Time").tag(PlayersView.SortMode.timeTaken)
            }
            .pickerStyle(.inline)
        }
    }
}

private struct ModeOnlyPanel: View {
    @Binding var modeFilter: PlayersView.ModeFilter
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Mode")
                .font(.headline)
            Picker("Mode", selection: $modeFilter) {
                ForEach(PlayersView.ModeFilter.allCases) { filter in
                    Text(filter.rawValue).tag(filter)
                }
            }
            .pickerStyle(.inline)
        }
    }
}

// PlayersPanel: presented from "All Players" chip (and the count/search button)
private struct PlayersPanel: View {
    @Binding var sortMode: PlayersView.SortMode
    @Binding var modeFilter: PlayersView.ModeFilter
    @Binding var showDuplicatesOnly: Bool

    var onResetAll: () -> Void
    var onExit: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Players")
                .font(.headline)

            // Duplicate toggle
            Toggle(isOn: $showDuplicatesOnly) {
                Label("Show duplicate names", systemImage: "rectangle.3.group.bubble.left")
            }
            .toggleStyle(.switch)

            // Sorting group
            VStack(alignment: .leading, spacing: 8) {
                Text("Sort by")
                    .font(.caption)
                    .foregroundColor(.secondary)
                Picker("Sort by", selection: $sortMode) {
                    Text("Most Recent").tag(PlayersView.SortMode.mostRecent)
                    Text("Oldest").tag(PlayersView.SortMode.oldest)
                    Text("First Name").tag(PlayersView.SortMode.firstName)
                    Text("Last Name").tag(PlayersView.SortMode.lastName)
                    Text("Score").tag(PlayersView.SortMode.score)
                    Text("Time").tag(PlayersView.SortMode.timeTaken)
                }
                .pickerStyle(.segmented)
            }

            // Mode group
            VStack(alignment: .leading, spacing: 8) {
                Text("Mode")
                    .font(.caption)
                    .foregroundColor(.secondary)
                Picker("Mode", selection: $modeFilter) {
                    ForEach(PlayersView.ModeFilter.allCases) { filter in
                        Text(filter.rawValue).tag(filter)
                    }
                }
                .pickerStyle(.segmented)
            }

            // Reset All button
            Button {
                onResetAll()
            } label: {
                Label("Reset All Filters", systemImage: "arrow.counterclockwise")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.bordered)

            Spacer(minLength: 6)

            Button {
                onExit()
            } label: {
                Label("Exit", systemImage: "chevron.down.circle")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .tint(.accentColor)
        }
    }
}

private struct SummaryChip: View {
    let text: String
    let icon: String

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: icon)
                .font(.caption)
            Text(text)
                .font(.caption.weight(.semibold))
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(
            Capsule(style: .continuous)
                .fill(Color(.secondarySystemBackground))
        )
        .overlay(
            Capsule(style: .continuous)
                .strokeBorder(.white.opacity(0.08))
        )
        .foregroundColor(.secondary)
    }
}

private struct FiltersSummaryView<ModeContent: View, SortContent: View, PlayersContent: View>: View {
    let modeText: String
    let sortText: String
    let duplicatesText: String
    let searchText: String?
    let countText: String

    @Binding var isModePopoverPresented: Bool
    @Binding var isSortPopoverPresented: Bool
    @Binding var isPlayersPopoverPresented: Bool

    let modeContent: () -> ModeContent
    let sortContent: () -> SortContent
    let playersContent: () -> PlayersContent

    @State private var openPlayersFromOtherButton = false

    init(
        modeText: String,
        sortText: String,
        duplicatesText: String,
        searchText: String?,
        countText: String,
        isModePopoverPresented: Binding<Bool>,
        isSortPopoverPresented: Binding<Bool>,
        isPlayersPopoverPresented: Binding<Bool>,
        @ViewBuilder modeContent: @escaping () -> ModeContent,
        @ViewBuilder sortContent: @escaping () -> SortContent,
        @ViewBuilder playersContent: @escaping () -> PlayersContent
    ) {
        self.modeText = modeText
        self.sortText = sortText
        self.duplicatesText = duplicatesText
        self.searchText = searchText
        self.countText = countText
        self._isModePopoverPresented = isModePopoverPresented
        self._isSortPopoverPresented = isSortPopoverPresented
        self._isPlayersPopoverPresented = isPlayersPopoverPresented
        self.modeContent = modeContent
        self.sortContent = sortContent
        self.playersContent = playersContent
    }

    var body: some View {
        HStack(spacing: 10) {
            HStack(spacing: 8) {
                Button { isModePopoverPresented = true } label: {
                    SummaryChip(text: modeText, icon: "gamecontroller")
                }
                .buttonStyle(.plain)
                .popover(isPresented: $isModePopoverPresented, attachmentAnchor: .rect(.bounds), arrowEdge: .bottom) {
                    modeContent()
                }

                Button { isSortPopoverPresented = true } label: {
                    SummaryChip(text: sortText, icon: "arrow.up.arrow.down")
                }
                .buttonStyle(.plain)
                .popover(isPresented: $isSortPopoverPresented, attachmentAnchor: .rect(.bounds), arrowEdge: .bottom) {
                    sortContent()
                }

                Button { isPlayersPopoverPresented = true } label: {
                    SummaryChip(text: duplicatesText, icon: "rectangle.3.group.bubble.left")
                }
                .buttonStyle(.plain)
                .popover(isPresented: $isPlayersPopoverPresented, attachmentAnchor: .rect(.bounds), arrowEdge: .bottom) {
                    playersContent()
                }

                if let search = searchText {
                    Button {
                        openPlayersFromOtherButton = true
                    } label: {
                        SummaryChip(text: search, icon: "magnifyingglass")
                    }
                    .buttonStyle(.plain)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .onChange(of: openPlayersFromOtherButton) { value in
                if value {
                    isPlayersPopoverPresented = true
                    DispatchQueue.main.async { openPlayersFromOtherButton = false }
                }
            }

            Button { openPlayersFromOtherButton = true } label: {
                HStack(spacing: 6) {
                    Text(countText)
                        .font(.caption.weight(.semibold))
                        .foregroundColor(.secondary)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(
                            Capsule(style: .continuous)
                                .fill(Color(.secondarySystemBackground))
                        )
                    Image(systemName: "chevron.up.chevron.down")
                        .font(.caption.bold())
                        .foregroundColor(.secondary)
                        .padding(.trailing, 2)
                }
            }
            .buttonStyle(.plain)
        }
        .padding(10)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(.ultraThinMaterial)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(.white.opacity(0.08))
        )
        .shadow(color: .black.opacity(0.06), radius: 4, y: 2)
        .accessibilityLabel("Show sort and filter options")
    }
}

struct PlayerEditSheet: View {
    @State var player: Player
    var onSave: (Player) -> Void
    var onCancel: () -> Void

    var body: some View {
        NavigationStack {
            Form {
                Section(header: Text("Player Info")) {
                    TextField("First Name", text: $player.firstName)
                    TextField("Last Name", text: $player.lastName)
                }
                Section(header: Text("Score & Time")) {
                    // Score is stored; visual score is derived from correct count in the list
                    Stepper(value: $player.score, in: 0...1000) {
                        Text("Score: \(player.score)")
                    }
                    TextField("Time Taken (seconds)", value: $player.timeTaken, format: .number)
                        .keyboardType(.decimalPad)
                }
                Section(header: Text("Correct Answers (comma separated))")) {
                    TextField("Correct Answers", text: Binding(
                        get: { player.correctAnswers.joined(separator: ", ") },
                        set: { player.correctAnswers = $0.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) } }
                    ))
                }
                Section(header: Text("Incorrect Answers (comma separated)")) {
                    TextField("Incorrect Answers", text: Binding(
                        get: { player.incorrectAnswers.joined(separator: ", ") },
                        set: { player.incorrectAnswers = $0.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) } }
                    ))
                }
            }
            .navigationTitle("Edit Player")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { onSave(player) }
                        .disabled(player.firstName.isEmpty || player.lastName.isEmpty)
                }
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { onCancel() }
                }
            }
        }
    }
}
