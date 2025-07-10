import SwiftUI
import LocalAuthentication

struct HomeView: View {
    @EnvironmentObject var gameManager: GameManager
    @State private var animate = false

    @State private var tapCount = 0
    @State private var lastTapDate: Date? = nil
    @State private var showPINOverlay = false
    @State private var enteredPIN = ""
    @State private var pinError = false
    @State private var animateError = false
    @State private var logoRotation: Angle = .degrees(0)
    @State private var gameLogoCenterY: CGFloat = 0

    @State private var firstName: String = ""
    @State private var lastName: String = ""
    
    @State private var showNameEntry = false

    @State private var splitViewVisibility: NavigationSplitViewVisibility = .automatic
    
    @State private var playButtonPulse = false

    private let correctPIN = "1234"

    private var floatingLogos: some View {
        TimelineView(.animation) { (timeline: TimelineViewDefaultContext) in
            let time = timeline.date.timeIntervalSinceReferenceDate
            GeometryReader { geo in
                let center = CGPoint(
                    x: geo.size.width / 2,
                    y: geo.size.height / 2
                )
                let radius = min(geo.size.width, geo.size.height) / 3.2
                let logoSize = min(geo.size.width, geo.size.height) / 7
                let speed = 0.03

                let floatingRideLogos = gameManager.rideLogos.enumerated().map { (index, rideLogo) -> AnyView in
                    let baseAngle = Double(index) / Double(gameManager.rideLogos.count) * 360
                    let totalAngle = baseAngle + (time * speed * 360)
                    let angleInRadians = Angle.degrees(totalAngle).radians
                    let x = center.x + radius * CGFloat(cos(angleInRadians))
                    let y = center.y + radius * CGFloat(sin(angleInRadians))

                    return AnyView(
                        rideLogo.displayedImage
                            .resizable()
                            .scaledToFit()
                            .frame(width: logoSize, height: logoSize)
                            .background(Circle().fill(Color(rideLogo.backgroundColor.color).opacity(0.3)))
                            .opacity(0.5)
                            .position(x: x, y: y)
                    )
                }

                ZStack {
                    ForEach(Array(floatingRideLogos.enumerated()), id: \.offset) { idx, logo in
                        logo
                    }
                }
            }
        }
    }

    private var pinOverlay: some View {
        ZStack {
            Color.black.opacity(0.5)
                .ignoresSafeArea()
                .onTapGesture {
                    withAnimation {
                        showPINOverlay = false
                        pinError = false
                        enteredPIN = ""
                    }
                }

            VStack(spacing: 24) {
                Text("Enter Admin PIN")
                    .font(.title2)
                    .foregroundColor(.white)

                HStack(spacing: 12) {
                    ForEach(0..<4) { i in
                        Circle()
                            .fill(i < enteredPIN.count ? Color.white : Color.gray.opacity(0.3))
                            .frame(width: 16, height: 16)
                    }
                }
                .scaleEffect(animateError ? 1.2 : 1.0)
                .animation(.default, value: animateError)

                VStack(spacing: 12) {
                    ForEach([["1", "2", "3"], ["4", "5", "6"], ["7", "8", "9"], ["←", "0", "OK"]], id: \.self) { row in
                        HStack(spacing: 16) {
                            ForEach(row, id: \.self) { key in
                                Button(action: {
                                    handleKeyTap(key)
                                }) {
                                    Text(key)
                                        .font(.title2)
                                        .frame(width: 60, height: 60)
                                        .background(.ultraThinMaterial)
                                        .clipShape(Circle())
                                        .foregroundColor(.white)
                                }
                            }
                        }
                    }
                }

                if pinError {
                    Text("Incorrect PIN")
                        .foregroundColor(.red)
                        .transition(.opacity)
                }
            }
            .padding()
            .background(Material.ultraThin)
            .cornerRadius(20)
            .frame(maxWidth: 320)
        }
    }

    var body: some View {
        if gameManager.currentView == CurrentView.admin {
            AdminView(branding: $gameManager.branding, splitViewVisibility: $splitViewVisibility) {
                gameManager.currentView = CurrentView.home
            }
            .environmentObject(gameManager)
        } else {
            ZStack {
                GlassBackground()

                // Floating ride logos around game logo
                floatingLogos

                GeometryReader { geo in
                    VStack {
                        Spacer()
                        VStack(spacing: 0) {
                            Image("gameLogo")
                                .resizable()
                                .scaledToFit()
                                .frame(minHeight: 160, maxHeight: 360)
                                .layoutPriority(1)
                                .scaleEffect(animate ? 1 : 0.8)
                                .animation(.easeOut(duration: 1), value: animate)
                                .background(
                                    GeometryReader { geo in
                                        Color.clear
                                            .preference(key: GameLogoCenterKey.self, value: geo.frame(in: .global).midY)
                                    }
                                )
                                .offset(y: showNameEntry ? 50 : 0)
                                .animation(.easeInOut(duration: 0.38), value: showNameEntry)

                            ZStack {
                                if showNameEntry {
                                    VStack(spacing: 16) {
                                        TextField("First Name", text: $firstName)
                                            .textFieldStyle(.roundedBorder)
                                            .padding(.horizontal)
                                        TextField("Last Name", text: $lastName)
                                            .textFieldStyle(.roundedBorder)
                                            .padding(.horizontal)
                                        Button(action: {
                                            gameManager.firstName = firstName
                                            gameManager.lastName = lastName
                                        }) {
                                            Text("Start Game")
                                                .font(.headline)
                                                .frame(maxWidth: .infinity)
                                                .padding()
                                                .background(.ultraThinMaterial)
                                                .clipShape(RoundedRectangle(cornerRadius: 12))
                                        }
                                        .padding(.horizontal)
                                    }
                                    .padding(.top, 8)
                                    .frame(maxWidth: 380)
                                    .padding()
                                    .background(
                                        ZStack {
                                            RoundedRectangle(cornerRadius: 34, style: .continuous)
                                                .fill(.ultraThinMaterial)
                                            RoundedRectangle(cornerRadius: 34, style: .continuous)
                                                .stroke(LinearGradient(
                                                    gradient: Gradient(colors: [Color.white.opacity(0.38), Color.white.opacity(0.1)]),
                                                    startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 1.5)
                                            RoundedRectangle(cornerRadius: 34, style: .continuous)
                                                .strokeBorder(Color.white.opacity(0.12), lineWidth: 6)
                                                .blur(radius: 1)
                                                .offset(y: 2)
                                        }
                                    )
                                    .cornerRadius(34)
                                    .shadow(color: Color.black.opacity(0.09), radius: 18, y: 8)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 34, style: .continuous)
                                            .stroke(Color.white.opacity(0.08), lineWidth: 1)
                                    )
                                    .padding(.horizontal, 20)
                                    .onTapGesture { /* absorb taps */ }
                                } else {
                                    Image("playButton")
                                        .resizable()
                                        .scaledToFit()
                                        .frame(minHeight: 100, maxHeight: 120)
                                        .scaleEffect(playButtonPulse ? 1.2 : 0.85)
                                        .animation(Animation.easeInOut(duration: 1.2).repeatForever(autoreverses: true), value: playButtonPulse)
                                        .padding(.top, -80)
                                        .onTapGesture {
                                            withAnimation { showNameEntry = true }
                                        }
                                        .onAppear {
                                            playButtonPulse = false
                                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.01) {
                                                playButtonPulse = true
                                            }
                                        }
                                }
                            }
                        }
                        Spacer()
                    }
                    .frame(width: geo.size.width, height: geo.size.height)
                }

                if showNameEntry {
                    Color.black.opacity(0.001)
                        .ignoresSafeArea()
                        .onTapGesture {
                            withAnimation {
                                showNameEntry = false
                            }
                        }
                }

                // Top-right AS logo
                VStack {
                    HStack {
                        Spacer()
                        Image(gameManager.branding == .attractionSource ? "attractionsource-icon-white" : "towerstimes-icon-white")
                            .resizable()
                            .aspectRatio(contentMode: .fit)
                            .frame(width: 100, height: 100)
                            .onTapGesture {
                                let now = Date()
                                if let lastTap = lastTapDate, now.timeIntervalSince(lastTap) < 1.0 {
                                    tapCount += 1
                                } else {
                                    tapCount = 1
                                }
                                lastTapDate = now
                                if tapCount >= 3 {
                                    showPINOverlay = true
                                    authenticateBiometrically()
                                    tapCount = 0
                                    lastTapDate = nil
                                }
                            }
                            .padding(.top, 16)
                            .padding(.trailing, 16)
                    }
                    Spacer()
                }

                // PIN Overlay
                if showPINOverlay {
                    pinOverlay
                }
            }
            .onAppear {
                animate = true
                playButtonPulse = true
                withAnimation(Animation.linear(duration: 10).repeatForever(autoreverses: false)) {
                    logoRotation = .degrees(360)
                }
            }
            .onPreferenceChange(GameLogoCenterKey.self) { value in
                gameLogoCenterY = value
            }
        }
    }

    private func handleKeyTap(_ key: String) {
        switch key {
        case "←":
            if !enteredPIN.isEmpty {
                enteredPIN.removeLast()
            }
        case "OK":
            if enteredPIN == correctPIN {
                withAnimation {
                    gameManager.currentView = CurrentView.admin
                    showPINOverlay = false
                    pinError = false
                    enteredPIN = ""
                }
            } else {
                withAnimation {
                    pinError = true
                    animateError = true
                }
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
                    animateError = false
                    enteredPIN = ""
                }
            }
        default:
            if enteredPIN.count < 4 {
                enteredPIN.append(key)
                if enteredPIN.count == 4 {
                    if enteredPIN == correctPIN {
                        withAnimation {
                            gameManager.currentView = CurrentView.admin
                            showPINOverlay = false
                            pinError = false
                            enteredPIN = ""
                        }
                    }
                }
            }
        }
    }

    private func authenticateBiometrically() {
        let context = LAContext()
        var error: NSError?

        if context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: &error) {
            let reason = "Authenticate to access the admin area."

            context.evaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, localizedReason: reason) { success, _ in
                DispatchQueue.main.async {
                    if success {
                        withAnimation {
                            gameManager.currentView = CurrentView.admin
                            showPINOverlay = false
                        }
                    }
                }
            }
        }
    }
}

struct GameLogoCenterKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = nextValue()
    }
}

