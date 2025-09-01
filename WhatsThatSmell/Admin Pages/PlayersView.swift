import SwiftUI

struct PlayersView: View {
    @ObservedObject var statisticsManager: StatisticsManager

    @State private var sortMode: SortMode = .mostRecent
    @State private var isEditing = false
    @State private var searchText: String = ""
    @State private var selection = Set<UUID>()
    @State private var showDuplicatesOnly: Bool = false
    @State private var modeFilter: ModeFilter = .all

    // Inline editing states
    @State private var editingPlayerID: UUID? = nil
    @State private var editingDraft: Player? = nil

    // Per-chip popover presentation states
    @State private var showModePopover = false
    @State private var showSortPopover = false
    @State private var showPlayersPopover = false

    // Deletion confirmation state
    @State private var showDeleteConfirm = false
    @State private var pendingDeleteIDs: [UUID] = []

    private var rowAnimation: Animation {
        if #available(iOS 17.0, *) {
            return .snappy(duration: 0.32, extraBounce: 0.0)
        } else {
            return .easeInOut(duration: 0.32)
        }
    }
    private var expandAnimation: Animation {
        if #available(iOS 17.0, *) {
            return .snappy(duration: 0.34, extraBounce: 0.02)
        } else {
            return .easeInOut(duration: 0.34)
        }
    }

    enum SortMode: String, CaseIterable, Identifiable {
        case firstName, lastName, score, timeTaken, scorePercent, mostRecent, oldest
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
            return dedupedFilteredPlayers.sorted { $0.score > $1.score }
        case .timeTaken:
            return dedupedFilteredPlayers.sorted { ($0.timeTaken ?? .greatestFiniteMagnitude) < ($1.timeTaken ?? .greatestFiniteMagnitude) }
        case .scorePercent:
            return dedupedFilteredPlayers.sorted {
                percentScore(for: $0) > percentScore(for: $1)
            }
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

    private func percentScore(for player: Player) -> Double {
        let correct = player.correctAnswers.count
        let incorrect = player.incorrectAnswers.count
        let total = correct + incorrect
        guard total > 0 else { return 0.0 }
        return (Double(correct) / Double(total)) * 100.0
    }

    private var duplicateGroups: [(name: String, players: [Player])] {
        let groupedRaw = Dictionary(grouping: sortedPlayers, by: { "\($0.firstName) \($0.lastName)" })
            .filter { $0.value.count > 1 }

        let sortedNames = groupedRaw.keys.sorted { $0.localizedCaseInsensitiveCompare($1) == .orderedAscending }

        return sortedNames.map { key in
            let groupPlayers = groupedRaw[key] ?? []
            let groupSorted = groupPlayers.sorted {
                ($0.lastPlayedAt ?? .distantPast) > ($1.lastPlayedAt ?? .distantPast)
            }
            return (name: key, players: groupSorted)
        }
    }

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
        case .scorePercent: return "Score %"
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
            AdminPageHeader(
                icon: "person.3",
                title: "Players",
                description: "View and manage game players. Sort, edit, or review scores."
            )

            VStack(spacing: 10) {
                HStack(spacing: 10) {
                    Image(systemName: "magnifyingglass").foregroundColor(.secondary)
                    TextField("Search players by name", text: $searchText)
                        .textFieldStyle(.plain)
                        .autocorrectionDisabled()
                        .textInputAutocapitalization(.words)
                    if !searchText.isEmpty {
                        Button {
                            withAnimation(rowAnimation) {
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
                            onResetAll: { resetAllFilters() }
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

            Group {
                if showDuplicatesOnly {
                    if isEditing {
                        List(selection: $selection) { duplicatesListContent }
                    } else {
                        List { duplicatesListContent }
                    }
                } else {
                    if isEditing {
                        List(selection: $selection) { mainListContent }
                    } else {
                        List { mainListContent }
                    }
                }
            }
            .listStyle(.insetGrouped)
            .environment(\.editMode, .constant(isEditing ? .active : .inactive))
            .toolbar { bottomToolbar }
            .animation(rowAnimation, value: showDuplicatesOnly)
            .animation(rowAnimation, value: sortMode)
            .animation(rowAnimation, value: modeFilter)
            .animation(rowAnimation, value: searchText)
            .animation(rowAnimation, value: statisticsManager.players)
        }
        .alert(deleteDialogTitle, isPresented: $showDeleteConfirm) {
            Button("Delete", role: .destructive) {
                performPendingDelete()
            }
            Button("Cancel", role: .cancel) {
                pendingDeleteIDs.removeAll()
            }
        } message: {
            Text(deleteDialogMessage)
        }
    }

    // MARK: - List Content Builders

    @ViewBuilder
    private var mainListContent: some View {
        ForEach(sortedPlayers) { player in
            playerRow(for: player,
                      onEdit: {
                          withAnimation(expandAnimation) {
                              editingPlayerID = player.id
                              editingDraft = player
                          }
                      },
                      onDelete: {
                          requestDelete(ids: [player.id])
                      })
            .contentShape(Rectangle())

            if editingPlayerID == player.id, editingDraft != nil {
                InlinePlayerEditor(
                    player: Binding(
                        get: { editingDraft! },
                        set: { editingDraft = $0 }
                    ),
                    onSave: {
                        if let draft = editingDraft {
                            statisticsManager.updatePlayer(draft)
                        }
                        withAnimation(expandAnimation) {
                            collapseInlineEditor()
                        }
                    },
                    onCancel: {
                        withAnimation(expandAnimation) {
                            collapseInlineEditor()
                        }
                    }
                )
                .listRowSeparator(.hidden, edges: .all)
                .listRowBackground(Color(.tertiarySystemBackground))
                .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .onDelete { idx in
            let ids = idx.map { sortedPlayers[$0].id }
            requestDelete(ids: ids)
        }
    }

    @ViewBuilder
    private var duplicatesListContent: some View {
        if duplicateGroups.isEmpty {
            Text("No duplicate names found.")
                .foregroundColor(.secondary)
        } else {
            ForEach(duplicateGroups, id: \.name) { group in
                Section(header: Text(group.name)) {
                    ForEach(group.players) { player in
                        playerRow(for: player,
                                  onEdit: {
                                      withAnimation(expandAnimation) {
                                          editingPlayerID = player.id
                                          editingDraft = player
                                      }
                                  },
                                  onDelete: {
                                      requestDelete(ids: [player.id])
                                  })
                        .contentShape(Rectangle())

                        if editingPlayerID == player.id, editingDraft != nil {
                            InlinePlayerEditor(
                                player: Binding(
                                    get: { editingDraft! },
                                    set: { editingDraft = $0 }
                                ),
                                onSave: {
                                    if let draft = editingDraft {
                                        statisticsManager.updatePlayer(draft)
                                    }
                                    withAnimation(expandAnimation) {
                                        collapseInlineEditor()
                                    }
                                },
                                onCancel: {
                                    withAnimation(expandAnimation) {
                                        collapseInlineEditor()
                                    }
                                }
                            )
                            .listRowSeparator(.hidden, edges: .all)
                            .listRowBackground(Color(.tertiarySystemBackground))
                            .transition(.move(edge: .top).combined(with: .opacity))
                        }
                    }
                    .onDelete { idx in
                        let ids = idx.map { group.players[$0].id }
                        requestDelete(ids: ids)
                    }
                }
            }
        }
    }

    private func collapseInlineEditor() {
        editingPlayerID = nil
        editingDraft = nil
    }

    @ToolbarContentBuilder
    private var bottomToolbar: some ToolbarContent {
        ToolbarItemGroup(placement: .bottomBar) {
            Button {
                withAnimation(rowAnimation) {
                    isEditing.toggle()
                    if !isEditing {
                        selection.removeAll()
                    }
                }
            } label: {
                Label(isEditing ? "Done" : "Select", systemImage: isEditing ? "checkmark.circle" : "checkmark.circle.badge.plus")
            }

            Spacer()

            Menu {
                Picker("Sort by", selection: $sortMode) {
                    Label("Most Recent", systemImage: "clock.arrow.circlepath").tag(SortMode.mostRecent)
                    Label("Oldest", systemImage: "clock").tag(SortMode.oldest)
                    Divider()
                    Label("First Name", systemImage: "textformat.abc").tag(SortMode.firstName)
                    Label("Last Name", systemImage: "textformat.abc.dottedunderline").tag(SortMode.lastName)
                    Label("Score", systemImage: "rosette").tag(SortMode.score)
                    Label("Time", systemImage: "stopwatch").tag(SortMode.timeTaken)
                    Label("Score %", systemImage: "percent").tag(SortMode.scorePercent)
                }

                Menu("Mode") {
                    Picker("Mode", selection: $modeFilter) {
                        Text("All").tag(ModeFilter.all)
                        Text("Party").tag(ModeFilter.party)
                        Text("Stage").tag(ModeFilter.stage)
                    }
                }

                Toggle(isOn: $showDuplicatesOnly) {
                    Label("Show Duplicates", systemImage: "rectangle.3.group.bubble.left")
                }

                Button {
                    withAnimation(rowAnimation) {
                        resetAllFilters()
                    }
                } label: {
                    Label("Reset All Filters", systemImage: "arrow.counterclockwise")
                }
            } label: {
                Label("Sort & Filter", systemImage: "line.3.horizontal.decrease.circle")
            }

            Button {
                requestDelete(ids: Array(selection))
            } label: {
                Label("Delete Selected", systemImage: "trash")
            }
            .disabled(selection.isEmpty)
        }
    }

    @ViewBuilder
    private func playerRow(for player: Player, onEdit: @escaping () -> Void, onDelete: @escaping () -> Void) -> some View {
        PlayerRowView(
            player: player,
            onEdit: onEdit,
            onDelete: onDelete
        )
        .contextMenu {
            Button { onEdit() } label: { Label("Edit", systemImage: "pencil") }
            Button(role: .destructive) { onDelete() } label: { Label("Delete", systemImage: "trash") }
        }
        .swipeActions(edge: .leading, allowsFullSwipe: false) {
            Button { onEdit() } label: { Label("Edit", systemImage: "pencil") }
                .tint(.blue)
        }
        .swipeActions(edge: .trailing, allowsFullSwipe: true) {
            Button(role: .destructive) { onDelete() } label: { Label("Delete", systemImage: "trash") }
        }
    }

    private func requestDelete(ids: [UUID]) {
        showModePopover = false
        showSortPopover = false
        showPlayersPopover = false
        pendingDeleteIDs = ids
        showDeleteConfirm = true
    }

    private func numberWord(for n: Int) -> String {
        let small: [Int: String] = [
            0: "zero", 1: "one", 2: "two", 3: "three", 4: "four", 5: "five",
            6: "six", 7: "seven", 8: "eight", 9: "nine", 10: "ten",
            11: "eleven", 12: "twelve", 13: "thirteen", 14: "fourteen",
            15: "fifteen", 16: "sixteen", 17: "seventeen", 18: "eighteen",
            19: "nineteen", 20: "twenty", 30: "thirty", 40: "forty",
            50: "fifty", 60: "sixty", 70: "seventy", 80: "eighty", 90: "ninety"
        ]
        if let word = small[n] { return word }
        if n < 100 {
            let tens = (n / 10) * 10
            let ones = n % 10
            if let tensWord = small[tens], let onesWord = small[ones] {
                return "\(tensWord)-\(onesWord)"
            }
        }
        return "\(n)"
    }

    private var deleteDialogTitle: String {
        if pendingDeleteIDs.count <= 1 {
            return "Delete Entry?"
        } else {
            let countWord = numberWord(for: pendingDeleteIDs.count)
            return "Delete \(countWord) entries?"
        }
    }

    private var deleteDialogMessage: String {
        if pendingDeleteIDs.count <= 1 {
            return "You are about to delete this entry. Are you sure?"
        } else {
            let countWord = numberWord(for: pendingDeleteIDs.count)
            return "You are about to delete \(countWord) entries. Are you sure?"
        }
    }

    private func performPendingDelete() {
        let ids = pendingDeleteIDs
        pendingDeleteIDs.removeAll()
        for id in ids {
            if let p = statisticsManager.players.first(where: { $0.id == id }) {
                statisticsManager.removePlayer(p)
            }
            selection.remove(id)
        }
        if let editingID = editingPlayerID, ids.contains(editingID) {
            withAnimation(expandAnimation) {
                collapseInlineEditor()
            }
        }
    }
}

// MARK: - Single-line compact Player Row with aligned columns

private struct PlayerRowView: View {
    let player: Player
    var onEdit: () -> Void
    var onDelete: () -> Void

    private let nameColumnMinWidth: CGFloat = 220
    private let nameColumnMaxWidth: CGFloat = 380
    private let modeColumnWidth: CGFloat = 28
    private let entryDateColumnWidth: CGFloat = 180
    private let timeColumnWidth: CGFloat = 110
    private let tieBreakerColumnWidth: CGFloat = 150
    private let incorrectColumnWidth: CGFloat = 64
    private let correctColumnWidth: CGFloat = 64

    private var correctCount: Int { player.correctAnswers.count }
    private var incorrectCount: Int { player.incorrectAnswers.count }
    private var totalAnswered: Int { correctCount + incorrectCount }
    private var scorePercentText: String {
        guard totalAnswered > 0 else { return "0%" }
        let pct = (Double(correctCount) / Double(totalAnswered)) * 100.0
        return String(format: "%.0f%%", pct.rounded())
    }

    private var timeText: String? {
        guard let t = player.timeTaken else { return nil }
        return String(format: "%.1fs", t)
    }

    private var tieBreakerText: String {
        if let v = player.tieBreakerAnswer {
            if floor(v) == v {
                return String(format: "%.0f", v)
            } else {
                return String(format: "%.2f", v)
            }
        } else {
            return "—"
        }
    }

    private var modeIconName: String? {
        guard let mode = player.lastMode?.lowercased() else { return nil }
        switch mode {
        case "stage": return "theatermasks"
        case "party": return "music.mic"
        default: return nil
        }
    }

    private static let dayFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "EEE d MMM"
        return f
    }()
    private static let timeFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateStyle = .none
        f.timeStyle = .short
        return f
    }()

    private var entryDateText: String? {
        guard let date = player.lastPlayedAt else { return nil }
        let cal = Calendar.current
        if cal.isDateInToday(date) {
            let t = PlayerRowView.timeFormatter.string(from: date)
            return "Today, \(t)"
        } else {
            let d = PlayerRowView.dayFormatter.string(from: date)
            let t = PlayerRowView.timeFormatter.string(from: date)
            return "\(d), \(t)"
        }
    }

    var body: some View {
        HStack(spacing: 10) {
            Text("\(player.firstName) \(player.lastName)")
                .font(.body.weight(.semibold))
                .foregroundColor(.primary)
                .lineLimit(1)
                .truncationMode(.tail)
                .frame(minWidth: nameColumnMinWidth, maxWidth: nameColumnMaxWidth, alignment: .leading)

            Group {
                if let icon = modeIconName {
                    Image(systemName: icon)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .center)
                        .accessibilityLabel(Text(player.lastMode ?? ""))
                } else {
                    Color.clear.frame(maxWidth: .infinity, alignment: .center)
                }
            }
            .frame(width: modeColumnWidth, alignment: .center)

            Group {
                if let entry = entryDateText {
                    HStack(spacing: 6) {
                        Image(systemName: "calendar")
                            .foregroundColor(.secondary)
                        Text(entry)
                            .foregroundStyle(.secondary)
                            .font(.subheadline)
                            .lineLimit(1)
                            .truncationMode(.tail)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                } else {
                    Color.clear.frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .frame(width: entryDateColumnWidth, alignment: .leading)

            Group {
                if let t = timeText {
                    HStack(spacing: 6) {
                        Image(systemName: "stopwatch")
                            .foregroundColor(.secondary)
                        Text(t)
                            .foregroundStyle(.secondary)
                            .font(.subheadline)
                    }
                    .lineLimit(1)
                    .frame(maxWidth: .infinity, alignment: .leading)
                } else {
                    HStack(spacing: 6) {
                        Image(systemName: "stopwatch.slash")
                            .foregroundColor(.secondary)
                        Text("Untimed")
                            .foregroundStyle(.secondary)
                            .font(.subheadline)
                            .accessibilityLabel("Untimed game")
                    }
                    .lineLimit(1)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .frame(width: timeColumnWidth, alignment: .leading)

            // Tie-breaker + Score % column
            Group {
                HStack(spacing: 8) {
                    Image(systemName: "number")
                        .foregroundColor(.secondary)
                    Text(tieBreakerText)
                        .foregroundStyle(.secondary)
                        .font(.subheadline)
                    Divider().frame(height: 14)
                    Image(systemName: "percent")
                        .foregroundColor(.secondary)
                    Text(scorePercentText)
                        .foregroundStyle(.secondary)
                        .font(.subheadline)
                }
                .lineLimit(1)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(width: tieBreakerColumnWidth, alignment: .leading)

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

            Spacer(minLength: 4)
        }
        .padding(.vertical, 6)
        .padding(.trailing, 4)
    }
}

// MARK: - Panels

private struct SortOnlyPanel: View {
    @Binding var sortMode: PlayersView.SortMode
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Sort")
                .font(.headline)
                .foregroundColor(.primary)
            Picker("Sort by", selection: $sortMode) {
                Text("Most Recent").tag(PlayersView.SortMode.mostRecent)
                Text("Oldest").tag(PlayersView.SortMode.oldest)
                Text("First Name").tag(PlayersView.SortMode.firstName)
                Text("Last Name").tag(PlayersView.SortMode.lastName)
                Text("Score").tag(PlayersView.SortMode.score)
                Text("Time").tag(PlayersView.SortMode.timeTaken)
                Text("Score %").tag(PlayersView.SortMode.scorePercent)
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
                .foregroundColor(.primary)
            Picker("Mode", selection: $modeFilter) {
                ForEach(PlayersView.ModeFilter.allCases) { filter in
                    Text(filter.rawValue).tag(filter)
                }
            }
            .pickerStyle(.inline)
        }
    }
}

private struct PlayersPanel: View {
    @Binding var sortMode: PlayersView.SortMode
    @Binding var modeFilter: PlayersView.ModeFilter
    @Binding var showDuplicatesOnly: Bool

    var onResetAll: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Players")
                .font(.headline)
                .foregroundColor(.primary)

            Toggle(isOn: $showDuplicatesOnly) {
                Label("Show duplicate names", systemImage: "rectangle.3.group.bubble.left")
            }
            .toggleStyle(.switch)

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
                    Text("Score %").tag(PlayersView.SortMode.scorePercent)
                }
                .pickerStyle(.segmented)
            }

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

            Button {
                onResetAll()
            } label: {
                Label("Reset All Filters", systemImage: "arrow.counterclockwise")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.bordered)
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

// MARK: - Inline Editor

private struct InlinePlayerEditor: View {
    @EnvironmentObject var gameManager: GameManager
    @Binding var player: Player
    var onSave: () -> Void
    var onCancel: () -> Void

    @State private var availableBoxes: [String] = []
    @State private var correctSet: Set<String> = []
    @State private var incorrectSet: Set<String> = []
    @State private var playedDate: Date = Date()
    @State private var modeSelection: String = "Party"
    @State private var isTimed: Bool = false
    @State private var minutes: Int = 0
    @State private var seconds: Int = 0
    @State private var lastNonNilTimeTaken: TimeInterval? = nil

    // Tie-breaker editing
    @State private var tieBreakerAnswerText: String = ""

    private var defaultBoxes: [String] { ["Box One", "Box Two", "Box Three", "Box Four"] }
    private var initialBoxUniverse: [String] {
        let fromGame = gameManager.scentBoxes.map { $0.label }.filter { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
        let union = Set(player.correctAnswers + player.incorrectAnswers)
        let history = Array(union).sorted()
        let base = fromGame.isEmpty ? defaultBoxes : fromGame
        var linked = LinkedHashSet(base + history + defaultBoxes)
        return linked.elements
    }
    private var derivedScore: Int { correctSet.count }

    private var orderedBoxLabels: [String] {
        let setupOrder = gameManager.scentBoxes.map { $0.label }
        let extras = availableBoxes.filter { !setupOrder.contains($0) }
        return setupOrder + extras
    }

    enum BoxStatus: Int, CaseIterable, Identifiable {
        case neutral = 0, correct, incorrect
        var id: Int { rawValue }
    }
    private func status(for label: String) -> BoxStatus {
        if correctSet.contains(label) { return .correct }
        if incorrectSet.contains(label) { return .incorrect }
        return .neutral
    }
    private func setStatus(_ s: BoxStatus, for label: String) {
        switch s {
        case .neutral:
            correctSet.remove(label); incorrectSet.remove(label)
        case .correct:
            correctSet.insert(label); incorrectSet.remove(label)
        case .incorrect:
            incorrectSet.insert(label); correctSet.remove(label)
        }
    }

    private var headerSubtitle: String {
        let timeText: String = {
            if !isTimed { return "Untimed" }
            let total = minutes * 60 + seconds
            let mm = total / 60
            let ss = total % 60
            return String(format: "%d:%02d", mm, ss)
        }()
        return "\(modeSelection) • \(timeText)"
    }

    var body: some View {
        VStack(spacing: 10) {
            // Header
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(player.firstName) \(player.lastName)")
                        .font(.headline)
                        .foregroundColor(.primary)
                    Text(headerSubtitle)
                        .font(.footnote)
                        .foregroundColor(.secondary)
                }
                Spacer()
                HStack(spacing: 8) {
                    Button("Cancel") { onCancel() }
                        .buttonStyle(.bordered)
                        .controlSize(.small)

                    Button("Save") { applyEditsAndSave() }
                        .buttonStyle(.borderedProminent)
                        .controlSize(.small)
                        .disabled(player.firstName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ||
                                  player.lastName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
            .padding(.horizontal, 4)
            .padding(.top, 4)

            // Section: Player
            sectionCard(title: "Player") {
                VStack(alignment: .leading, spacing: 10) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("First Name").font(.subheadline.weight(.semibold)).foregroundColor(.secondary)
                        TextField("First Name", text: $player.firstName)
                            .textFieldStyle(.roundedBorder)
                            .textInputAutocapitalization(.words)
                            .autocorrectionDisabled()
                    }
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Last Name").font(.subheadline.weight(.semibold)).foregroundColor(.secondary)
                        TextField("Last Name", text: $player.lastName)
                            .textFieldStyle(.roundedBorder)
                            .textInputAutocapitalization(.words)
                            .autocorrectionDisabled()
                    }
                }
            }

            // Section: Mode & Date
            sectionCard(title: "Mode & Date") {
                VStack(alignment: .leading, spacing: 10) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Mode").font(.subheadline.weight(.semibold)).foregroundColor(.secondary)
                        Picker("", selection: $modeSelection) {
                            Text("Party").tag("Party")
                            Text("Stage").tag("Stage")
                        }
                        .pickerStyle(.segmented)
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        Text("Played Date").font(.subheadline.weight(.semibold)).foregroundColor(.secondary)
                        DatePicker("", selection: $playedDate, displayedComponents: [.date, .hourAndMinute])
                            .datePickerStyle(.compact)
                            .labelsHidden()
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
            }

            // Section: Timer
            sectionCard(title: "Timer") {
                VStack(alignment: .leading, spacing: 10) {
                    Toggle("Timed", isOn: $isTimed)
                        .onChange(of: isTimed) { _, newValue in
                            if newValue {
                                if let prev = lastNonNilTimeTaken, prev > 0 {
                                    let total = Int(prev)
                                    minutes = max(0, total / 60)
                                    seconds = max(0, total % 60)
                                    player.timeTaken = prev
                                } else {
                                    let fallback = Int(gameManager.timerDuration)
                                    let defaultSeconds = (fallback > 0) ? fallback : 60
                                    minutes = defaultSeconds / 60
                                    seconds = defaultSeconds % 60
                                    player.timeTaken = Double(defaultSeconds)
                                    lastNonNilTimeTaken = player.timeTaken
                                }
                            } else {
                                if let current = player.timeTaken, current > 0 {
                                    lastNonNilTimeTaken = current
                                }
                                player.timeTaken = nil
                            }
                        }

                    if isTimed {
                        HStack {
                            Picker("Minutes", selection: $minutes) {
                                ForEach(0...59, id: \.self) { m in
                                    Text("\(m) min").tag(m)
                                }
                            }
                            .pickerStyle(.wheel)
                            .frame(maxWidth: 120, maxHeight: 110)
                            .clipped()

                            Picker("Seconds", selection: $seconds) {
                                ForEach(0...59, id: \.self) { s in
                                    Text("\(s) sec").tag(s)
                                }
                            }
                            .pickerStyle(.wheel)
                            .frame(maxWidth: 120, maxHeight: 110)
                            .clipped()

                            Spacer()
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .onChange(of: minutes) { _, _ in syncTimeTakenFromWheels() }
                        .onChange(of: seconds) { _, _ in syncTimeTakenFromWheels() }
                    } else {
                        Text("Untimed")
                            .foregroundColor(.secondary)
                    }
                }
            }

            // Section: Tie Breaker
            sectionCard(title: "Tie Breaker") {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Answer (number)")
                        .font(.subheadline.weight(.semibold))
                        .foregroundColor(.secondary)
                    TextField("e.g. 1829", text: $tieBreakerAnswerText)
                        .keyboardType(.decimalPad)
                        .textFieldStyle(.roundedBorder)
                    Text("Enter a numeric answer. Decimals allowed.")
                        .font(.footnote)
                        .foregroundColor(.secondary)
                }
            }

            // Section: Score
            sectionCard(title: "Score") {
                HStack(spacing: 8) {
                    Image(systemName: "checkmark.circle.fill").foregroundColor(.green)
                    Text("\(derivedScore)")
                        .font(.system(size: 24, weight: .bold, design: .rounded))
                        .foregroundColor(.primary)
                    Text("correct")
                        .foregroundColor(.secondary)
                    Spacer()
                }
                .padding(.vertical, 2)
                Text("Score is derived from the count of Correct boxes.")
                    .font(.footnote)
                    .foregroundColor(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }

            // Section: Boxes Result
            sectionCard(title: "Boxes Result") {
                let leftLabelWidth: CGFloat = 120
                let statusWidth: CGFloat = 60
                let colSpacing: CGFloat = 8

                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: colSpacing) {
                        Text("Box")
                            .font(.subheadline.weight(.semibold))
                            .foregroundColor(.secondary)
                            .frame(width: leftLabelWidth, alignment: .leading)

                        HStack(spacing: colSpacing) {
                            Text("Correct")
                                .font(.subheadline.weight(.semibold))
                                .foregroundColor(.secondary)
                                .frame(maxWidth: .infinity, alignment: .leading)
                            Text("Selected")
                                .font(.subheadline.weight(.semibold))
                                .foregroundColor(.secondary)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)

                        Text("Status")
                            .font(.subheadline.weight(.semibold))
                            .foregroundColor(.secondary)
                            .frame(width: statusWidth, alignment: .center)
                    }
                    .padding(.vertical, 2)

                    Divider().opacity(0.2)

                    VStack(spacing: 6) {
                        ForEach(orderedBoxLabels, id: \.self) { label in
                            let correctText = player.lastBoxSnapshot?[label] ?? "(Unknown)"
                            let pickedText = player.lastPickedRides?[label] ?? "(Unknown)"

                            HStack(spacing: colSpacing) {
                                Text(label)
                                    .font(.body.weight(.semibold))
                                    .foregroundColor(.primary)
                                    .lineLimit(1)
                                    .truncationMode(.tail)
                                    .frame(width: leftLabelWidth, alignment: .leading)

                                HStack(spacing: colSpacing) {
                                    Text(correctText)
                                        .foregroundColor(.secondary)
                                        .lineLimit(1)
                                        .truncationMode(.tail)
                                        .frame(maxWidth: .infinity, alignment: .leading)

                                    Text(pickedText)
                                        .foregroundColor(.secondary)
                                        .lineLimit(1)
                                        .truncationMode(.tail)
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)

                                StatusIconControl(
                                    status: status(for: label),
                                    setStatus: { setStatus($0, for: label) }
                                )
                                .frame(width: statusWidth, alignment: .center)
                            }
                            .padding(.vertical, 6)
                            .padding(.horizontal, 8)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .fill(Color(.secondarySystemBackground))
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .stroke(.white.opacity(0.06))
                            )
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }

            // Bottom action row
            HStack(spacing: 8) {
                Spacer()
                Button("Cancel") { onCancel() }
                    .buttonStyle(.bordered)
                    .controlSize(.small)

                Button("Save") { applyEditsAndSave() }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.small)
                    .disabled(player.firstName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ||
                              player.lastName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
            .padding(.top, 2)
        }
        .padding(.vertical, 8)
        .padding(.horizontal, 8)
        .background(Color.clear)
        .onAppear {
            correctSet = Set(player.correctAnswers)
            incorrectSet = Set(player.incorrectAnswers).subtracting(correctSet)
            availableBoxes = initialBoxUniverse

            if let m = player.lastMode, !m.isEmpty {
                modeSelection = (m.lowercased() == "stage") ? "Stage" : "Party"
            } else {
                modeSelection = "Party"
            }

            playedDate = player.lastPlayedAt ?? Date()

            lastNonNilTimeTaken = player.timeTaken
            if let t = player.timeTaken, t > 0 {
                isTimed = true
                let total = Int(t)
                minutes = total / 60
                seconds = total % 60
            } else {
                isTimed = false
                minutes = 0
                seconds = 0
            }

            if let v = player.tieBreakerAnswer {
                tieBreakerAnswerText = floor(v) == v ? String(format: "%.0f", v) : String(v)
            } else {
                tieBreakerAnswerText = ""
            }
        }
    }

    private func sectionCard<Content: View>(title: String, @ViewBuilder content: () -> Content) -> some View {
        GroupBox {
            VStack(alignment: .leading, spacing: 8) {
                content()
            }
        } label: {
            Text(title)
                .font(.headline)
        }
        .groupBoxStyle(.automatic)
    }

    private func syncTimeTakenFromWheels() {
        let total = minutes * 60 + seconds
        if isTimed {
            let clamped = Double(max(0, total))
            player.timeTaken = clamped
            lastNonNilTimeTaken = clamped
        }
    }

    private func applyEditsAndSave() {
        player.correctAnswers = Array(correctSet).sorted()
        player.incorrectAnswers = Array(incorrectSet).sorted()
        player.score = derivedScore
        player.lastMode = modeSelection
        player.lastPlayedAt = playedDate
        if isTimed {
            let total = minutes * 60 + seconds
            let clamped = Double(max(0, total))
            player.timeTaken = clamped
            lastNonNilTimeTaken = clamped
        } else {
            player.timeTaken = nil
        }
        let trimmed = tieBreakerAnswerText.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            player.tieBreakerAnswer = nil
        } else if let v = Double(trimmed) {
            player.tieBreakerAnswer = v
        }
        onSave()
    }
}

// Simple stable-order set wrapper to keep insertion order for our chip universe
private struct LinkedHashSet<Element: Hashable> {
    private var order: [Element] = []
    private var set: Set<Element> = []
    init(_ elements: [Element] = []) {
        for e in elements {
            insert(e)
        }
    }
    mutating func insert(_ element: Element) {
        if !set.contains(element) {
            set.insert(element)
            order.append(element)
        }
    }
    var elements: [Element] { order }
}

// StatusIconControl stays the same as your file
private struct StatusIconControl: View {
    let status: InlinePlayerEditor.BoxStatus
    let setStatus: (InlinePlayerEditor.BoxStatus) -> Void

    private func iconColor(for button: InlinePlayerEditor.BoxStatus, isSelected: Bool) -> Color {
        if !isSelected { return .secondary }
        switch button {
        case .correct: return .green
        case .incorrect: return .red
        case .neutral: return .primary
        }
    }

    var body: some View {
        HStack(spacing: 10) {
            Button {
                setStatus(.correct)
            } label: {
                Image(systemName: "checkmark.circle.fill")
                    .foregroundColor(iconColor(for: .correct, isSelected: status == .correct))
            }
            .buttonStyle(.plain)

            Button {
                setStatus(.neutral)
            } label: {
                Image(systemName: "circle")
                    .foregroundColor(iconColor(for: .neutral, isSelected: status == .neutral))
            }
            .buttonStyle(.plain)

            Button {
                setStatus(.incorrect)
            } label: {
                Image(systemName: "xmark.circle.fill")
                    .foregroundColor(iconColor(for: .incorrect, isSelected: status == .incorrect))
            }
            .buttonStyle(.plain)
        }
        .font(.system(size: 18, weight: .semibold))
    }
}
