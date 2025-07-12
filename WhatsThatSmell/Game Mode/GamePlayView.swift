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

    private var backgroundGradientColors: [Color] {
        let logos = recentRideLogoIDs.compactMap { id in
            gameManager.rideLogos.first(where: { $0.id == id })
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
                .padding(.top, 6)
                .padding(.horizontal)

                // Scent Boxes area (pixel-perfect centered, no scroll)
                HStack(spacing: 18) {
                    ForEach(gameManager.scentBoxes) { box in
                        VStack(spacing: 7) {
                            ScentBoxCard(box: box)
                            Text(box.label)
                                .font(.subheadline.bold())
                                .multilineTextAlignment(.center)
                                .frame(width: 140)
                                .foregroundColor(.primary)
                        }
                    }
                }
                .frame(height: 210)
                .frame(maxWidth: .infinity, alignment: .center)
                .padding(.horizontal, 8)
                .padding(.top, 2)
                
                Spacer().frame(height: 36)

                // Ride Logo Deck: use new approach
                if gameManager.rideLogos.count <= 5 {
                    GeometryReader { geo in
                        let totalWidth = CGFloat(gameManager.rideLogos.count) * 140 + CGFloat(max(0, gameManager.rideLogos.count - 1)) * 18
                        let fits = totalWidth + 48 <= geo.size.width
                        if fits {
                            HStack(spacing: 18) {
                                ForEach(gameManager.rideLogos) { logo in
                                    Button {
                                        withAnimation(.easeInOut(duration: 1)) {
                                            if let existingIndex = recentRideLogoIDs.firstIndex(of: logo.id) {
                                                // Replace the existing slot with the tapped logo's id (in-place update)
                                                recentRideLogoIDs[existingIndex] = logo.id
                                            } else {
                                                if recentRideLogoIDs.count < 3 {
                                                    // Fill up the array until it has 3 items
                                                    recentRideLogoIDs.append(logo.id)
                                                    if recentRideLogoIDs.count == 3 {
                                                        nextGradientColorSlot = (recentRideLogoIDs.count - 1) % 3
                                                    }
                                                } else {
                                                    // Replace the element at nextGradientColorSlot
                                                    recentRideLogoIDs[nextGradientColorSlot] = logo.id
                                                    nextGradientColorSlot = (nextGradientColorSlot + 1) % 3
                                                }
                                            }
                                        }
                                    } label: {
                                        RideLogoCard(logo: logo)
                                    }
                                    .buttonStyle(PlainButtonStyle())
                                }
                            }
                            .frame(maxWidth: .infinity, alignment: .center)
                            .frame(height: 180)
                            .padding(.horizontal, 24)
                        } else {
                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 18) {
                                    ForEach(gameManager.rideLogos) { logo in
                                        Button {
                                            withAnimation(.easeInOut(duration: 1)) {
                                                if let existingIndex = recentRideLogoIDs.firstIndex(of: logo.id) {
                                                    // Replace the existing slot with the tapped logo's id (in-place update)
                                                    recentRideLogoIDs[existingIndex] = logo.id
                                                } else {
                                                    if recentRideLogoIDs.count < 3 {
                                                        // Fill up the array until it has 3 items
                                                        recentRideLogoIDs.append(logo.id)
                                                        if recentRideLogoIDs.count == 3 {
                                                            nextGradientColorSlot = (recentRideLogoIDs.count - 1) % 3
                                                        }
                                                    } else {
                                                        // Replace the element at nextGradientColorSlot
                                                        recentRideLogoIDs[nextGradientColorSlot] = logo.id
                                                        nextGradientColorSlot = (nextGradientColorSlot + 1) % 3
                                                    }
                                                }
                                            }
                                        } label: {
                                            RideLogoCard(logo: logo)
                                        }
                                        .buttonStyle(PlainButtonStyle())
                                    }
                                }
                            }
                            .frame(height: 180)
                            .padding(.horizontal, 24)
                        }
                    }
                    .frame(height: 180)
                } else {
                    // Split into two rows with centered HStacks
                    let splitIndex = (gameManager.rideLogos.count + 1) / 2
                    let row1 = gameManager.rideLogos.prefix(splitIndex)
                    let row2 = gameManager.rideLogos.suffix(gameManager.rideLogos.count - splitIndex)
                    VStack(spacing: 18) {
                        HStack(spacing: 18) {
                            ForEach(row1) { logo in
                                Button {
                                    withAnimation(.easeInOut(duration: 1)) {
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
                                    RideLogoCard(logo: logo)
                                }
                                .buttonStyle(PlainButtonStyle())
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .center)
                        .frame(height: 180)
                        .padding(.horizontal, 24)
                        
                        HStack(spacing: 18) {
                            ForEach(row2) { logo in
                                Button {
                                    withAnimation(.easeInOut(duration: 1)) {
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
                                    RideLogoCard(logo: logo)
                                }
                                .buttonStyle(PlainButtonStyle())
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .center)
                        .frame(height: 180)
                        .padding(.horizontal, 24)
                    }
                }

                Spacer(minLength: 16)

                // Removed Submit Button here

                // Removed Help/info icon (bottom right) here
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
                        // Undo logic (stub)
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
                        // Reset logic executed directly
                        canUndo = false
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
            timerValue = Int(gameManager.timerDuration)
            if recentRideLogoIDs.isEmpty {
                recentRideLogoIDs = Array(gameManager.rideLogos.prefix(3).map { $0.id })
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
    var body: some View {
        VStack {
            Spacer()
            Image(systemName: "shippingbox")
                .resizable()
                .scaledToFit()
                .frame(width: 60, height: 60)
                .foregroundColor(.accentColor)
            Spacer()
        }
        .frame(width: 140, height: 180)
        .background(.ultraThinMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .shadow(color: .black.opacity(0.07), radius: 4, y: 2)
    }
}

private struct RideLogoCard: View {
    let logo: RideLogo
    var body: some View {
        VStack(spacing: 7) {
            logo.displayedImage
                .resizable()
                .scaledToFit()
                .frame(width: 100, height: 100)
                .clipShape(RoundedRectangle(cornerRadius: 12))
                .shadow(radius: 2)
            if logo.showName {
                Text(logo.name)
                    .font(.caption)
                    .foregroundColor(.primary)
                    .lineLimit(2)
                    .frame(maxWidth: 95)
            }
        }
        .frame(width: 140, height: 180)
        .background(
            ZStack {
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(.ultraThinMaterial)
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(logo.backgroundColor.swiftUIColor.opacity(0.18))
            }
        )
        .clipShape(RoundedRectangle(cornerRadius: 18))
        .shadow(color: .black.opacity(0.06), radius: 3, y: 2)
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
        RideLogo(id: UUID(), imageName: "splash-logo", name: "Splash Landings", showName: true, backgroundColor: CodableColor(UIColor.systemYellow)),
        RideLogo(id: UUID(), imageName: "altonmanor-logo", name: "The Curse at Alton Manor", showName: false, backgroundColor: CodableColor(UIColor.purple)),
        RideLogo(id: UUID(), imageName: "wickerman-logo", name: "Wicker Man", showName: true, backgroundColor: CodableColor(UIColor.red)),
        RideLogo(id: UUID(), imageName: "wickerman-logo", name: "Wicker Man", showName: true, backgroundColor: CodableColor(UIColor.red)),
        RideLogo(id: UUID(), imageName: "gangsta-logo", name: "Gangsta Granny", showName: true, backgroundColor: CodableColor(UIColor.systemGreen)),
        RideLogo(id: UUID(), imageName: "splash-logo", name: "Splash Landings", showName: true, backgroundColor: CodableColor(UIColor.systemYellow)),
        RideLogo(id: UUID(), imageName: "altonmanor-logo", name: "The Curse at Alton Manor", showName: false, backgroundColor: CodableColor(UIColor.purple)),
        RideLogo(id: UUID(), imageName: "wickerman-logo", name: "Wicker Man", showName: true, backgroundColor: CodableColor(UIColor.red)),
        RideLogo(id: UUID(), imageName: "hex-logo", name: "Hex", showName: false, backgroundColor: CodableColor(UIColor.systemTeal))
    ]
    return GamePlayView().environmentObject(manager)
}
