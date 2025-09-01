import SwiftUI
import Combine
import Foundation
import UniformTypeIdentifiers

// MARK: - Typed drag & drop payload

struct RideCardPayload: Codable, Transferable {
    let id: UUID

    static var transferRepresentation: some TransferRepresentation {
        CodableRepresentation(contentType: UTType(exportedAs: "com.whats-that-smell.ride-card-id"))
    }
}

// MARK: - Animated background extracted to simplify type-checking

private struct BackgroundPlasmaView: View {
    let timerEnabled: Bool
    let timerDuration: Double
    let rotationStartDate: Date
    let colors: [Color]

    var body: some View {
        TimelineView(.periodic(from: .now, by: 0.1)) { context in
            Canvas(rendersAsynchronously: true) { gc, size in
                let rotationPeriod: Double = timerEnabled ? max(0.1, timerDuration) : 60.0
                let elapsed: TimeInterval = context.date.timeIntervalSince(rotationStartDate)
                let progress: Double = (elapsed.truncatingRemainder(dividingBy: rotationPeriod)) / rotationPeriod
                let angle: Double = 2 * .pi * progress

                // Precompute positions
                let r: CGFloat = 0.8
                let unitX: CGFloat = 0.5 + r * CGFloat(cos(angle))
                let unitY: CGFloat = 0.5 + r * CGFloat(sin(angle))

                // Rect + path
                let rect = CGRect(origin: .zero, size: size)
                let path = Path(rect)

                // Center point
                let centerPoint = CGPoint(x: unitX * size.width, y: unitY * size.height)

                // Shading
                let shading = GraphicsContext.Shading.radialGradient(
                    Gradient(colors: colors),
                    center: centerPoint,
                    startRadius: 0,
                    endRadius: max(size.width, size.height)
                )

                gc.fill(path, with: shading)
            }
            .ignoresSafeArea()
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
    }
}

// MARK: - Gentle heartbeat glow

private struct GlowPulse: ViewModifier {
    var active: Bool
    var cornerRadius: CGFloat
    @State private var pulse: Bool = false

    func body(content: Content) -> some View {
        content
            .overlay(
                ZStack {
                    if active {
                        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                            .stroke(Color.accentColor.opacity(0.9), lineWidth: 3)
                            .blur(radius: 1.5)
                            .opacity(pulse ? 0.85 : 0.45)
                            .animation(
                                .easeInOut(duration: 1.1).repeatForever(autoreverses: true),
                                value: pulse
                            )
                    }
                }
            )
            .onAppear {
                if active { pulse = true }
            }
            .onChange(of: active) { newValue in
                if newValue {
                    pulse = true
                } else {
                    pulse = false
                }
            }
    }
}

private extension View {
    func glowPulse(active: Bool, cornerRadius: CGFloat) -> some View {
        self.modifier(GlowPulse(active: active, cornerRadius: cornerRadius))
    }
}

// [All your existing nested views unchanged up to GamePlayView declaration]

struct GamePlayView: View {
    @EnvironmentObject var gameManager: GameManager
    @EnvironmentObject var statisticsManager: StatisticsManager
    
    // Stubs for undo/reset logic
    @State private var canUndo: Bool = false
    @State private var canReset: Bool = true
    @State private var showSubmitConfirm: Bool = false
    @State private var timerValue: Int = 60

    // Rotation baseline for Timeline/Canvas
    @State private var rotationStartDate: Date = Date()
    
    @State private var recentRideLogoIDs: [UUID] = []
    @State private var nextGradientColorSlot: Int = 0
    @State private var gradientColors: [Color] = [.accentColor, Color(.systemBackground)]

    // Shuffle ride logos once on appear and store here for usage in the UI
    @State private var shuffledRideLogos: [RideLogo] = []

    // Selection and assignments
    @State private var selectedCardID: UUID? = nil
    @State private var selectedBoxID: UUID? = nil
    @State private var cardAssignments: [UUID: UUID] = [:] // [boxID: cardID]

    // Fixed size caches
    @State private var fixedCardHeight: CGFloat? = nil
    @State private var fixedCardWidth: CGFloat? = nil

    // Move history struct for undo support
    struct MoveRecord {
        let previousAssignments: [UUID: UUID]
        let description: String
    }
    @State private var moveHistory: [MoveRecord] = []
    
    // Submission result and timing
    @State private var showResult: Bool = false
    @State private var resultSummary: SubmissionResult? = nil
    @State private var startTime: Date? = nil
    
    // Party mode full screen presentation
    @State private var showPartyFullScreen: Bool = false

    // Tie-breaker sheet states
    @State private var showTieBreakerSheet: Bool = false
    @State private var tieBreakerInputText: String = ""
    @State private var pendingSubmission: SubmissionResult? = nil
    
    private var cardsPerRow: Int {
        #if os(iOS)
        if UIDevice.current.userInterfaceIdiom == .pad, let name = UIDevice.current.modelIdentifier?.lowercased() {
            if name.contains("ipadmini") { return 6 }
        }
        #endif
        return 7
    }

    struct SubmissionResult {
        let score: Int
        let total: Int
        let correct: [UUID]
        let incorrect: [UUID]
        let timeTaken: TimeInterval?
        let boxResults: [(ScentBox, RideLogo?, Bool)]
    }
    
    // MARK: - Layout Calculation Extracted Properties
    private var layout: LayoutValues {
        LayoutValues(
            shuffledRideLogos: shuffledRideLogos,
            cardsPerRow: cardsPerRow,
            fixedCardHeight: fixedCardHeight,
            fixedCardWidth: fixedCardWidth
        )
    }
    
    private struct LayoutValues {
        let rideRows: Int
        let rowSpacing: CGFloat
        let splitIndex: Int
        let row1HasLabel: Bool
        let row2HasLabel: Bool
        let cardHeight: CGFloat
        let cardWidth: CGFloat
        let cardCornerRadius: CGFloat
        let cardLabelHeightScaled: CGFloat
        let scentCardLabelHeightScaled: CGFloat
        let fixedHeight: CGFloat
        let fixedWidth: CGFloat
        
        init(shuffledRideLogos: [RideLogo], cardsPerRow: Int, fixedCardHeight: CGFloat?, fixedCardWidth: CGFloat?) {
            let topBarHeight: CGFloat = 40
            let scentBoxHeight: CGFloat = 210
            let rowHeight: CGFloat = 180
            var rowSpacing: CGFloat = shuffledRideLogos.count > cardsPerRow ? 18 : 0
            let rideRows = shuffledRideLogos.count <= cardsPerRow ? 1 : 2
            let scentCardLabelHeight: CGFloat = 26
            let rideCardLabelHeight: CGFloat = 22
            let splitIndex = min(cardsPerRow, shuffledRideLogos.count)
            let row1 = shuffledRideLogos.prefix(splitIndex)
            let row2 = shuffledRideLogos.suffix(shuffledRideLogos.count - splitIndex)
            let row1HasLabel: Bool
            let row2HasLabel: Bool
            if rideRows == 2 {
                row1HasLabel = row1.contains(where: { $0.showName })
                row2HasLabel = row2.contains(where: { $0.showName })
            } else {
                row1HasLabel = shuffledRideLogos.contains(where: { $0.showName })
                row2HasLabel = false
            }

            let availableHeight: CGFloat = UIScreen.main.bounds.height
            let availableWidth: CGFloat = UIScreen.main.bounds.width
            let scentLabelBlock = scentBoxHeight + scentCardLabelHeight
            let bottomSpacer: CGFloat = 16
            let rideDeckHeight = CGFloat(rideRows) * rowHeight + CGFloat(rideRows - 1) * rowSpacing
            let rideLabelHeights: CGFloat = (row1HasLabel ? rideCardLabelHeight : 0) + (row2HasLabel ? rideCardLabelHeight : 0)
            let extraSpacingForLabels: CGFloat = (row1HasLabel || row2HasLabel) ? rowSpacing : 0
            let neededHeight = topBarHeight + scentLabelBlock + rowSpacing + rideDeckHeight + rideLabelHeights + extraSpacingForLabels + bottomSpacer
            let scale = min(1, availableHeight / neededHeight)
            
            let smallScreen = availableWidth < 390 || availableHeight < 700
            if smallScreen {
                rowSpacing = 10
                let cardWidthCandidate = 120 * scale
                let cardHeightCandidate = min(scentBoxHeight * scale, 170)
                let cardCornerRadiusCandidate = max(16, 24 * (cardHeightCandidate / 180))
                self.rowSpacing = rowSpacing
                self.cardWidth = cardWidthCandidate
                self.cardHeight = cardHeightCandidate
                self.cardCornerRadius = cardCornerRadiusCandidate
                self.cardLabelHeightScaled = rideCardLabelHeight * scale
                self.scentCardLabelHeightScaled = scentCardLabelHeight * scale
                self.fixedHeight = fixedCardHeight ?? cardHeightCandidate
                self.fixedWidth = fixedCardWidth ?? cardWidthCandidate
                self.rideRows = rideRows
                self.splitIndex = splitIndex
                self.row1HasLabel = row1HasLabel
                self.row2HasLabel = row2HasLabel
            } else {
                let cardHeight = scentBoxHeight * scale
                let cardWidth = 160 * scale
                let cardCornerRadius = 24 * (cardHeight / 180)
                let cardLabelHeightScaled = rideCardLabelHeight * scale
                let scentCardLabelHeightScaled = scentCardLabelHeight * scale
                self.rideRows = rideRows
                self.rowSpacing = rowSpacing
                self.splitIndex = splitIndex
                self.row1HasLabel = row1HasLabel
                self.row2HasLabel = row2HasLabel
                self.cardHeight = cardHeight
                self.cardWidth = cardWidth
                self.cardCornerRadius = cardCornerRadius
                self.cardLabelHeightScaled = cardLabelHeightScaled
                self.scentCardLabelHeightScaled = scentCardLabelHeightScaled
                self.fixedHeight = fixedCardHeight ?? cardHeight
                self.fixedWidth = fixedCardWidth ?? cardWidth
            }
        }
    }

    var body: some View {
        ZStack {
            // Extracted animated background
            BackgroundPlasmaView(
                timerEnabled: gameManager.timerEnabled,
                timerDuration: gameManager.timerDuration,
                rotationStartDate: rotationStartDate,
                colors: gradientColors
            )

            Rectangle()
                .fill(.ultraThinMaterial)
                .ignoresSafeArea()

            mainGameLayout()
        }
        // Background tap to clear selection
        .contentShape(Rectangle())
        .onTapGesture {
            withAnimation(.easeInOut(duration: 0.2)) {
                selectedCardID = nil
                selectedBoxID = nil
            }
        }
        .overlay(alignment: .bottom) {
            bottomControlsOverlay()
        }
        .onAppear {
            timerValue = Int(gameManager.timerDuration)
            if shuffledRideLogos.isEmpty {
                shuffledRideLogos = gameManager.rideLogos.shuffled()
            }
            if recentRideLogoIDs.isEmpty {
                recentRideLogoIDs = Array(shuffledRideLogos.prefix(3).map { $0.id })
                nextGradientColorSlot = 0
            }
            rotationStartDate = Date()
            canUndo = !moveHistory.isEmpty
            canReset = !cardAssignments.isEmpty
            startTime = Date()
            updateGradientColors()
        }
        .task(id: gameManager.timerEnabled ? gameManager.timerDuration : 0) {
            guard gameManager.timerEnabled else { return }
            timerValue = Int(gameManager.timerDuration)
            while timerValue > 0 {
                try? await Task.sleep(for: .seconds(1))
                if Task.isCancelled { return }
                timerValue -= 1
            }
            submit()
        }
        .fullScreenCover(isPresented: $showPartyFullScreen) {
            if let result = resultSummary {
                PartyResultsFullScreenView(
                    score: result.score,
                    total: result.total,
                    timeTaken: result.timeTaken,
                    boxResults: result.boxResults,
                    onFinish: {
                        showPartyFullScreen = false
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.20) {
                            gameManager.currentView = .home
                        }
                    },
                    recordStats: {},
                    mode: gameManager.gameMode
                )
            } else {
                Color.clear.ignoresSafeArea()
            }
        }
        .sheet(isPresented: $showTieBreakerSheet) {
            NavigationStack {
                VStack(alignment: .leading, spacing: 16) {
                    Text(gameManager.tieBreakerQuestion)
                        .font(.headline)
                    TextField("Enter your answer (number)", text: $tieBreakerInputText)
                        .keyboardType(.decimalPad)
                        .textFieldStyle(.roundedBorder)
                    Text("Any numeric answer is accepted. Decimals allowed.")
                        .foregroundColor(.secondary)
                        .font(.footnote)
                    Spacer()
                }
                .padding()
                .navigationTitle("Tie Breaker")
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Skip") {
                            finalizeSubmission(tieBreakerAnswer: nil)
                            showTieBreakerSheet = false
                        }
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Submit") {
                            let trimmed = tieBreakerInputText.trimmingCharacters(in: .whitespacesAndNewlines)
                            let value = Double(trimmed)
                            finalizeSubmission(tieBreakerAnswer: value)
                            showTieBreakerSheet = false
                        }
                    }
                }
            }
            .modifier(TieBreakerSheetPresentationStyling())
        }
        // Background drop to unassign (iOS 16+ gated in the modifier)
        .modifier(BackgroundUnassignDropTarget { payloadID in
            if let sourceBox = cardAssignments.first(where: { $0.value == payloadID })?.key {
                moveHistory.append(MoveRecord(previousAssignments: cardAssignments, description: "Drop to background (unassign)"))
                withAnimation(.easeInOut(duration: 0.28)) {
                    cardAssignments[sourceBox] = nil
                    cardAssignments.removeValue(forKey: sourceBox)
                }
                canUndo = true
                canReset = !cardAssignments.isEmpty
            }
        })
    }
    
    // MARK: - View Section Builders
    private func topBarView() -> some View {
        HStack {
            Spacer()
            if gameManager.timerEnabled {
                HStack(spacing: 6) {
                    Image(systemName: "timer").font(.system(size: 19)).foregroundColor(.accentColor)
                    Text(timerString)
                        .font(.headline.monospacedDigit())
                        .foregroundColor(.accentColor)
                        .minimumScaleFactor(0.7)
                }
                .padding(.trailing, 4)
            }
        }
        .frame(height: 40)
        .padding(.top, 6)
        .padding(.horizontal)
    }
    
    private func mainGameLayout() -> some View {
        GeometryReader { (geo: GeometryProxy) in
            VStack(spacing: 0) {
                topBarView()
                
                ScentBoxesRowView(
                    fixedHeight: layout.fixedHeight,
                    fixedWidth: layout.fixedWidth,
                    cardCornerRadius: layout.cardCornerRadius,
                    scentCardLabelHeightScaled: layout.scentCardLabelHeightScaled,
                    selectedBoxID: $selectedBoxID,
                    selectedCardID: $selectedCardID,
                    cardAssignments: $cardAssignments,
                    moveHistory: $moveHistory,
                    canUndo: $canUndo,
                    canReset: $canReset
                )
                rideLogoDeckSection()
            }
            .scaleEffect(scaleFactor(availableHeight: geo.size.height), anchor: .top)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .onAppear {
                if fixedCardHeight == nil {
                    fixedCardHeight = layout.cardHeight
                    fixedCardWidth = layout.cardWidth
                }
            }
        }
    }

    @ViewBuilder
    private func bottomControlsOverlay() -> some View {
        ZStack {
            Button(action: { showSubmitConfirm = true }) {
                Text("Submit")
                    .font(.title3.bold())
                    .frame(width: 160, height: 48)
                    .foregroundColor(.accentColor)
                    .background(
                        RoundedRectangle(cornerRadius: 24, style: .continuous)
                            .fill(.ultraThinMaterial)
                    )
                    .cornerRadius(24)
                    .shadow(radius: 2, y: 1)
            }
            .keyboardShortcut(.return, modifiers: [.command])
            .frame(maxWidth: .infinity, alignment: .center)
            .confirmationDialog(
                (gameManager.scentBoxes.allSatisfy { cardAssignments[$0.id] != nil })
                ? "Are you happy with your guesses?"
                : "Some boxes are empty. Are you sure you want to submit?",
                isPresented: $showSubmitConfirm,
                titleVisibility: .visible
            ) {
                Button("Submit", role: .destructive) {
                    submit()
                }
                Button("Cancel", role: .cancel) {}
            }

            HStack(spacing: 10) {
                Button(action: {
                    if let lastMove = moveHistory.popLast() {
                        withAnimation(.easeInOut(duration: 0.3)) {
                            cardAssignments = lastMove.previousAssignments
                        }
                        canUndo = !moveHistory.isEmpty
                        canReset = !cardAssignments.isEmpty
                        selectedCardID = nil
                        selectedBoxID = nil
                    }
                }) {
                    Text("Undo")
                        .font(.body.bold())
                        .frame(width: 110, height: 48)
                        .foregroundColor(.primary)
                        .background(
                            RoundedRectangle(cornerRadius: 24, style: .continuous)
                                .fill(.ultraThinMaterial)
                        )
                        .cornerRadius(24)
                        .shadow(radius: 2, y: 1)
                        .opacity(canUndo ? 1.0 : 0.4)
                }
                .disabled(!canUndo)
                .keyboardShortcut("z", modifiers: [.command])

                Button(action: {
                    moveHistory.append(MoveRecord(previousAssignments: cardAssignments, description: "Reset"))
                    withAnimation(.easeInOut(duration: 0.3)) {
                        cardAssignments.removeAll()
                        selectedCardID = nil
                        selectedBoxID = nil
                    }
                    canUndo = true
                    canReset = false
                }) {
                    Text("Reset")
                        .font(.body.bold())
                        .frame(width: 110, height: 48)
                        .foregroundColor(.primary)
                        .background(
                            RoundedRectangle(cornerRadius: 24, style: .continuous)
                                .fill(.ultraThinMaterial)
                        )
                        .cornerRadius(24)
                        .shadow(radius: 2, y: 1)
                        .opacity(canReset ? 1.0 : 0.4)
                }
                .disabled(!canReset)
                .keyboardShortcut("r", modifiers: [.command, .shift])

            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.leading, 20)
        }
    }
    
    private func rideLogoDeckSection() -> some View {
        GeometryReader { (innerGeo: GeometryProxy) in
            VStack {
                Spacer()
                // Break up the complex RideLogoDeckView initializer to help the type-checker
                let logos: [RideLogo] = shuffledRideLogos
                let assigned: Set<UUID> = Set(cardAssignments.values)
                let perRow: Int = cardsPerRow
                let h: CGFloat = layout.fixedHeight
                let w: CGFloat = layout.fixedWidth
                let radius: CGFloat = layout.cardCornerRadius
                let row1HasLabel: Bool = layout.row1HasLabel
                let row2HasLabel: Bool = layout.row2HasLabel
                let labelHeight: CGFloat = layout.cardLabelHeightScaled
                let availW: CGFloat = innerGeo.size.width
                let availH: CGFloat = innerGeo.size.height
                let builder: (RideLogo, CGFloat, CGFloat, CGFloat) -> AnyView = { logo, height, width, corner in
                    rideLogoButton(logo: logo, fixedHeight: height, fixedWidth: width, cardCornerRadius: corner)
                }

                RideLogoDeckView(
                    shuffledRideLogos: logos,
                    assignedCardIDs: assigned,
                    cardsPerRow: perRow,
                    fixedHeight: h,
                    fixedWidth: w,
                    cardCornerRadius: radius,
                    row1HasLabel: row1HasLabel,
                    row2HasLabel: row2HasLabel,
                    cardLabelHeightScaled: labelHeight,
                    rideLogoButton: builder,
                    availableWidth: availW,
                    availableHeight: availH,
                    selectedCardID: $selectedCardID // for glow in deck
                )
                Spacer()
            }
            .clipped()
            .frame(height: innerGeo.size.height)
        }
    }
    
    private func scaleFactor(availableHeight: CGFloat) -> CGFloat {
        let topBarHeight: CGFloat = 40
        let scentLabelBlock: CGFloat = 210 + 26
        let rowSpacing = layout.rowSpacing
        let rideRows = layout.rideRows
        let row1HasLabel = layout.row1HasLabel
        let row2HasLabel = layout.row2HasLabel
        let cardLabelHeightScaled = layout.cardLabelHeightScaled

        let rideRowsCGFloat = CGFloat(rideRows)
        let rideDeckHeight = rideRowsCGFloat * 180
        let rideDeckSpacing = (rideRowsCGFloat - 1) * rowSpacing

        let row1LabelHeight: CGFloat = row1HasLabel ? cardLabelHeightScaled : 0
        let row2LabelHeight: CGFloat = row2HasLabel ? cardLabelHeightScaled : 0
        let rideLabelHeights: CGFloat = row1LabelHeight + row2LabelHeight

        let extraSpacingForLabels: CGFloat = (row1HasLabel || row2HasLabel) ? rowSpacing : 0

        let neededHeight = topBarHeight
            + scentLabelBlock
            + rowSpacing
            + rideDeckHeight
            + rideDeckSpacing
            + rideLabelHeights
            + extraSpacingForLabels
            + 16

        let scale: CGFloat = availableHeight / neededHeight
        return max(0.72, min(1, scale))
    }
    
    private func rideLogoButton(logo: RideLogo, fixedHeight: CGFloat, fixedWidth: CGFloat, cardCornerRadius: CGFloat) -> AnyView {
        AnyView(
            Group {
                if #available(iOS 16.0, *) {
                    Button {
                        withAnimation(.easeInOut(duration: 0.3)) {
                            if let selectedBox = selectedBoxID {
                                // Assign card to selected box
                                moveHistory.append(MoveRecord(previousAssignments: cardAssignments, description: "Assign card to box"))
                                // Unassign this card from any other box first (uniqueness)
                                if let oldBox = cardAssignments.first(where: { $0.value == logo.id })?.key {
                                    cardAssignments.removeValue(forKey: oldBox)
                                }
                                // If the destination box had a card, it returns to deck implicitly by overwrite
                                cardAssignments[selectedBox] = logo.id
                                selectedCardID = nil
                                selectedBoxID = nil
                                canUndo = true
                                canReset = !cardAssignments.isEmpty
                            } else {
                                // Toggle/select card in deck
                                if selectedCardID == logo.id {
                                    selectedCardID = nil
                                } else {
                                    selectedCardID = logo.id
                                    selectedBoxID = nil
                                }
                            }
                        }
                        withAnimation(.easeInOut(duration: 0.3)) {
                            if let existingIndex = recentRideLogoIDs.firstIndex(of: logo.id) {
                                recentRideLogoIDs[existingIndex] = logo.id
                            } else {
                                if recentRideLogoIDs.count < 3 {
                                    recentRideLogoIDs.append(logo.id)
                                    if recentRideLogoIDs.count == 3 {
                                        nextGradientColorSlot = (recentRideLogoIDs.count - 1) % 3
                                    }
                                } else {
                                    recentRideLogoIDs[nextGradientColorSlot] = logo.id
                                    nextGradientColorSlot = (nextGradientColorSlot + 1) % 3
                                }
                            }
                            updateGradientColors()
                        }
                    } label: {
                        RideLogoCard(logo: logo, height: fixedHeight, width: fixedWidth, cornerRadius: cardCornerRadius)
                            .glowPulse(active: selectedCardID == logo.id, cornerRadius: cardCornerRadius)
                            .shadow(color: selectedCardID == logo.id ? Color.accentColor.opacity(0.35) : Color.black.opacity(0.06), radius: selectedCardID == logo.id ? 10 : 3, y: selectedCardID == logo.id ? 6 : 2)
                    }
                    .buttonStyle(PlainButtonStyle())
                    .draggable(RideCardPayload(id: logo.id)) {
                        RideLogoCard(logo: logo, height: fixedHeight, width: fixedWidth, cornerRadius: cardCornerRadius)
                    }
                } else {
                    // iOS < 16: keep tap selection/assignment; dragging disabled
                    Button {
                        withAnimation(.easeInOut(duration: 0.3)) {
                            if let selectedBox = selectedBoxID {
                                moveHistory.append(MoveRecord(previousAssignments: cardAssignments, description: "Assign card to box"))
                                if let oldBox = cardAssignments.first(where: { $0.value == logo.id })?.key {
                                    cardAssignments.removeValue(forKey: oldBox)
                                }
                                cardAssignments[selectedBox] = logo.id
                                selectedCardID = nil
                                selectedBoxID = nil
                                canUndo = true
                                canReset = !cardAssignments.isEmpty
                            } else {
                                if selectedCardID == logo.id {
                                    selectedCardID = nil
                                } else {
                                    selectedCardID = logo.id
                                    selectedBoxID = nil
                                }
                            }
                        }
                        withAnimation(.easeInOut(duration: 0.3)) {
                            if let existingIndex = recentRideLogoIDs.firstIndex(of: logo.id) {
                                recentRideLogoIDs[existingIndex] = logo.id
                            } else {
                                if recentRideLogoIDs.count < 3 {
                                    recentRideLogoIDs.append(logo.id)
                                    if recentRideLogoIDs.count == 3 {
                                        nextGradientColorSlot = (recentRideLogoIDs.count - 1) % 3
                                    }
                                } else {
                                    recentRideLogoIDs[nextGradientColorSlot] = logo.id
                                    nextGradientColorSlot = (nextGradientColorSlot + 1) % 3
                                }
                            }
                            updateGradientColors()
                        }
                    } label: {
                        RideLogoCard(logo: logo, height: fixedHeight, width: fixedWidth, cornerRadius: cardCornerRadius)
                            .glowPulse(active: selectedCardID == logo.id, cornerRadius: cardCornerRadius)
                            .shadow(color: selectedCardID == logo.id ? Color.accentColor.opacity(0.35) : Color.black.opacity(0.06), radius: selectedCardID == logo.id ? 10 : 3, y: selectedCardID == logo.id ? 6 : 2)
                    }
                    .buttonStyle(PlainButtonStyle())
                }
            }
        )
    }

    private func updateGradientColors() {
        var logos: [RideLogo] = []
        for id in recentRideLogoIDs {
            if let logo = shuffledRideLogos.first(where: { $0.id == id }) {
                logos.append(logo)
            }
        }
        var mappedColors: [Color] = logos.prefix(3).map { $0.backgroundColor.swiftUIColor }
        if mappedColors.isEmpty {
            mappedColors = [.accentColor, Color(.systemBackground)]
        } else if mappedColors.count == 1 {
            let base = mappedColors[0]
            mappedColors.append(base.opacity(0.6))
            mappedColors.append(base.opacity(0.3))
        } else if mappedColors.count == 2 {
            let base = mappedColors[1]
            mappedColors.append(base.opacity(0.6))
        }
        gradientColors = Array(mappedColors.prefix(3))
    }

    private var timerString: String {
        let min = timerValue / 60
        let sec = timerValue % 60
        return String(format: "%d:%02d", min, sec)
    }
    
    // MARK: - Submission Logic
    private func submit() {
        var correctIDs: [UUID] = []
        var incorrectIDs: [UUID] = []
        var boxResults: [(ScentBox, RideLogo?, Bool)] = []
        for box in gameManager.scentBoxes {
            let assignedID = cardAssignments[box.id]
            let assignedLogo = assignedID.flatMap { id in
                shuffledRideLogos.first(where: { $0.id == id })
            }
            let isCorrect = assignedID == box.correctRideID && assignedID != nil
            if isCorrect {
                correctIDs.append(box.id)
            } else {
                incorrectIDs.append(box.id)
            }
            boxResults.append((box, assignedLogo, isCorrect))
        }
        let score = correctIDs.count
        let total = gameManager.scentBoxes.count
        let timeTaken: TimeInterval? = gameManager.timerEnabled ? (startTime != nil ? Date().timeIntervalSince(startTime!) : nil) : nil

        let submissionResult = SubmissionResult(
            score: score,
            total: total,
            correct: correctIDs,
            incorrect: incorrectIDs,
            timeTaken: timeTaken,
            boxResults: boxResults
        )
        resultSummary = submissionResult

        if gameManager.tieBreakerEnabled {
            pendingSubmission = submissionResult
            tieBreakerInputText = ""
            showTieBreakerSheet = true
            return
        }

        finalizeSubmission(tieBreakerAnswer: nil)
    }

    private func finalizeSubmission(tieBreakerAnswer: Double?) {
        guard let submission = pendingSubmission ?? resultSummary else { return }

        let correctLabels = submission.boxResults.filter { $0.2 == true }.map { $0.0.label }
        let incorrectLabels = submission.boxResults.filter { $0.2 == false }.map { $0.0.label }

        var snapshot: [String: String] = [:]
        for box in gameManager.scentBoxes {
            if let rideID = box.correctRideID,
               let ride = gameManager.rideLogos.first(where: { $0.id == rideID }) {
                snapshot[box.label] = ride.name
            } else {
                snapshot[box.label] = "(None)"
            }
        }

        var picked: [String: String] = [:]
        for box in gameManager.scentBoxes {
            if let assignedID = cardAssignments[box.id],
               let ride = gameManager.rideLogos.first(where: { $0.id == assignedID }) {
                picked[box.label] = ride.name
            } else {
                picked[box.label] = "(None)"
            }
        }

        let previousCount = statisticsManager.players.count
        statisticsManager.addPlayer(firstName: gameManager.firstName, lastName: gameManager.lastName)
        if statisticsManager.players.indices.contains(previousCount) {
            let newPlayer = statisticsManager.players[previousCount]
            statisticsManager.recordGameResult(
                for: newPlayer.id,
                score: submission.score,
                timeTaken: submission.timeTaken,
                correct: correctLabels,
                incorrect: incorrectLabels,
                mode: gameManager.gameMode,
                snapshot: snapshot,
                picked: picked,
                tieBreakerAnswer: tieBreakerAnswer
            )
        } else {
            if let newPlayer = statisticsManager.players.last(where: { $0.firstName == gameManager.firstName && $0.lastName == gameManager.lastName }) {
                statisticsManager.recordGameResult(
                    for: newPlayer.id,
                    score: submission.score,
                    timeTaken: submission.timeTaken,
                    correct: correctLabels,
                    incorrect: incorrectLabels,
                    mode: gameManager.gameMode,
                    snapshot: snapshot,
                    picked: picked,
                    tieBreakerAnswer: tieBreakerAnswer
                )
            }
        }

        if gameManager.gameMode == "Party" || gameManager.gameMode == "Stage" {
            showPartyFullScreen = true
        } else {
            showResult = true
        }

        pendingSubmission = nil
    }
}

// MARK: - Scent Boxes Row (boxes, assignments, taps, double-tap, drag & drop)

private struct ScentBoxesRowView: View {
    @EnvironmentObject var gameManager: GameManager

    let fixedHeight: CGFloat
    let fixedWidth: CGFloat
    let cardCornerRadius: CGFloat
    let scentCardLabelHeightScaled: CGFloat

    @Binding var selectedBoxID: UUID?
    @Binding var selectedCardID: UUID?
    @Binding var cardAssignments: [UUID: UUID]
    @Binding var moveHistory: [GamePlayView.MoveRecord]
    @Binding var canUndo: Bool
    @Binding var canReset: Bool

    private func assign(_ cardID: UUID, to boxID: UUID) {
        // Record for undo
        moveHistory.append(GamePlayView.MoveRecord(previousAssignments: cardAssignments, description: "Assign card to box"))
        withAnimation(.easeInOut(duration: 0.28)) {
            // Unassign this card from any other box
            if let oldBox = cardAssignments.first(where: { $0.value == cardID })?.key {
                cardAssignments.removeValue(forKey: oldBox)
            }
            // Assign to destination (overwrites any previous card -> previous returns to deck)
            cardAssignments[boxID] = cardID
            selectedCardID = nil
            selectedBoxID = nil
        }
        canUndo = true
        canReset = !cardAssignments.isEmpty
    }

    private func unassignFromBox(_ boxID: UUID) {
        guard cardAssignments[boxID] != nil else { return }
        moveHistory.append(GamePlayView.MoveRecord(previousAssignments: cardAssignments, description: "Unassign card from box"))
        withAnimation(.easeInOut(duration: 0.26)) {
            cardAssignments.removeValue(forKey: boxID)
        }
        canUndo = true
        canReset = !cardAssignments.isEmpty
    }

    var body: some View {
        VStack(spacing: 6) {
            HStack(spacing: 18) {
                ForEach(gameManager.scentBoxes) { box in
                    VStack(spacing: 8) {
                        ZStack {
                            // Box card background
                            ScentBoxCard(box: box, height: fixedHeight, width: fixedWidth, cornerRadius: cardCornerRadius)
                                .glowPulse(active: selectedBoxID == box.id, cornerRadius: cardCornerRadius)

                            // Assigned card (if any), draggable and double-tappable
                            if let assignedID = cardAssignments[box.id],
                               let logo = gameManager.rideLogos.first(where: { $0.id == assignedID }) {
                                Group {
                                    if #available(iOS 16.0, *) {
                                        RideLogoCard(logo: logo, height: fixedHeight, width: fixedWidth, cornerRadius: cardCornerRadius)
                                            .glowPulse(active: selectedCardID == logo.id, cornerRadius: cardCornerRadius)
                                            .shadow(color: (selectedCardID == logo.id || selectedBoxID == box.id) ? Color.accentColor.opacity(0.35) : Color.black.opacity(0.06),
                                                    radius: (selectedCardID == logo.id || selectedBoxID == box.id) ? 10 : 3,
                                                    y: (selectedCardID == logo.id || selectedBoxID == box.id) ? 6 : 2)
                                            .onTapGesture {
                                                withAnimation(.easeInOut(duration: 0.2)) {
                                                    if let selectedBox = selectedBoxID {
                                                        if selectedBox != box.id {
                                                            assign(assignedID, to: selectedBox)
                                                        } else {
                                                            // no-op
                                                        }
                                                    } else {
                                                        if selectedCardID == assignedID {
                                                            selectedCardID = nil
                                                        } else {
                                                            selectedCardID = assignedID
                                                            selectedBoxID = nil
                                                        }
                                                    }
                                                }
                                            }
                                            .onTapGesture(count: 2) {
                                                // Double-tap assigned card -> unassign to deck
                                                unassignFromBox(box.id)
                                            }
                                            .draggable(RideCardPayload(id: assignedID)) {
                                                RideLogoCard(logo: logo, height: fixedHeight, width: fixedWidth, cornerRadius: cardCornerRadius)
                                            }
                                    } else {
                                        // iOS < 16: no drag, keep taps
                                        RideLogoCard(logo: logo, height: fixedHeight, width: fixedWidth, cornerRadius: cardCornerRadius)
                                            .glowPulse(active: selectedCardID == logo.id, cornerRadius: cardCornerRadius)
                                            .shadow(color: (selectedCardID == logo.id || selectedBoxID == box.id) ? Color.accentColor.opacity(0.35) : Color.black.opacity(0.06),
                                                    radius: (selectedCardID == logo.id || selectedBoxID == box.id) ? 10 : 3,
                                                    y: (selectedCardID == logo.id || selectedBoxID == box.id) ? 6 : 2)
                                            .onTapGesture {
                                                withAnimation(.easeInOut(duration: 0.2)) {
                                                    if let selectedBox = selectedBoxID {
                                                        if selectedBox != box.id {
                                                            assign(assignedID, to: selectedBox)
                                                        } else {
                                                            // no-op
                                                        }
                                                    } else {
                                                        if selectedCardID == assignedID {
                                                            selectedCardID = nil
                                                        } else {
                                                            selectedCardID = assignedID
                                                            selectedBoxID = nil
                                                        }
                                                    }
                                                }
                                            }
                                            .onTapGesture(count: 2) {
                                                unassignFromBox(box.id)
                                            }
                                    }
                                }
                            }
                        }
                        .contentShape(RoundedRectangle(cornerRadius: cardCornerRadius))
                        .onTapGesture {
                            withAnimation(.easeInOut(duration: 0.2)) {
                                if let cardID = selectedCardID {
                                    assign(cardID, to: box.id)
                                } else {
                                    if selectedBoxID == box.id {
                                        selectedBoxID = nil
                                    } else {
                                        selectedBoxID = box.id
                                        selectedCardID = nil
                                    }
                                }
                            }
                        }
                        .modifier(BoxDropTarget(assignTo: box.id, assign: assign))
                        Text(box.label)
                            .font(.footnote.weight(.semibold))
                            .foregroundColor(.primary)
                            .frame(width: fixedWidth)
                            .lineLimit(1)
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 4)

            // Label spacing block for overall layout balance
            Color.clear
                .frame(height: scentCardLabelHeightScaled)
                .accessibilityHidden(true)
        }
    }
}

// MARK: - Ride Logo Deck (unassigned cards grid + drop to unassign)

private struct RideLogoDeckView: View {
    let shuffledRideLogos: [RideLogo]
    let assignedCardIDs: Set<UUID>
    let cardsPerRow: Int
    let fixedHeight: CGFloat
    let fixedWidth: CGFloat
    let cardCornerRadius: CGFloat
    let row1HasLabel: Bool
    let row2HasLabel: Bool
    let cardLabelHeightScaled: CGFloat
    let rideLogoButton: (RideLogo, CGFloat, CGFloat, CGFloat) -> AnyView
    let availableWidth: CGFloat
    let availableHeight: CGFloat
    @Binding var selectedCardID: UUID?

    private var unassignedLogos: [RideLogo] {
        shuffledRideLogos.filter { !assignedCardIDs.contains($0.id) }
    }

    private var splitIndex: Int {
        min(cardsPerRow, unassignedLogos.count)
    }

    var body: some View {
        VStack(spacing: 10) {
            let row1 = Array(unassignedLogos.prefix(splitIndex))
            let row2 = Array(unassignedLogos.dropFirst(splitIndex))

            if !row1.isEmpty {
                HStack(spacing: 12) {
                    ForEach(row1) { logo in
                        rideLogoButton(logo, fixedHeight, fixedWidth, cardCornerRadius)
                    }
                }
                if row1HasLabel {
                    Color.clear
                        .frame(height: cardLabelHeightScaled)
                        .accessibilityHidden(true)
                }
            }

            if !row2.isEmpty {
                HStack(spacing: 12) {
                    ForEach(row2) { logo in
                        rideLogoButton(logo, fixedHeight, fixedWidth, cardCornerRadius)
                    }
                }
                if row2HasLabel {
                    Color.clear
                        .frame(height: cardLabelHeightScaled)
                        .accessibilityHidden(true)
                }
            }
        }
        .frame(maxWidth: .infinity)
        .modifier(DeckDropTarget())
    }
}

// MARK: - Drop target helpers (availability-gated)

private struct BoxDropTarget: ViewModifier {
    let assignTo: UUID
    let assign: (UUID, UUID) -> Void

    func body(content: Content) -> some View {
        if #available(iOS 16.0, *) {
            content.dropDestination(for: RideCardPayload.self) { items, _ in
                guard let payload = items.first else { return false }
                assign(payload.id, assignTo)
                return true
            }
        } else {
            content
        }
    }
}

private struct DeckDropTarget: ViewModifier {
    func body(content: Content) -> some View {
        if #available(iOS 16.0, *) {
            // Return false to let the background target handle unassign logic centrally.
            content.dropDestination(for: RideCardPayload.self) { _, _ in false }
        } else {
            content
        }
    }
}

private struct BackgroundUnassignDropTarget: ViewModifier {
    let unassign: (UUID) -> Void
    func body(content: Content) -> some View {
        if #available(iOS 16.0, *) {
            content.dropDestination(for: RideCardPayload.self) { items, _ in
                guard let payload = items.first else { return false }
                unassign(payload.id)
                return true
            }
        } else {
            content
        }
    }
}

// MARK: - Tie-breaker sheet presentation styling (availability-gated)

private struct TieBreakerSheetPresentationStyling: ViewModifier {
    func body(content: Content) -> some View {
        if #available(iOS 16.0, *) {
            content
                .presentationDetents([.medium, .large])
                .presentationCornerRadius(24)
                .presentationBackground(.thinMaterial)
                .presentationDragIndicator(.visible)
        } else {
            content
        }
    }
}

// MARK: - UI Stubs for ScentBox, RideLogo

private struct ScentBoxCard: View {
    let box: ScentBox
    var height: CGFloat = 180
    var width: CGFloat = 140
    var cornerRadius: CGFloat = 24
    var body: some View {
        VStack {
            Spacer()
            Image(systemName: "shippingbox")
                .resizable()
                .scaledToFit()
                .frame(width: width * (60/140), height: height * (60/180))
                .foregroundColor(.accentColor)
            Spacer()
        }
        .frame(width: width, height: height)
        .background(.ultraThinMaterial)
        .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
        .shadow(color: .black.opacity(0.07), radius: 4, y: 2)
    }
}

private struct RideLogoCard: View {
    let logo: RideLogo
    var height: CGFloat = 180
    var width: CGFloat = 140
    var cornerRadius: CGFloat = 24
    var body: some View {
        VStack(spacing: 7 * (height / 180)) {
            logo.displayedImage
                .resizable()
                .scaledToFit()
                .frame(width: width * (100/140), height: height * (100/180))
                .clipShape(RoundedRectangle(cornerRadius: cornerRadius))
                .shadow(radius: 2 * (height / 180))
            if logo.showName {
                Text(logo.name)
                    .font(.caption)
                    .minimumScaleFactor(0.7)
                    .foregroundColor(.primary)
                    .lineLimit(2)
                    .frame(maxWidth: width * (95/140))
            }
        }
        .frame(width: width, height: height)
        .background(
            ZStack {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(.ultraThinMaterial)
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(logo.backgroundColor.swiftUIColor.opacity(0.18))
            }
        )
        .clipShape(RoundedRectangle(cornerRadius: cornerRadius))
        .shadow(color: .black.opacity(0.06), radius: 3 * (height / 180), y: 2 * (height / 180))
    }
}

#Preview {
    let manager = GameManager()
    manager.firstName = "Harry"
    manager.lastName = "Hunt"
    manager.timerEnabled = true
    manager.timerDuration = 15
    manager.scentBoxes = [
        ScentBox(id: UUID(), label: "Box One", correctRideID: nil),
        ScentBox(id: UUID(), label: "Box Two", correctRideID: nil),
        ScentBox(id: UUID(), label: "Box Three", correctRideID: nil),
        ScentBox(id: UUID(), label: "Box Four", correctRideID: nil)
    ]
    manager.rideLogos = [
        RideLogo(id: UUID(), imageName: "altonmanor-logo", name: "The Curse at Alton Manor", showName: false, backgroundColor: CodableColor(UIColor.purple)),
        RideLogo(id: UUID(), imageName: "wickerman-logo", name: "Wicker Man", showName: true, backgroundColor: CodableColor(UIColor.red)),
        RideLogo(id: UUID(), imageName: "gangsta-logo", name: "Gangsta Granny", showName: true, backgroundColor: CodableColor(UIColor.systemGreen)),
        RideLogo(id: UUID(), imageName: "altonmanor-logo", name: "The Curse at Alton Manor", showName: false, backgroundColor: CodableColor(UIColor.purple)),
        RideLogo(id: UUID(), imageName: "altonmanor-logo", name: "The Curse at Alton Manor", showName: false, backgroundColor: CodableColor(UIColor.purple)),
        RideLogo(id: UUID(), imageName: "wickerman-logo", name: "Wicker Man", showName: true, backgroundColor: CodableColor(UIColor.red)),
        RideLogo(id: UUID(), imageName: "gangsta-logo", name: "Gangsta Granny", showName: true, backgroundColor: CodableColor(UIColor.systemGreen)),
        RideLogo(id: UUID(), imageName: "altonmanor-logo", name: "The Curse at Alton Manor", showName: false, backgroundColor: CodableColor(UIColor.purple)),
        RideLogo(id: UUID(), imageName: "hex-logo", name: "Hex", showName: false, backgroundColor: CodableColor(UIColor.systemTeal))
        
    ]
    return GamePlayView()
        .environmentObject(manager)
        .environmentObject(StatisticsManager())
}

#if os(iOS)
import UIKit
import Darwin

extension UIDevice {
    var modelIdentifier: String? {
        var systemInfo = utsname()
        uname(&systemInfo)
        let mirror = Mirror(reflecting: systemInfo.machine)
        let identifier = mirror.children.reduce("") { identifier, element in
            guard let value = element.value as? Int8, value != 0 else { return identifier }
            return identifier + String(UnicodeScalar(UInt8(value)))
        }
        return identifier
    }
}
#endif

