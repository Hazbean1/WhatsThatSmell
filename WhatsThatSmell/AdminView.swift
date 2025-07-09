import SwiftUI

fileprivate extension CodableColor {
    static let yellow = CodableColor(UIColor(.yellow))
    static let red = CodableColor(UIColor(.red))
    static let green = CodableColor(UIColor(.green))
    static let orange = CodableColor(UIColor(.orange))
    static let purple = CodableColor(UIColor(.purple))
}

enum AdminSection: String, CaseIterable, Identifiable {
    case gameSetup = "Game Setup"
    case players = "Players"
    case winners = "Winners"
    case statistics = "Statistics"
    case data = "Data"
    case options = "Options"
    var id: String { rawValue }
}

struct AdminView: View {
    @Binding var branding: Branding
    @EnvironmentObject var gameManager: GameManager
    @State private var selection: AdminSection?
    @State private var scentBoxes: [ScentBox] = []
    @State private var players: [Player] = []
    @State private var winners: [Winner] = []
    @State private var timerEnabled: Bool = true
    @State private var timerDuration: Double = 60
    @State private var gameMode: String = "Stage"
    @State private var adminPIN: String = "1234"
    @State private var showLogoPicker = false
    /// Closure to be called when exiting the admin screen.
    var onExit: (() -> Void)? = nil

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 0) {
                // Branding Switcher/Header
                HStack(spacing: 24) {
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
                    Text("Admin Portal")
                        .font(.largeTitle.bold())
                    Spacer()
                }
                .padding([.horizontal, .top])

                Divider()

                // Dashboard
                GeometryReader { geo in
                    let useCompact = geo.size.width < 800
                    let iconSize: CGFloat = useCompact ? 28 : 36
                    let textSize: Font = useCompact ? .footnote.weight(.medium) : .subheadline.weight(.medium)
                    let buttonSize = useCompact ? CGSize(width: 80, height: 92) : CGSize(width: 120, height: 120)

                    if useCompact {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 12) {
                                ForEach(AdminSection.allCases, id: \.self) { section in
                                    sectionButton(for: section, isSelected: selection == section, iconSize: iconSize, textSize: textSize, buttonSize: buttonSize)
                                }
                            }
                            .padding(.horizontal, 16)
                        }
                        .frame(height: buttonSize.height + 16)
                    } else {
                        HStack {
                            ForEach(AdminSection.allCases, id: \.self) { section in
                                sectionButton(for: section, isSelected: selection == section, iconSize: iconSize, textSize: textSize, buttonSize: buttonSize)
                            }
                        }
                    }
                }
                .padding(.vertical, 32)

                Divider()
                
                // Selected Section
                Group {
                    switch selection {
                    case .gameSetup:
                        GameSetupView(scentBoxes: $scentBoxes, rideLogos: $gameManager.rideLogos)
                    case .players:
                        PlayersView(players: $players)
                    case .winners:
                        WinnersView(players: $players, winners: $winners)
                    case .statistics:
                        StatisticsView(scentBoxes: $scentBoxes, players: $players)
                    case .data:
                        DataView(gameManager: gameManager)
                    case .options:
                        OptionsView(timerEnabled: $timerEnabled, timerDuration: $timerDuration, gameMode: $gameMode, adminPIN: $adminPIN, branding: $branding)
                    case .none:
                        Text("Select a section above to begin.")
                            .foregroundColor(.secondary)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .padding()
                
                Divider()
                
                // Exit Admin Screen Button
                HStack {
                    Spacer()
                    Button("Exit Admin Screen") {
                        // Call the exit closure if provided
                        onExit?()
                    }
                    .font(.headline)
                    .padding()
                }
            }
        }
    }

    func iconName(for section: AdminSection) -> String {
        switch section {
        case .gameSetup: return "rectangle.stack.fill.badge.plus"
        case .players: return "person.3.sequence.fill"
        case .winners: return "medal.fill"
        case .statistics: return "chart.bar.xaxis"
        case .data: return "arrow.up.arrow.down.square.fill"
        case .options: return "gearshape.2.fill"
        }
    }

    @ViewBuilder
    private func sectionButton(for section: AdminSection, isSelected: Bool, iconSize: CGFloat, textSize: Font, buttonSize: CGSize) -> some View {
        Button(action: { selection = section }) {
            VStack {
                Image(systemName: iconName(for: section))
                    .font(.system(size: iconSize, weight: .semibold))
                    .symbolRenderingMode(.hierarchical)
                    .foregroundStyle(.tint)
                    .frame(width: iconSize + 8, height: iconSize + 8)
                    .padding(.bottom, 4)
                Text(section.rawValue)
                    .font(textSize)
                    .multilineTextAlignment(.center)
            }
            .frame(width: buttonSize.width, height: buttonSize.height)
            .background(.thinMaterial)
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .stroke(Color.accentColor.opacity(isSelected ? 0.8 : 0.2), lineWidth: 2)
            )
            .shadow(color: Color.black.opacity(0.04), radius: 2, y: 1)
        }
        .buttonStyle(.plain)
    }
}

