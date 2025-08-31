import SwiftUI

extension AdminSection {
    var title: String {
        switch self {
        case .gameSetup: return "Game Setup"
        case .players: return "Players"
        case .winners: return "Winners"
        case .statistics: return "Statistics"
        case .data: return "Data"
        case .options: return "Options"
        }
    }
    var description: String {
        switch self {
        case .gameSetup: return "Manage rides and scent boxes."
        case .players: return "View and manage players."
        case .winners: return "Review game winners."
        case .statistics: return "Game statistics and insights."
        case .data: return "Import/export data."
        case .options: return "Game options and branding."
        }
    }
}

struct AdminView: View {
    @Binding var branding: Branding
    @Binding var splitViewVisibility: NavigationSplitViewVisibility
    @EnvironmentObject var gameManager: GameManager
    @EnvironmentObject var statisticsManager: StatisticsManager
    @Environment(\.horizontalSizeClass) private var sizeClass
    @State private var selection: AdminSection = .gameSetup

    @State private var adminPIN: String = "1234"
    @State private var showLogoPicker = false
    var onExit: (() -> Void)? = nil

    private var isSidebarCompact: Bool {
        if let sizeClass = sizeClass {
            return sizeClass == .compact
        }
        return false
    }

    private var sidebarList: some View {
        // Sidebar with a scrollable list of sections and a fixed bottom Exit button
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(AdminSection.allCases) { section in
                        sidebarButton(for: section, compact: isSidebarCompact)
                    }
                }
                .padding(.vertical, 16)
                .padding(.horizontal, 6)
            }

            // Fixed bottom Exit button (no grey background)
            Button {
                onExit?()
            } label: {
                HStack(spacing: 12) {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 20, weight: .semibold))
                    Text("Exit")
                        .font(.system(size: 17, weight: .semibold))
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.vertical, 12)
                .padding(.horizontal, 14)
            }
            .buttonStyle(.plain)
            .padding(.horizontal, 6)
            .padding(.bottom, 10)
            .accessibilityLabel("Exit Admin Portal")
        }
    }

    var body: some View {
        NavigationSplitView {
            ZStack {
                sidebarList
            }
            .background(.ultraThinMaterial)
            .cornerRadius(24)
            .padding(8)
            .navigationTitle("Admin Portal")
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    // Logo button that triggers a popover from the logo itself
                    Button(action: { showLogoPicker.toggle() }) {
                        Group {
                            if branding == .attractionSource {
                                Image("attractionsource-icon-red")
                                    .resizable()
                                    .aspectRatio(contentMode: .fit)
                                    .frame(height: 40)
                            } else {
                                Image("towerstimes-icon-white")
                                    .resizable()
                                    .aspectRatio(contentMode: .fit)
                                    .frame(height: 40)
                            }
                        }
                    }
                    .buttonStyle(.plain)
                    .popover(isPresented: $showLogoPicker, attachmentAnchor: .rect(.bounds), arrowEdge: .top) {
                        // Image-only branding chooser
                        VStack(spacing: 12) {
                            HStack(spacing: 16) {
                                // Attraction Source
                                Button {
                                    branding = .attractionSource
                                    showLogoPicker = false
                                } label: {
                                    Image("attractionsource-icon-red")
                                        .resizable()
                                        .aspectRatio(contentMode: .fit)
                                        .frame(width: 72, height: 72)
                                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                                .stroke(branding == .attractionSource ? Color.accentColor : .clear, lineWidth: 3)
                                        )
                                }
                                .buttonStyle(.plain)
                                // TowersTimes
                                Button {
                                    branding = .towerstimes
                                    showLogoPicker = false
                                } label: {
                                    Image("towerstimes-icon-white")
                                        .resizable()
                                        .aspectRatio(contentMode: .fit)
                                        .frame(width: 72, height: 72)
                                        .background(Color.black.opacity(0.06)) // optional subtle contrast for white asset
                                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                                .stroke(branding == .towerstimes ? Color.accentColor : .clear, lineWidth: 3)
                                        )
                                }
                                .buttonStyle(.plain)
                            }
                            .padding(12)
                        }
                        .padding(.vertical, 6)
                        .padding(.horizontal, 8)
                        .frame(minWidth: 180)
                    }
                    .accessibilityLabel("Switch Branding")
                }
            }
        } detail: {
            VStack(spacing: 0) {
                Group {
                    switch selection {
                    case .gameSetup:
                        GameSetupView(scentBoxes: $gameManager.scentBoxes, rideLogos: $gameManager.rideLogos)
                            .environmentObject(gameManager)
                    case .players:
                        PlayersView(statisticsManager: statisticsManager)
                    case .winners:
                        WinnersView(players: statisticsManager.players)
                    case .statistics:
                        StatisticsView(statisticsManager: statisticsManager)
                    case .data:
                        DataView(gameManager: gameManager)
                    case .options:
                        OptionsView(
                            timerEnabled: $gameManager.timerEnabled,
                            timerDuration: $gameManager.timerDuration,
                            adminPIN: $adminPIN,
                            branding: $branding
                        )
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .padding()

                Divider()

                HStack {
                    // Contextual area: for Game Setup show a single Save button; other sections keep a menu
                    contextualControls
                    Spacer()
                    // Exit button removed from here; lives in the sidebar
                }
                .padding(.trailing, 12)
                .padding(.vertical, 8)
            }
        }
    }

    @ViewBuilder
    private var contextualControls: some View {
        switch selection {
        case .gameSetup:
            Button {
                gameManager.saveGameSetup()
            } label: {
                Label("Save", systemImage: "square.and.arrow.down")
            }
            .buttonStyle(.bordered)
            .keyboardShortcut("s", modifiers: [.command])
            .padding(.leading, 12)

        case .players, .winners, .statistics, .data, .options:
            toolbarTitleMenu
        }
    }

    private var toolbarTitleMenu: some View {
        Group {
            switch selection {
            case .gameSetup:
                EmptyView()
            case .players:
                // Do not render any menu or button for Players; this removes the grey blob.
                EmptyView()
            case .winners:
                Menu {
                    Button("Clear Winners") { /* WinnersView manages its own state */ }
                } label: {
                    Label("Actions", systemImage: "ellipsis.circle")
                }
                .buttonStyle(.bordered)
                .padding(.leading, 12)
            case .statistics:
                Menu {
                    Button("Refresh") { /* no-op for now */ }
                } label: {
                    Label("Actions", systemImage: "ellipsis.circle")
                }
                .buttonStyle(.bordered)
                .padding(.leading, 12)
            case .data:
                Menu {
                    Button("Save Setup") { gameManager.saveGameSetup() }
                        .keyboardShortcut("s", modifiers: [.command])
                    Button("Import") { /* open importer via DataView UI */ }
                        .keyboardShortcut("i", modifiers: [.command])
                    Button("Export") { /* open exporter via DataView UI */ }
                        .keyboardShortcut("e", modifiers: [.command, .shift])
                } label: {
                    Label("Actions", systemImage: "ellipsis.circle")
                }
                .buttonStyle(.bordered)
                .padding(.leading, 12)
            case .options:
                Menu {
                    Button("Toggle Timer") { gameManager.timerEnabled.toggle() }
                        .keyboardShortcut("t", modifiers: [.command])
                } label: {
                    Label("Actions", systemImage: "ellipsis.circle")
                }
                .buttonStyle(.bordered)
                .padding(.leading, 12)
            }
        }
    }

    private func sidebarButton(for section: AdminSection, compact: Bool) -> some View {
        Button(action: {
            selection = section
            if compact {
                splitViewVisibility = .detailOnly
            }
            collapseSidebarIfNeeded(isCompact: compact)
        }) {
            HStack(spacing: 14) {
                Image(systemName: iconName(for: section))
                    .font(.system(size: 22))
                    .foregroundColor(selection == section ? .accentColor : .secondary)
                    .frame(width: 32, height: 32)
                if !compact {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(section.title)
                            .font(.system(size: 18, weight: .semibold))
                            .foregroundColor(selection == section ? .accentColor : .primary)
                        Text(section.description)
                            .font(.system(size: 13))
                            .foregroundColor(.secondary)
                    }
                    Spacer(minLength: 0)
                } else {
                    Text(section.title)
                        .font(.system(size: 17, weight: .medium))
                        .foregroundColor(selection == section ? .accentColor : .primary)
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.right")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundColor(.secondary)
                }
            }
            .padding(.vertical, compact ? 5 : 8)
            .padding(.horizontal, compact ? 10 : 14)
            .contentShape(Rectangle())
        }
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(selection == section ? Color.secondary.opacity(0.17) : Color.clear)
        )
        .buttonStyle(.plain)
        .padding(.vertical, 2)
    }

    private func collapseSidebarIfNeeded(isCompact: Bool) {
        #if os(iOS)
        if isCompact {
            splitViewVisibility = .detailOnly
        }
        #endif
    }
}
