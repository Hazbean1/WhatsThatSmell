import SwiftUI
import LocalAuthentication

struct HomeView: View {
    @EnvironmentObject var gameManager: GameManager
    @State private var animate = false

    @State private var tapCount = 0
    @State private var showPINOverlay = false
    @State private var enteredPIN = ""
    @State private var pinError = false
    @State private var animateError = false
    @State private var logoRotation: Angle = .degrees(0)
    @State private var gameLogoCenterY: CGFloat = 0

    @State private var rideLogos: [RideLogo] = [
        RideLogo(imageName: "altonmanor-logo", name: "Alton Manor", showName: false),
        RideLogo(imageName: "gangsta-logo", name: "Gangsta", showName: false),
        RideLogo(imageName: "hex-logo", name: "Hex", showName: false),
        RideLogo(imageName: "splash-logo", name: "Splash", showName: false),
        RideLogo(imageName: "wickerman-logo", name: "Wicker Man", showName: false)
    ]

    private let correctPIN = "1234"

    var body: some View {
        if gameManager.currentView == .admin {
            AdminView(branding: $gameManager.branding) {
                gameManager.currentView = .home
            }
            .environmentObject(gameManager)
        } else {
            ZStack {
                GlassBackground()

                // Floating ride logos around game logo
                ZStack {
                    TimelineView(.animation) { (timeline: TimelineViewDefaultContext) in
                        let time = timeline.date.timeIntervalSinceReferenceDate
                        GeometryReader { geo in
                            ZStack {
                                let center = CGPoint(
                                    x: geo.size.width / 2,
                                    y: geo.size.height / 2
                                )
                                let radius = min(geo.size.width, geo.size.height) / 3.2
                                let logoSize = min(geo.size.width, geo.size.height) / 7
                                let speed = 0.03

                                ForEach(Array(rideLogos.enumerated()), id: \.offset) { index, rideLogo in
                                    let baseAngle = Double(index) / Double(rideLogos.count) * 360
                                    let totalAngle = baseAngle + (time * speed * 360)
                                    let angleInRadians = Angle.degrees(totalAngle).radians
                                    let x = center.x + radius * CGFloat(cos(angleInRadians))
                                    let y = center.y + radius * CGFloat(sin(angleInRadians))

                                    Image(rideLogo.imageName)
                                        .resizable()
                                        .scaledToFit()
                                        .frame(width: logoSize, height: logoSize)
                                        .background(Circle().fill(Color.blue.opacity(0.3)))
                                        .opacity(0.5)
                                        .position(x: x, y: y)
                                }
                            }
                        }
                    }
                }

                VStack(spacing: 32) {
                    // Top-right AS logo
                    HStack {
                        Spacer()
                        Image(gameManager.branding == .attractionSource ? "attractionsource-icon-white" : "towerstimes-icon-white")
                            .resizable()
                            .aspectRatio(contentMode: .fit)
                            .frame(width: 100, height: 100)
                            .onTapGesture {
                                tapCount += 1
                                if tapCount >= 3 {
                                    showPINOverlay = true
                                    authenticateBiometrically()
                                    tapCount = 0
                                }
                            }
                            .padding(.top, 16)
                            .padding(.trailing, 16)
                    }

                    Spacer()

                    // Responsive Game Logo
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

                    // Entry form
                    VStack(spacing: 16) {
                        TextField("First Name", text: $gameManager.firstName)
                            .textFieldStyle(.roundedBorder)
                            .padding(.horizontal)

                        TextField("Last Name", text: $gameManager.lastName)
                            .textFieldStyle(.roundedBorder)
                            .padding(.horizontal)

                        Button(action: {
                            gameManager.startGame()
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
                    .padding()
                    .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 24))
                    .padding(.horizontal)

                    Spacer()
                }

                // PIN Overlay
                if showPINOverlay {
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
            }
            .onAppear {
                animate = true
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
                    gameManager.currentView = .admin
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
                            gameManager.currentView = .admin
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
