import SwiftUI
import Combine
import Foundation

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
                                .onDrop(of: ["public.text"], isTargeted: nil) { providers in
                                    handleBoxDrop(providers: providers, box: box)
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
                                    .draggable(assignedCardID.uuidString) {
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
    private func handleBoxDrop(providers: [NSItemProvider], box: ScentBox) -> Bool {
        if let first = providers.first {
            _ = first.loadObject(ofClass: String.self) { (string: String?, error: Error?) in
                if let idString = string, let uuid = UUID(uuidString: idString) {
                    DispatchQueue.main.async {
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
                }
            }
            return true
        }
        return false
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

@available(*, deprecated, message: "Use ScentBoxesRowView instead")
private func scentBoxesRowView(fixedHeight: CGFloat, fixedWidth: CGFloat, cardCornerRadius: CGFloat, scentCardLabelHeightScaled: CGFloat) -> some View {
    // Placeholder deprecated forwarding function.
    EmptyView()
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
            // Removed unused variable maxCardsInRow here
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
            
            // Calculate horizontal card width and vertical card height to fit within availableWidth and availableHeight
            let maxCardsInRow = CGFloat(cardsPerRow)
            let maxRow1Cards = CGFloat(row1Unassigned.count)
            let maxRow2Cards = CGFloat(row2Unassigned.count)
            
            // Horizontal card width based on the widest row (row with max cards)
            let maxCardsInAnyRow = max(maxRow1Cards, maxRow2Cards)
            let totalSpacingWidth = spacing * (maxCardsInAnyRow - 1)
            let cardWidth = min(fixedWidth, (availableWidth - totalSpacingWidth - horizontalPadding) / maxCardsInAnyRow)
            
            // Vertical card height calculation: Two rows + spacing + labels must fit in availableHeight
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
    // (Replace with real timer logic in next phases)
    @State private var timerRunning: Bool = false
    @State private var angle: Double = 0
    @State private var timer: Timer? = nil
    
    @State private var recentRideLogoIDs: [UUID] = []
    @State private var nextGradientColorSlot: Int = 0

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
        // Detect iPad mini by model identifier substring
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
            
            // Adjust layout for small screens
            let smallScreen = availableWidth < 390 || availableHeight < 700
            if smallScreen {
                rowSpacing = 10
                let cardWidthCandidate = 120 * scale
                let cardHeightCandidate = min(scentBoxHeight * scale, 170)
                let cardCornerRadiusCandidate = max(16, 24 * (cardHeightCandidate / 180))
                // Override previously computed values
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
            GeometryReader { geo in
                let r = 0.8 // Orbit radius (unit space) - keeps radial center off-screen
                let centerX = 0.5 + r * cos(angle)
                let centerY = 0.5 + r * sin(angle)
                RadialGradient(
                    colors: backgroundGradientColors,
                    center: .init(x: centerX, y: centerY),
                    startRadius: 0,
                    endRadius: max(geo.size.width, geo.size.height)
                )
                .ignoresSafeArea()
            }
            .allowsHitTesting(false)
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
                .frame(maxWidth: .infinity, alignment: .center)
                .confirmationDialog(
                    (gameManager.scentBoxes.allSatisfy { cardAssignments[$0.id] != nil })
                    ? "Are you happy with your guesses?"
                    : "Some boxes are empty. Are you sure you want to submit?",
                    isPresented: $showSubmitConfirm,
                    titleVisibility: .visible
                ) {
                    Button("Submit", role: .destructive) {
                        // Evaluate guesses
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
                        
                        // Player data is now always saved at submission time, regardless of mode.
                        statisticsManager.recordResult(
                            playerFirstName: gameManager.firstName,
                            playerLastName: gameManager.lastName,
                            score: score,
                            total: total,
                            timeTaken: timeTaken,
                            boxResults: boxResults
                        )
                        
                        // Set showPartyFullScreen for both Party and Stage modes
                        if gameManager.gameMode == "Party" || gameManager.gameMode == "Stage" {
                            showPartyFullScreen = true
                        } else {
                            // Previously recorded stats here, now removed to avoid duplicate recording
                            // statisticsManager.recordResult(...) call removed per instructions

                            showResult = true
                        }
                    }
                    Button("Cancel", role: .cancel) {}
                }

                HStack(spacing: 10) {
                    Button(action: {
                        // Undo logic: revert to previous assignments
                        if let lastMove = moveHistory.popLast() {
                            withAnimation(.easeInOut(duration: 0.3)) {
                                cardAssignments = lastMove.previousAssignments
                            }
                            // Update undo/reset states
                            canUndo = !moveHistory.isEmpty
                            canReset = !cardAssignments.isEmpty
                            // Clear selections because state changed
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

                    Button(action: {
                        // Reset logic executed directly, record current state first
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

                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.leading, 20)
            }
        }
        .onAppear {
            // Initialize timer and setup recentRideLogoIDs using shuffledRideLogos
            timerValue = Int(gameManager.timerDuration)
            if shuffledRideLogos.isEmpty {
                // Shuffle ride logos once on appear and store in shuffledRideLogos
                shuffledRideLogos = gameManager.rideLogos.shuffled()
            }
            if recentRideLogoIDs.isEmpty {
                // Use shuffledRideLogos for recentRideLogoIDs initialization
                recentRideLogoIDs = Array(shuffledRideLogos.prefix(3).map { $0.id })
                nextGradientColorSlot = 0
            }
            timer = Timer.scheduledTimer(withTimeInterval: 1.0 / 12.0, repeats: true) { (_: Timer) in
                DispatchQueue.main.async {
                    let rotationPeriod: Double = gameManager.timerEnabled ? Double(gameManager.timerDuration) : 60.0
                    angle += (2 * .pi) / (rotationPeriod * 12) // rotationPeriod seconds for full turn at 12 FPS
                    if angle > 2 * .pi {
                        angle -= 2 * .pi
                    }
                }
            }
            // Update canUndo/canReset initial states on appear
            canUndo = !moveHistory.isEmpty
            canReset = !cardAssignments.isEmpty
            
            // Set the start time on appear
            startTime = Date()
        }
        .onDisappear {
            timer?.invalidate()
            timer = nil
        }
        // Remove the sheet for GameResultSummaryView as per instructions
        /*
        .sheet(isPresented: $showResult) {
            if let result = resultSummary {
                GameResultSummaryView(
                    score: result.score,
                    total: result.total,
                    correctBoxes: result.correct,
                    incorrectBoxes: result.incorrect,
                    timeTaken: result.timeTaken,
                    boxResults: result.boxResults
                )
            }
        }
        */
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
                        // Removed duplicate statisticsManager.recordResult call here per instructions
                        // statisticsManager.recordResult(
                        //     playerFirstName: gameManager.firstName,
                        //     playerLastName: gameManager.lastName,
                        //     score: result.score,
                        //     total: result.total,
                        //     timeTaken: result.timeTaken,
                        //     boxResults: result.boxResults
                        // )
                        // Optionally insert code to record to a remote database here
                    },
                    mode: gameManager.gameMode
                )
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
    @available(*, deprecated, message: "Use ScentBoxesRowView instead")
    private func scentBoxesRowView(fixedHeight: CGFloat, fixedWidth: CGFloat, cardCornerRadius: CGFloat, scentCardLabelHeightScaled: CGFloat) -> some View {
        // Deprecated: forwarding to new ScentBoxesRowView causes type-check complexity
        EmptyView()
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
            .draggable(logo.id.uuidString) {
                RideLogoCard(logo: logo, height: fixedHeight, width: fixedWidth, cornerRadius: cardCornerRadius)
            }
        )
    }

    private var backgroundGradientColors: [Color] {
        // Get up to 3 recent RideLogos
        let logoIDs: [UUID] = recentRideLogoIDs
        var logos: [RideLogo] = []
        for id in logoIDs {
            if let logo = shuffledRideLogos.first(where: { $0.id == id }) {
                logos.append(logo)
            }
        }
        var mappedColors: [Color] = []
        for logo in logos.prefix(3) {
            mappedColors.append(logo.backgroundColor.swiftUIColor)
        }
        var colors: [Color] = mappedColors
        if colors.count == 0 {
            let fallback1: Color = .accentColor
            let fallback2: Color = Color(.systemBackground)
            let fallbackColors: [Color] = [fallback1, fallback2]
            return fallbackColors
        }
        if colors.count == 1 {
            let base: Color = colors[0]
            let faded1: Color = base.opacity(0.6)
            let faded2: Color = base.opacity(0.3)
            colors.append(faded1)
            colors.append(faded2)
        }
        if colors.count == 2 {
            let base: Color = colors[1]
            let faded: Color = base.opacity(0.6)
            colors.append(faded)
        }
        let capped: [Color] = Array(colors.prefix(3))
        return capped
    }

    private var timerString: String {
        let min = timerValue / 60
        let sec = timerValue % 60
        return String(format: "%d:%02d", min, sec)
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
    manager.timerDuration = 60
    // Add some sample scent boxes and ride logos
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

// MARK: - StatisticsManager

class StatisticsManager: ObservableObject {
    struct PlayerResult {
        let firstName: String
        let lastName: String
        let score: Int
        let total: Int
        let timeTaken: TimeInterval?
        let boxResults: [(ScentBox, RideLogo?, Bool)]
    }

    struct Player: Identifiable, Equatable {
        let id: UUID
        let firstName: String
        let lastName: String
        var highScore: Int
    }

    @Published var totalGames: Int = 0
    @Published var playerResults: [PlayerResult] = []
    @Published var scentGuessCounts: [UUID: Int] = [:]
    @Published var scentWrongCounts: [UUID: Int] = [:]
    @Published var scentAccuracy: [UUID: (correct: Int, total: Int)] = [:]
    
    // Array used for unique player tracking for stats and player views
    @Published var players: [Player] = []

    var summary: StatisticsSummary {
        StatisticsSummary(
            totalGames: totalGames,
            mostGuessed: topScents(from: scentGuessCounts),
            mostIncorrect: topScents(from: scentWrongCounts),
            scentAccuracy: scentAccuracy,
            playerResults: playerResults
        )
    }
    struct StatisticsSummary {
        let totalGames: Int
        let mostGuessed: [UUID]
        let mostIncorrect: [UUID]
        let scentAccuracy: [UUID: (correct: Int, total: Int)]
        let playerResults: [PlayerResult]
    }
    private func topScents(from dict: [UUID: Int]) -> [UUID] {
        let sorted = dict.sorted { $0.value > $1.value }
        let topValue = sorted.first?.value ?? 0
        return sorted.filter { $0.value == topValue }.map { $0.key }
    }
    // Main record function
    func recordResult(playerFirstName: String, playerLastName: String, score: Int, total: Int, timeTaken: TimeInterval?, boxResults: [(ScentBox, RideLogo?, Bool)]) {
        totalGames += 1
        playerResults.append(PlayerResult(firstName: playerFirstName, lastName: playerLastName, score: score, total: total, timeTaken: timeTaken, boxResults: boxResults))
        
        // Check if this player exists in players list, add if not
        if !players.contains(where: { $0.firstName == playerFirstName && $0.lastName == playerLastName }) {
            let newPlayer = Player(id: UUID(), firstName: playerFirstName, lastName: playerLastName, highScore: score)
            players.append(newPlayer)
        } else {
            // Optionally update high score if new score is higher (currently no update)
            // Could implement logic here if desired
        }
        
        for (_, guess, correct) in boxResults {
            let guessID = guess?.id ?? UUID()
            scentGuessCounts[guessID] = (scentGuessCounts[guessID] ?? 0) + 1
            if !correct {
                if let guessID = guess?.id {
                    scentWrongCounts[guessID] = (scentWrongCounts[guessID] ?? 0) + 1
                }
            }
            if let guessID = guess?.id {
                var accuracy = scentAccuracy[guessID] ?? (0, 0)
                if correct { accuracy.0 += 1 }
                accuracy.1 += 1
                scentAccuracy[guessID] = accuracy
            }
        }
    }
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

