import SwiftUI
import LocalAuthentication

private enum LogoAnimationType {
    case spin, popOutFade, flip, shrinkReappear
}

private struct LogoAnimationState {
    var rotation: Angle = .zero
    var offset: CGSize = .zero
    var scale: CGFloat = 1.0
    var opacity: Double = 1.0
    var flipY: Double = 0.0
    var bgColor: Color? = nil
    var animating = false
}

struct HomeView: View {
    @EnvironmentObject var gameManager: GameManager
    @Binding var showInstructions: Bool
    @State private var animate = false

    @State private var tapCount = 0
    @State private var lastTapDate: Date? = nil
    @State private var showPINOverlay = false
    @State private var enteredPIN = ""
    @State private var pinError = false
    @State private var animateError = false
    @State private var logoRotation: Angle = .degrees(0)
    @State private var gameLogoCenterY: CGFloat = 0
    
    @State private var splitViewVisibility: NavigationSplitViewVisibility = .automatic
    
    @State private var playButtonPulse = false

    @State private var logoAnimationStates: [Int: LogoAnimationState] = [:]
    
    @State private var gradientColors: [Color] = [Color.blue, Color.purple]

    @StateObject private var keyboardObserver = KeyboardObserver()
    
    @State private var biometricAuthInProgress = false
    @State private var biometricTimeoutTimer: Timer? = nil
    private let biometricTimeoutInterval: TimeInterval = 12.0

    @State private var adminPIN: String = "1234"
    
    // MARK: - New inactivity and auto-animation timers
    
    @State private var inactivityTimer: Timer? = nil
    @State private var autoAnimationTimer: Timer? = nil
    
    private let inactivityInterval: TimeInterval = 10.0
    private let autoAnimationInterval: TimeInterval = 3.0
    
    // Resets the inactivity timer; when it fires, starts the auto logo animation timer
    private func resetInactivityTimer() {
        DispatchQueue.main.async {
            inactivityTimer?.invalidate()
            inactivityTimer = Timer.scheduledTimer(withTimeInterval: inactivityInterval, repeats: false) { _ in
                // Must call on main thread due to MainActor isolation of gameManager and state
                DispatchQueue.main.async {
                    startAutoLogoAnimation()
                }
            }
        }
    }
    
    // Starts repeating timer to animate random logos at intervals
    private func startAutoLogoAnimation() {
        DispatchQueue.main.async {
            autoAnimationTimer?.invalidate()
            autoAnimationTimer = Timer.scheduledTimer(withTimeInterval: autoAnimationInterval, repeats: true) { _ in
                // Must access gameManager and state on main thread due to MainActor isolation
                DispatchQueue.main.async {
                    guard !gameManager.rideLogos.isEmpty else { return }
                    let randomIndex = Int.random(in: 0..<gameManager.rideLogos.count)
                    // Pass dummy positions (CGPoint.zero) and center (CGPoint.zero) since we don't have exact geometry here
                    triggerLogoEasterEgg(for: randomIndex, at: .zero, center: .zero)
                }
            }
        }
    }
    
    // Stops auto animation timer
    private func stopAutoLogoAnimation() {
        DispatchQueue.main.async {
            autoAnimationTimer?.invalidate()
            autoAnimationTimer = nil
        }
    }
    
    // Registers user activity: stops auto animation and resets inactivity timer
    private func registerUserActivity() {
        stopAutoLogoAnimation()
        resetInactivityTimer()
    }

    private func updateGradientColors() {
        if gameManager.rideLogos.count >= 2 {
            let bgColors = gameManager.rideLogos.map { Color($0.backgroundColor.color) }
            let firstIdx = Int.random(in: 0..<bgColors.count)
            var secondIdx: Int
            repeat {
                secondIdx = Int.random(in: 0..<bgColors.count)
            } while secondIdx == firstIdx
            withAnimation { gradientColors = [bgColors[firstIdx], bgColors[secondIdx]] }
        }
    }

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
                    
                    let state = logoAnimationStates[index] ?? LogoAnimationState()
                    let rotated = ZStack {
                        rideLogo.displayedImage
                            .resizable()
                            .scaledToFit()
                            .frame(width: logoSize, height: logoSize)
                            .clipShape(Circle())
                            .background(
                                Group {
                                    if let bgColor = state.bgColor {
                                        bgColor
                                    } else {
                                        Circle().fill(Color(rideLogo.backgroundColor.color).opacity(0.3))
                                    }
                                }
                            )
                            .opacity(state.opacity * 0.6)
                            .rotationEffect(state.rotation)
                            .rotation3DEffect(Angle(degrees: state.flipY), axis: (x: 0, y: 1, z: 0))
                            .scaleEffect(state.scale)
                            .offset(state.offset)
                            .animation(.easeInOut(duration: 0.96), value: state.rotation)
                            .animation(.interpolatingSpring(stiffness: 160, damping: 15), value: state.offset)
                            .animation(.default, value: state.scale)
                            .animation(.default, value: state.opacity)
                            .animation(.default, value: state.flipY)
                            .animation(.default, value: state.bgColor)
                    }
                    .onTapGesture {
                        registerUserActivity()
                        triggerLogoEasterEgg(for: index, at: CGPoint(x: x, y: y), center: center)
                    }
                    return AnyView(rotated.position(x: x, y: y))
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
                    registerUserActivity()
                    DispatchQueue.main.async {
                        biometricTimeoutTimer?.invalidate()
                        biometricTimeoutTimer = nil
                        biometricAuthInProgress = false
                        withAnimation {
                            showPINOverlay = false
                            pinError = false
                            enteredPIN = ""
                        }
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
                                    registerUserActivity()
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
            
            if biometricAuthInProgress {
                ZStack {
                    Color.black.opacity(0.6)
                        .ignoresSafeArea()
                    VStack(spacing: 16) {
                        ProgressView()
                            .progressViewStyle(CircularProgressViewStyle(tint: .white))
                            .scaleEffect(1.8)
                        Text("Waiting for Face ID...")
                            .foregroundColor(.white)
                            .font(.headline)
                    }
                    .padding(40)
                    .background(.ultraThinMaterial)
                    .cornerRadius(16)
                }
                .transition(.opacity)
            }
        }
        .onDisappear {
            DispatchQueue.main.async {
                biometricTimeoutTimer?.invalidate()
                biometricTimeoutTimer = nil
                biometricAuthInProgress = false
            }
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
                LinearGradient(gradient: Gradient(colors: gradientColors), startPoint: .topLeading, endPoint: .bottomTrailing)
                    .ignoresSafeArea()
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
                                .scaleEffect(1.13, anchor: .center)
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
                                .offset(y: (keyboardObserver.keyboardHeight > 0) ? 50 : 0)
                                .animation(.easeInOut(duration: 0.38), value: keyboardObserver.keyboardHeight)
                                .onTapGesture {
                                    registerUserActivity()
                                    updateGradientColors()
                                }

                            ZStack {
                                Image("playButton")
                                    .resizable()
                                    .scaledToFit()
                                    .frame(minHeight: 100, maxHeight: 120)
                                    .scaleEffect(playButtonPulse ? 1.2 : 0.85)
                                    .animation(Animation.easeInOut(duration: 1.2).repeatForever(autoreverses: true), value: playButtonPulse)
                                    .padding(.top, -80)
                                    .onTapGesture {
                                        registerUserActivity()
                                        showInstructions = true
                                    }
                                    .onAppear {
                                        playButtonPulse = false
                                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.01) {
                                            playButtonPulse = true
                                        }
                                    }
                            }
                        }
                        Spacer()
                    }
                    .frame(width: geo.size.width, height: geo.size.height)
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
                                registerUserActivity()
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
            .ignoresSafeArea(.keyboard)
            .fullScreenCover(isPresented: $showInstructions) {
                InstructionsView()
            }
            .onAppear {
                updateGradientColors()
                animate = true
                playButtonPulse = true
                withAnimation(Animation.linear(duration: 10).repeatForever(autoreverses: false)) {
                    logoRotation = .degrees(360)
                }
                // Load admin PIN from UserDefaults
                adminPIN = UserDefaults.standard.string(forKey: "adminPIN") ?? "1234"
                // Start inactivity timer on appear
                resetInactivityTimer()
            }
            .onPreferenceChange(GameLogoCenterKey.self) { value in
                gameLogoCenterY = value
            }
            .onDisappear {
                DispatchQueue.main.async {
                    biometricTimeoutTimer?.invalidate()
                    biometricTimeoutTimer = nil
                    biometricAuthInProgress = false
                    inactivityTimer?.invalidate()
                    inactivityTimer = nil
                    autoAnimationTimer?.invalidate()
                    autoAnimationTimer = nil
                }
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
            if enteredPIN == adminPIN {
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
                    if enteredPIN == adminPIN {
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
            biometricAuthInProgress = true
            biometricTimeoutTimer?.invalidate()
            biometricTimeoutTimer = Timer.scheduledTimer(withTimeInterval: biometricTimeoutInterval, repeats: false) { _ in
                DispatchQueue.main.async {
                    biometricAuthInProgress = false
                    showPINOverlay = false
                }
            }
            
            let reason = "Authenticate to access the admin area."

            context.evaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, localizedReason: reason) { success, evaluateError in
                DispatchQueue.main.async {
                    biometricTimeoutTimer?.invalidate()
                    biometricTimeoutTimer = nil
                    biometricAuthInProgress = false
                    if success {
                        withAnimation {
                            gameManager.currentView = CurrentView.admin
                            showPINOverlay = false
                        }
                    }
                    // Removed dismissal of PIN overlay on biometric failure/cancel
                }
            }
        }
    }
    
    private func triggerLogoEasterEgg(for index: Int, at position: CGPoint, center: CGPoint) {
        let allTypes: [LogoAnimationType] = [.spin, .popOutFade, .flip, .shrinkReappear]
        let type = allTypes.randomElement()!
        switch type {
        case .spin:
            logoAnimationStates[index] = LogoAnimationState(rotation: .degrees(0), offset: .zero, animating: true)
            withAnimation(.easeInOut(duration: 1.0)) {
                logoAnimationStates[index]?.rotation = .degrees(360)
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
                logoAnimationStates[index] = LogoAnimationState()
            }
        case .popOutFade:
            logoAnimationStates[index] = LogoAnimationState(scale: 1.0, opacity: 1.0)
            withAnimation(.easeOut(duration: 0.25)) {
                logoAnimationStates[index]?.scale = 1.5
                logoAnimationStates[index]?.opacity = 0.0
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.27) {
                logoAnimationStates[index] = LogoAnimationState(scale: 1.0, opacity: 1.0)
            }
        case .flip:
            logoAnimationStates[index] = LogoAnimationState(flipY: 0.0)
            withAnimation(.easeInOut(duration: 0.5)) {
                logoAnimationStates[index]?.flipY = 180.0
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.52) {
                withAnimation(.easeInOut(duration: 0.37)) {
                    logoAnimationStates[index]?.flipY = 0.0
                }
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.39) {
                    logoAnimationStates[index] = LogoAnimationState()
                }
            }
        case .shrinkReappear:
            logoAnimationStates[index] = LogoAnimationState(scale: 1.0)
            withAnimation(.easeIn(duration: 0.16)) {
                logoAnimationStates[index]?.scale = 0.01
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.18) {
                withAnimation(.interpolatingSpring(stiffness: 300, damping: 18)) {
                    logoAnimationStates[index]?.scale = 1.0
                }
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.36) {
                    logoAnimationStates[index] = LogoAnimationState()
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
