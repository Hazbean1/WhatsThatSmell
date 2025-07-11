import SwiftUI
// Also import the enum and helper for AdminSection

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
    @Environment(\.horizontalSizeClass) private var sizeClass
    @State private var selection: AdminSection = .gameSetup
    @State private var players: [Player] = []
    @State private var winners: [Winner] = []
    @State private var timerEnabled: Bool = true
    @State private var timerDuration: Double = 60
    @State private var gameMode: String = "Stage"
    @State private var adminPIN: String = "1234"
    @State private var showLogoPicker = false
    /// Closure to be called when exiting the admin screen.
    var onExit: (() -> Void)? = nil

    private var isSidebarCompact: Bool {
        if let sizeClass = sizeClass {
            return sizeClass == .compact
        }
        return false
    }

    private var sidebarList: some View {
        GeometryReader { geo in
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(AdminSection.allCases) { section in
                        sidebarButton(for: section, compact: isSidebarCompact)
                    }
                    Spacer()
                }
                .padding(.vertical, 16)
                .padding(.horizontal, 6)
            }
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
                    .sheet(isPresented: $showLogoPicker) {
                        BrandingPicker(branding: $branding)
                    }
                    .accessibilityLabel("Switch Branding")
                }
            }
        } detail: {
            VStack {
                Group {
                    switch selection {
                    case .gameSetup:
                        GameSetupView(scentBoxes: $gameManager.scentBoxes, rideLogos: $gameManager.rideLogos)
                    case .players:
                        PlayersView(players: $players)
                    case .winners:
                        WinnersView(players: $players, winners: $winners)
                    case .statistics:
                        StatisticsView(scentBoxes: $gameManager.scentBoxes, players: $players)
                    case .data:
                        DataView(gameManager: gameManager)
                    case .options:
                        OptionsView(timerEnabled: $timerEnabled, timerDuration: $timerDuration, gameMode: $gameMode, adminPIN: $adminPIN, branding: $branding)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .padding()

                Divider()

                // Exit Admin Screen Button
                HStack {
                    Spacer()
                    Button("Exit") {
                        onExit?()
                    }
                    .font(.headline)
                    .padding()
                }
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
