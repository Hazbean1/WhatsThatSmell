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

private struct ScentBoxesRowView: View {
    let fixedHeight: CGFloat
    let fixedWidth: CGFloat
    let cardCornerRadius: CGFloat
    let scentCardLabelHeightScaled: CGFloat
    
    @EnvironmentObject private var gameManager: GameManager
    
    @Binding var selectedBoxID: UUID?
    @Binding var selectedCardID: UUID?
    @Binding var cardAssignments: [UUID: UUID]
    @Binding var moveHistory: [GamePlayView.MoveRecord]
    @Binding var canUndo: Bool
    @Binding var canReset: Bool
    
    var body: some View {
        GeometryReader { (scentGeo: GeometryProxy) in
            HStack(spacing: fixedWidth < 130 ? 10 : 18) {
                ForEach(gameManager.scentBoxes) { box in
                    VStack(spacing: 7) {
                        ZStack {
                            ScentBoxCard(box: box, height: fixedHeight, width: fixedWidth, cornerRadius: cardCornerRadius)
                                .overlay(
                                    RoundedRectangle(cornerRadius: cardCornerRadius)
                                        .stroke(selectedBoxID == box.id ? Color.accentColor : Color.clear, lineWidth: 3)
                                )
                                .shadow(color: selectedBoxID == box.id ? Color.accentColor.opacity(0.6) : Color.black.opacity(0.07), radius: selectedBoxID == box.id ? 8 : 4, y: selectedBoxID == box.id ? 4 : 2)
                                .onTapGesture {
                                    handleBoxTap(box: box)
                                }
                                // Typed drop destination for RideCardPayload
                                .dropDestination(for: RideCardPayload.self) { items, _ in
                                    guard let payload = items.first else { return false }
                                    handleBoxDrop(payload: payload, box: box)
                                    return true
                                }
                            if let assignedCardID = cardAssignments[box.id], let assignedLogo = gameManager.rideLogos.first(where: { $0.id == assignedCardID }) {
                                RideLogoCard(logo: assignedLogo, height: fixedHeight, width: fixedWidth, cornerRadius: cardCornerRadius)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: cardCornerRadius)
                                            .stroke(selectedCardID == assignedCardID ? Color.accentColor : Color.clear, lineWidth: 3)
                                    )
                                    .shadow(color: selectedCardID == assignedCardID ? Color.accentColor.opacity(0.6) : Color.black.opacity(0.06), radius: selectedCardID == assignedCardID ? 8 : 3, y: selectedCardID == assignedCardID ? 4 : 2)
                                    .onTapGesture(count: 2) {
                                        handleCardUnassign(boxID: box.id, assignedCardID: assignedCardID)
                                    }
                                    // Typed draggable payload
                                    .draggable(RideCardPayload(id: assignedCardID)) {
                                        RideLogoCard(logo: assignedLogo, height: fixedHeight, width: fixedWidth, cornerRadius: cardCornerRadius)
                                    }
                            }
                        }
                        Text(box.label)
                            .font(.subheadline.bold())
                            .minimumScaleFactor(0.7)
                            .multilineTextAlignment(.center)
                            .frame(width: fixedWidth)
                            .foregroundColor(.primary)
                            .frame(height: scentCardLabelHeightScaled, alignment: .top)
                    }
                }
            }
            .frame(height: fixedHeight + scentCardLabelHeightScaled, alignment: .top)
            .frame(maxWidth: .infinity, alignment: .top)
            // Responsive scent box vertical placement to better position on small & large screens
            .offset(y: {
                let height = scentGeo.size.height
                let myHeight = fixedHeight + scentCardLabelHeightScaled
                return height - myHeight
            }())
        }
        .frame(height: fixedHeight + scentCardLabelHeightScaled)
    }
    
    private func handleBoxTap(box: ScentBox) {
        withAnimation {
            if let selectedCard = selectedCardID {
                moveHistory.append(GamePlayView.MoveRecord(previousAssignments: cardAssignments, description: "Assign card to box"))
                cardAssignments[box.id] = selectedCard
                selectedCardID = nil
                selectedBoxID = nil
                canUndo = true
                canReset = !cardAssignments.isEmpty
            } else {
                selectedBoxID = (selectedBoxID == box.id) ? nil : box.id
            }
        }
    }
    private func handleBoxDrop(payload: RideCardPayload, box: ScentBox) {
        let uuid = payload.id
        withAnimation(.easeInOut(duration: 0.25)) {
            if !(cardAssignments.values.contains(uuid)) {
                moveHistory.append(GamePlayView.MoveRecord(previousAssignments: cardAssignments, description: "Assign card to box via drop"))
                cardAssignments[box.id] = uuid
                selectedCardID = nil
                selectedBoxID = nil
                canUndo = true
                canReset = !cardAssignments.isEmpty
            }
        }
    }
    private func handleCardUnassign(boxID: UUID, assignedCardID: UUID) {
        withAnimation(.easeInOut(duration: 0.25)) {
            moveHistory.append(GamePlayView.MoveRecord(previousAssignments: cardAssignments, description: "Unassign card via double tap"))
            cardAssignments[boxID] = nil
            if selectedCardID == assignedCardID { selectedCardID = nil }
            canUndo = true
            canReset = !cardAssignments.isEmpty
        }
    }
}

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
    
    var body: some View {
        let unassignedLogos = shuffledRideLogos.filter { !assignedCardIDs.contains($0.id) }
        let spacing: CGFloat = fixedWidth < 130 ? 10 : 18
        let horizontalPadding: CGFloat = 48
        
        if unassignedLogos.count <= cardsPerRow {
            let cardCount: CGFloat = CGFloat(unassignedLogos.count)
            let neededSpacingWidth: CGFloat = max(cardCount - 1, 0) * spacing
            let cardWidth = min(fixedWidth, (availableWidth - neededSpacingWidth - horizontalPadding) / cardCount)
            let cardHeight = fixedHeight
            
            if (cardWidth * cardCount) + neededSpacingWidth + horizontalPadding > availableWidth {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: spacing) {
                        ForEach(unassignedLogos) { logo in
                            rideLogoButton(logo, cardHeight, cardWidth, cardCornerRadius)
                        }
                    }
                    .padding(.horizontal, 24)
                    .frame(height: cardHeight + (row1HasLabel ? cardLabelHeightScaled : 0))
                }
                .frame(maxWidth: .infinity, alignment: .center)
            } else {
                HStack(spacing: spacing) {
                    ForEach(unassignedLogos) { logo in
                        rideLogoButton(logo, cardHeight, cardWidth, cardCornerRadius)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .center)
                .frame(height: cardHeight + (row1HasLabel ? cardLabelHeightScaled : 0))
                .padding(.horizontal, 24)
            }
        } else {
            let splitIndexUnassigned = min(cardsPerRow, unassignedLogos.count)
            let row1Unassigned = unassignedLogos.prefix(splitIndexUnassigned)
            let row2Unassigned = unassignedLogos.suffix(unassignedLogos.count - splitIndexUnassigned)
            
            let maxRow1Cards = CGFloat(row1Unassigned.count)
            let maxRow2Cards = CGFloat(row2Unassigned.count)
            let maxCardsInAnyRow = max(maxRow1Cards, maxRow2Cards)
            let spacing: CGFloat = fixedWidth < 130 ? 10 : 18
            let totalSpacingWidth = spacing * (maxCardsInAnyRow - 1)
            let horizontalPadding: CGFloat = 48
            let cardWidth = min(fixedWidth, (availableWidth - totalSpacingWidth - horizontalPadding) / maxCardsInAnyRow)
            
            let totalVerticalSpacing: CGFloat = 18
            let labelHeightRow1: CGFloat = row1HasLabel ? cardLabelHeightScaled : 0
            let labelHeightRow2: CGFloat = row2HasLabel ? cardLabelHeightScaled : 0
            let totalLabelHeight = labelHeightRow1 + labelHeightRow2
            let maxCardHeight = (availableHeight - totalVerticalSpacing - totalLabelHeight) / 2
            let cardHeight = min(fixedHeight, maxCardHeight)
            
            VStack(spacing: 18) {
                HStack(spacing: spacing) {
                    ForEach(row1Unassigned) { logo in
                        rideLogoButton(logo, cardHeight, cardWidth, cardCornerRadius)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .center)
                .frame(height: cardHeight + (row1HasLabel ? cardLabelHeightScaled : 0))
                .padding(.horizontal, 24)
                HStack(spacing: spacing) {
                    ForEach(row2Unassigned) { logo in
                        rideLogoButton(logo, cardHeight, cardWidth, cardCornerRadius)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .center)
                .frame(height: cardHeight + (row2HasLabel ? cardLabelHeightScaled : 0))
                .padding(.horizontal, 24)
            }
        }
    }
}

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
    // Cache gradient colors to avoid recomputing every frame
    @State private var gradientColors: [Color] = [.accentColor, Color(.systemBackground)]

    // Shuffle ride logos once on appear and store here for usage in the UI
    @State private var shuffledRideLogos: [RideLogo] = []

    // New state properties for selection and assignments
    @State private var selectedCardID: UUID? = nil
    @State private var selectedBoxID: UUID? = nil
    @State private var cardAssignments: [UUID: UUID] = [:] // [boxID: cardID]

    // New fixed size states for cards after first calculation
    @State private var fixedCardHeight: CGFloat? = nil
    @State private var fixedCardWidth: CGFloat? = nil

    // Move history struct for undo support
    struct MoveRecord {
        let previousAssignments: [UUID: UUID]
        let description: String
    }
    @State private var moveHistory: [MoveRecord] = []
    
    // New states for submission result and timing
    @State private var showResult: Bool = false
    @State private var resultSummary: SubmissionResult? = nil
    @State private var startTime: Date? = nil
    
    // New state for Party mode full screen presentation
    @State private var showPartyFullScreen: Bool = false
    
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
            // Efficient rotating background using Canvas (Metal-backed), ticking at 10 FPS
            TimelineView(.periodic(from: .now, by: 1.0 / 10.0)) { context in
                Canvas(rendersAsynchronously: true) { gc, size in
                    let rotationPeriod: Double = gameManager.timerEnabled ? Double(gameManager.timerDuration) : 60.0
                    let elapsed = context.date.timeIntervalSince(rotationStartDate)
                    let progress = rotationPeriod > 0 ? (elapsed.truncatingRemainder(dividingBy: rotationPeriod) / rotationPeriod) : 0
                    let angle = 2 * .pi * progress
                    
                    let r: CGFloat = 0.8
                    let unitX = 0.5 + r * CGFloat(cos(angle))
                    let unitY = 0.5 + r * CGFloat(sin(angle))
                    
                    let rect = CGRect(origin: .zero, size: size)
                    let path = Path(rect)
                    
                    // Convert UnitPoint-like unit coordinates to Canvas local CGPoint
                    let centerPoint = CGPoint(x: unitX * size.width, y: unitY * size.height)
                    
                    let shading = GraphicsContext.Shading.radialGradient(
                        Gradient(colors: gradientColors),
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

            Rectangle()
                .fill(.ultraThinMaterial)
                .ignoresSafeArea()

            mainGameLayout()
        }
        .overlay(alignment: .bottom) {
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
            // Initialize cached gradient colors
            updateGradientColors()
        }
        // Async countdown task; automatically cancels on view disappear or when id changes
        .task(id: gameManager.timerEnabled ? gameManager.timerDuration : 0) {
            guard gameManager.timerEnabled else { return }
            // Reset the displayed value to the configured duration
            timerValue = Int(gameManager.timerDuration)
            while timerValue > 0 {
                try? await Task.sleep(for: .seconds(1))
                if Task.isCancelled { return }
                timerValue -= 1
            }
            // Time's up
            submit()
        }
        // No explicit onDisappear cleanup needed: TimelineView and task cancel automatically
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
                    recordStats: {
                        // Optional remote recording hook
                    },
                    mode: gameManager.gameMode
                )
            } else {
                // Ensure the ViewBuilder always returns a concrete View
                Color.clear.ignoresSafeArea()
            }
        }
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
    
    private func rideLogoDeckSection() -> some View {
        GeometryReader { (innerGeo: GeometryProxy) in
            VStack {
                Spacer()
                RideLogoDeckView(
                    shuffledRideLogos: shuffledRideLogos,
                    assignedCardIDs: Set(cardAssignments.values),
                    cardsPerRow: cardsPerRow,
                    fixedHeight: layout.fixedHeight,
                    fixedWidth: layout.fixedWidth,
                    cardCornerRadius: layout.cardCornerRadius,
                    row1HasLabel: layout.row1HasLabel,
                    row2HasLabel: layout.row2HasLabel,
                    cardLabelHeightScaled: layout.cardLabelHeightScaled,
                    rideLogoButton: { logo, height, width, radius in
                        rideLogoButton(logo: logo, fixedHeight: height, fixedWidth: width, cardCornerRadius: radius)
                    },
                    availableWidth: innerGeo.size.width,
                    availableHeight: innerGeo.size.height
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
            Button {
                withAnimation(.easeInOut(duration: 0.3)) {
                    if let selectedBox = selectedBoxID {
                        moveHistory.append(MoveRecord(previousAssignments: cardAssignments, description: "Assign card to box"))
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
                    // Update cached gradient colors whenever recents change
                    updateGradientColors()
                }
            } label: {
                RideLogoCard(logo: logo, height: fixedHeight, width: fixedWidth, cornerRadius: cardCornerRadius)
                    .overlay(
                        RoundedRectangle(cornerRadius: cardCornerRadius)
                            .stroke(selectedCardID == logo.id ? Color.accentColor : Color.clear, lineWidth: 3)
                    )
                    .shadow(color: selectedCardID == logo.id ? Color.accentColor.opacity(0.6) : Color.black.opacity(0.06), radius: selectedCardID == logo.id ? 8 : 3, y: selectedCardID == logo.id ? 4 : 2)
            }
            .buttonStyle(PlainButtonStyle())
            // Typed draggable payload with preview
            .draggable(RideCardPayload(id: logo.id)) {
                RideLogoCard(logo: logo, height: fixedHeight, width: fixedWidth, cornerRadius: cardCornerRadius)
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
    
    // MARK: - Submission Logic Extracted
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

        // Always create a new player entry (no overwrite based on name)
        let correctLabels = boxResults.filter { $0.2 == true }.map { $0.0.label }
        let incorrectLabels = boxResults.filter { $0.2 == false }.map { $0.0.label }

        // Build snapshot of the setup at play time: [boxLabel: rideName]
        var snapshot: [String: String] = [:]
        for box in gameManager.scentBoxes {
            if let rideID = box.correctRideID,
               let ride = gameManager.rideLogos.first(where: { $0.id == rideID }) {
                snapshot[box.label] = ride.name
            } else {
                snapshot[box.label] = "(None)"
            }
        }

        // NEW: Build picked rides map at play time: [boxLabel: pickedRideName]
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
        // Safely get the newly added player by index
        if statisticsManager.players.indices.contains(previousCount) {
            let newPlayer = statisticsManager.players[previousCount]
            statisticsManager.recordGameResult(
                for: newPlayer.id,
                score: score,
                timeTaken: timeTaken,
                correct: correctLabels,
                incorrect: incorrectLabels,
                mode: gameManager.gameMode,
                snapshot: snapshot,
                picked: picked
            )
        } else {
            // Fallback: search last matching name from the end if array mutated unexpectedly
            if let newPlayer = statisticsManager.players.last(where: { $0.firstName == gameManager.firstName && $0.lastName == gameManager.lastName }) {
                statisticsManager.recordGameResult(
                    for: newPlayer.id,
                    score: score,
                    timeTaken: timeTaken,
                    correct: correctLabels,
                    incorrect: incorrectLabels,
                    mode: gameManager.gameMode,
                    snapshot: snapshot,
                    picked: picked
                )
            }
        }

        if gameManager.gameMode == "Party" || gameManager.gameMode == "Stage" {
            showPartyFullScreen = true
        } else {
            showResult = true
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

