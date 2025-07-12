import SwiftUI

struct GamePlayView: View {
    @EnvironmentObject var gameManager: GameManager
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
    private struct MoveRecord {
        let previousAssignments: [UUID: UUID]
        let description: String
    }
    @State private var moveHistory: [MoveRecord] = []
    
    private let cardsPerRow = 7

    private var backgroundGradientColors: [Color] {
        // Use shuffledRideLogos here to get recent logos for gradient colors
        let logos = recentRideLogoIDs.compactMap { id in
            shuffledRideLogos.first(where: { $0.id == id })
        }
        var colors = logos.prefix(3).map { $0.backgroundColor.swiftUIColor }
        
        // Fill up to 3 colors
        if colors.count == 0 {
            return [Color.accentColor, Color(.systemBackground)]
        } else if colors.count == 1 {
            colors.append(contentsOf: [colors[0].opacity(0.6), colors[0].opacity(0.3)])
        } else if colors.count == 2 {
            colors.append(colors[1].opacity(0.6))
        }
        return Array(colors.prefix(3))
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

//            Color(.systemBackground).ignoresSafeArea()

            GeometryReader { geo in
                let availableHeight = geo.size.height
                
                let topBarHeight: CGFloat = 40
                let scentBoxHeight: CGFloat = 210
                let rowHeight: CGFloat = 180
                let rowSpacing: CGFloat = shuffledRideLogos.count > cardsPerRow ? 18 : 0
                let rideRows = shuffledRideLogos.count <= cardsPerRow ? 1 : 2
                let bottomSpacer: CGFloat = 16

                // New variables for labels
                let scentCardLabelHeight: CGFloat = 26
                let rideCardLabelHeight: CGFloat = 22
                let scentLabelBlock = scentBoxHeight + scentCardLabelHeight

                // Calculate if any logo in each ride row shows name
                let splitIndex = min(cardsPerRow, shuffledRideLogos.count)
                let row1 = shuffledRideLogos.prefix(splitIndex)
                let row2 = shuffledRideLogos.suffix(shuffledRideLogos.count - splitIndex)
                let row1HasLabel = rideRows == 2 ? row1.contains(where: { $0.showName }) : shuffledRideLogos.contains(where: { $0.showName })
                let row2HasLabel = rideRows == 2 ? row2.contains(where: { $0.showName }) : false

                // Calculate ride deck height (card heights only)
                let rideDeckHeight = CGFloat(rideRows) * rowHeight + CGFloat(rideRows - 1) * rowSpacing
                
                // Add label heights for ride rows where any logo shows name
                let rideLabelHeights: CGFloat = (row1HasLabel ? rideCardLabelHeight : 0) + (row2HasLabel ? rideCardLabelHeight : 0)

                // Add an extra rowSpacing below ride rows if there are labels to separate from bottom spacer
                let extraSpacingForLabels: CGFloat = (row1HasLabel || row2HasLabel) ? rowSpacing : 0

                // Compose neededHeight with labels included
                let neededHeight = topBarHeight + scentLabelBlock + rowSpacing + rideDeckHeight + rideLabelHeights + extraSpacingForLabels + bottomSpacer

                // Calculate scale to fit content vertically
                let scale = min(1, availableHeight / neededHeight) // card scale based on availableHeight
                let paddingScale = min(1, scale * 0.7) // faster shrink for paddings/spacers for better fit
                
                // Added: define rowSpacingScale for faster shrinking vertical spacing between ride rows
                let rowSpacingScale = min(1, scale * 0.2)

                // Scaled sizes for cards (cards keep original scaling)
                let cardHeight = scentBoxHeight * scale
                let cardWidth = 160 * scale
                let cardCornerRadius = 24 * (cardHeight / 180)
                let cardLabelHeightScaled = rideCardLabelHeight * scale
                let scentCardLabelHeightScaled = scentCardLabelHeight * scale
                
                // Fix card sizes on first appearance
                let fixedHeight = fixedCardHeight ?? cardHeight
                let fixedWidth = fixedCardWidth ?? cardWidth

                VStack(spacing: 0) {
                    // Top Bar
                    HStack {
                        Spacer()
                        if gameManager.timerEnabled {
                            HStack(spacing: 6) {
                                Image(systemName: "timer")
                                    .font(.system(size: 19))
                                    .foregroundColor(.accentColor)
                                Text(timerString)
                                    .font(.headline.monospacedDigit())
                                    .foregroundColor(.accentColor)
                            }
                            .padding(.trailing, 4)
                        }
                    }
                    .frame(height: topBarHeight)
                    .padding(.top, 6)
                    .padding(.horizontal)

                    GeometryReader { scentGeo in
                        HStack(spacing: 18) {
                            // Always use gameManager.scentBoxes in order provided, never shuffled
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
                                                withAnimation {
                                                    if let selectedCard = selectedCardID {
                                                        // Record move before assignment
                                                        moveHistory.append(MoveRecord(previousAssignments: cardAssignments, description: "Assign card to box"))
                                                        cardAssignments[box.id] = selectedCard
                                                        selectedCardID = nil
                                                        selectedBoxID = nil
                                                        // After change update undo/reset states
                                                        canUndo = true
                                                        canReset = !cardAssignments.isEmpty
                                                    } else {
                                                        // Toggle selection of box
                                                        if selectedBoxID == box.id {
                                                            selectedBoxID = nil
                                                        } else {
                                                            selectedBoxID = box.id
                                                        }
                                                    }
                                                }
                                            }
                                            .onDrop(of: ["public.text"], isTargeted: nil) { providers in
                                                if let first = providers.first {
                                                    _ = first.loadObject(ofClass: String.self) { string, error in
                                                        if let idString = string, let uuid = UUID(uuidString: idString) {
                                                            DispatchQueue.main.async {
                                                                withAnimation(.easeInOut(duration: 0.25)) {
                                                                    // Only assign if not already assigned to a box
                                                                    if !(cardAssignments.values.contains(uuid)) {
                                                                        // Record move before assignment
                                                                        moveHistory.append(MoveRecord(previousAssignments: cardAssignments, description: "Assign card to box via drop"))
                                                                        cardAssignments[box.id] = uuid
                                                                        selectedCardID = nil
                                                                        selectedBoxID = nil
                                                                        // After change update undo/reset states
                                                                        canUndo = true
                                                                        canReset = !cardAssignments.isEmpty
                                                                    }
                                                                    // else: could add shake/fade animation for invalid drop
                                                                }
                                                            }
                                                        }
                                                    }
                                                    return true
                                                }
                                                return false
                                            }

                                        // Show assigned card on top if any
                                        if let assignedCardID = cardAssignments[box.id],
                                           let assignedLogo = shuffledRideLogos.first(where: { $0.id == assignedCardID }) {
                                            RideLogoCard(logo: assignedLogo, height: fixedHeight, width: fixedWidth, cornerRadius: cardCornerRadius)
                                                .overlay(
                                                    RoundedRectangle(cornerRadius: cardCornerRadius)
                                                        .stroke(selectedCardID == assignedCardID ? Color.accentColor : Color.clear, lineWidth: 3)
                                                )
                                                .shadow(color: selectedCardID == assignedCardID ? Color.accentColor.opacity(0.6) : Color.black.opacity(0.06), radius: selectedCardID == assignedCardID ? 8 : 3, y: selectedCardID == assignedCardID ? 4 : 2)
                                                // Double tap to unassign the card from the box with animation
                                                .onTapGesture(count: 2) {
                                                    withAnimation(.easeInOut(duration: 0.25)) {
                                                        // Record move before unassignment
                                                        moveHistory.append(MoveRecord(previousAssignments: cardAssignments, description: "Unassign card via double tap"))
                                                        cardAssignments[box.id] = nil
                                                        // Clear selection if this card was selected
                                                        if selectedCardID == assignedCardID {
                                                            selectedCardID = nil
                                                        }
                                                        // After change update undo/reset states
                                                        canUndo = true
                                                        canReset = !cardAssignments.isEmpty
                                                    }
                                                }
                                                // Both drag-out and double-tap unassign the card
                                                .draggable(assignedCardID.uuidString) {
                                                    // Future: dragging from box to hand to unassign (not implemented yet)
                                                    // Placeholder for drag item preview:
                                                    RideLogoCard(logo: assignedLogo, height: fixedHeight, width: fixedWidth, cornerRadius: cardCornerRadius)
                                                }
                                        }
                                    }
                                    Text(box.label)
                                        .font(.subheadline.bold())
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
                            let minH: CGFloat = 700
                            let maxH: CGFloat = 900
                            let t = max(0, min(1, (geo.size.height - minH) / (maxH - minH)))
                            let offsetBottom = (geo.size.height / 3) - scentGeo.size.height
                            // Offset top is slightly below the bottom of top third on smallest screens to keep boxes from being too high
                            let offsetTop = (geo.size.height / 3) - scentGeo.size.height - 0.07 * geo.size.height
                            return t * offsetBottom + (1 - t) * offsetTop
                        }())
                    }
                    .frame(height: fixedHeight + scentCardLabelHeightScaled) // fix GeometryReader height

                    // Removed Spacers above and below scent boxes

                    GeometryReader { innerGeo in
                        VStack {
                            Spacer() // Push ride logos down within this area
                            // Ride Logo Deck: use shuffledRideLogos instead of gameManager.rideLogos

                            // Filter ride logos that are NOT assigned to any box
                            let assignedCardIDs = Set(cardAssignments.values)
                            let unassignedLogos = shuffledRideLogos.filter { !assignedCardIDs.contains($0.id) }

                            if unassignedLogos.count <= cardsPerRow {
                                let totalWidth = CGFloat(unassignedLogos.count) * fixedWidth + CGFloat(max(0, unassignedLogos.count - 1)) * 18
                                let fits = totalWidth + 48 <= innerGeo.size.width
                                if fits {
                                    HStack(spacing: 18) {
                                        ForEach(unassignedLogos) { logo in
                                            Button {
                                                withAnimation(.easeInOut(duration: 0.3)) {
                                                    if let selectedBox = selectedBoxID {
                                                        // Record move before assignment
                                                        moveHistory.append(MoveRecord(previousAssignments: cardAssignments, description: "Assign card to box"))
                                                        cardAssignments[selectedBox] = logo.id
                                                        selectedCardID = nil
                                                        selectedBoxID = nil
                                                        // After change update undo/reset states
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
                                                // Update recentRideLogoIDs and nextGradientColorSlot to affect radial gradient colors
                                                // Only applies to ride cards in hand (unassigned) and uses shuffledRideLogos for lookup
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
                                        }
                                    }
                                    .frame(maxWidth: .infinity, alignment: .center)
                                    .frame(height: fixedHeight + (row1HasLabel ? cardLabelHeightScaled : 0))
                                    .padding(.horizontal, 24 * paddingScale) // Changed to paddingScale
                                } else {
                                    ScrollView(.horizontal, showsIndicators: false) {
                                        HStack(spacing: 18) {
                                            ForEach(unassignedLogos) { logo in
                                                Button {
                                                    withAnimation(.easeInOut(duration: 0.3)) {
                                                        if let selectedBox = selectedBoxID {
                                                            // Record move before assignment
                                                            moveHistory.append(MoveRecord(previousAssignments: cardAssignments, description: "Assign card to box"))
                                                            cardAssignments[selectedBox] = logo.id
                                                            selectedCardID = nil
                                                            selectedBoxID = nil
                                                            // After change update undo/reset states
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
                                                    // Update recentRideLogoIDs and nextGradientColorSlot to affect radial gradient colors
                                                    // Only applies to ride cards in hand (unassigned) and uses shuffledRideLogos for lookup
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
                                            }
                                        }
                                    }
                                    .frame(height: fixedHeight + (row1HasLabel ? cardLabelHeightScaled : 0))
                                    .padding(.horizontal, 24 * paddingScale) // Changed to paddingScale
                                }
                            } else {
                                // Split into two rows with centered HStacks
                                // Split unassigned logos into rows
                                let splitIndexUnassigned = min(cardsPerRow, unassignedLogos.count)
                                let row1Unassigned = unassignedLogos.prefix(splitIndexUnassigned)
                                let row2Unassigned = unassignedLogos.suffix(unassignedLogos.count - splitIndexUnassigned)
                                
                                VStack(spacing: (rowSpacing + (row1HasLabel || row2HasLabel ? cardLabelHeightScaled : 0)) * rowSpacingScale) { // Changed to rowSpacingScale
                                    HStack(spacing: 18) {
                                        ForEach(row1Unassigned) { logo in
                                            Button {
                                                withAnimation(.easeInOut(duration: 0.3)) {
                                                    if let selectedBox = selectedBoxID {
                                                        // Record move before assignment
                                                        moveHistory.append(MoveRecord(previousAssignments: cardAssignments, description: "Assign card to box"))
                                                        cardAssignments[selectedBox] = logo.id
                                                        selectedCardID = nil
                                                        selectedBoxID = nil
                                                        // After change update undo/reset states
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
                                                // Update recentRideLogoIDs and nextGradientColorSlot to affect radial gradient colors
                                                // Only applies to ride cards in hand (unassigned) and uses shuffledRideLogos for lookup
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
                                        }
                                    }
                                    .frame(maxWidth: .infinity, alignment: .center)
                                    .frame(height: fixedHeight + (row1HasLabel ? cardLabelHeightScaled : 0))
                                    .padding(.horizontal, 24 * paddingScale) // Changed to paddingScale
                                    
                                    HStack(spacing: 18) {
                                        ForEach(row2Unassigned) { logo in
                                            Button {
                                                withAnimation(.easeInOut(duration: 0.3)) {
                                                    if let selectedBox = selectedBoxID {
                                                        // Record move before assignment
                                                        moveHistory.append(MoveRecord(previousAssignments: cardAssignments, description: "Assign card to box"))
                                                        cardAssignments[selectedBox] = logo.id
                                                        selectedCardID = nil
                                                        selectedBoxID = nil
                                                        // After change update undo/reset states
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
                                                // Update recentRideLogoIDs and nextGradientColorSlot to affect radial gradient colors
                                                // Only applies to ride cards in hand (unassigned) and uses shuffledRideLogos for lookup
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
                                        }
                                    }
                                    .frame(maxWidth: .infinity, alignment: .center)
                                    .frame(height: fixedHeight + (row2HasLabel ? cardLabelHeightScaled : 0))
                                    .padding(.horizontal, 24 * paddingScale) // Changed to paddingScale
                                }
                            }

                            Spacer() // Push ride logos up within this area
                        }
                        .frame(height: innerGeo.size.height)
                    }
                    // No additional Spacer after ride logos - layout controlled by flexible spacers

                }
                .scaleEffect(scale, anchor: .top)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                .onAppear {
                    // Fix card sizes on first appearance of this layout
                    if fixedCardHeight == nil {
                        fixedCardHeight = cardHeight
                        fixedCardWidth = cardWidth
                    }
                }
            }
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
                .confirmationDialog("Submit your assignments?", isPresented: $showSubmitConfirm, titleVisibility: .visible) {
                    Button("Submit", role: .destructive) {
                        // Submission logic (stub)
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
            timer = Timer.scheduledTimer(withTimeInterval: 1.0 / 12.0, repeats: true) { _ in
                DispatchQueue.main.async {
                    let rotationPeriod = gameManager.timerEnabled ? Double(gameManager.timerDuration) : 60.0
                    angle += (2 * .pi) / (rotationPeriod * 12) // rotationPeriod seconds for full turn at 12 FPS
                    if angle > 2 * .pi {
                        angle -= 2 * .pi
                    }
                }
            }
            // Update canUndo/canReset initial states on appear
            canUndo = !moveHistory.isEmpty
            canReset = !cardAssignments.isEmpty
        }
        .onDisappear {
            timer?.invalidate()
            timer = nil
        }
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

        RideLogo(id: UUID(), imageName: "hex-logo", name: "Hex", showName: false, backgroundColor: CodableColor(UIColor.systemTeal))
    ]
    return GamePlayView().environmentObject(manager)
}

