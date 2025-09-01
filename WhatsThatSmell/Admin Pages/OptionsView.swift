import SwiftUI

struct OptionsView: View {
    @Binding var timerEnabled: Bool
    @Binding var timerDuration: Double
    @Binding var branding: Branding
    @EnvironmentObject var gameManager: GameManager

    @State private var timerMinutes: Int
    @State private var timerSeconds: Int

    @State private var showChangePINModal = false
    @State private var adminPIN: String = ""

    init(timerEnabled: Binding<Bool>, timerDuration: Binding<Double>, adminPIN: Binding<String>, branding: Binding<Branding>) {
        self._timerEnabled = timerEnabled
        self._timerDuration = timerDuration
        self._branding = branding

        let totalSeconds = Int(timerDuration.wrappedValue)
        _timerMinutes = State(initialValue: totalSeconds / 60)
        _timerSeconds = State(initialValue: totalSeconds % 60)
    }

    var body: some View {
        ScrollView(.vertical) {
            VStack(spacing: 16) {
                VStack(alignment: .leading, spacing: 8){
                    AdminPageHeader(
                        icon: "gearshape",
                        title: "Options",
                        description: "Game options and branding settings. Adjust timers, game mode, and more."
                    )
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.top, 16)
                .padding(.bottom, 18)
                VStack(alignment: .leading) {
                    Text("Options")
                        .font(.title2.bold())
                    Toggle("Timer Enabled", isOn: $timerEnabled)
                    if timerEnabled {
                        Text("Duration")
                            .font(.headline)
                            .padding(.top, 8)
                        HStack {
                            Picker("Minutes", selection: $timerMinutes) {
                                ForEach(0...4, id: \.self) { minute in
                                    Text("\(minute) min").tag(minute)
                                }
                            }
                            .pickerStyle(WheelPickerStyle())
                            .frame(width: 80)
                            .clipped()
                            Picker("Seconds", selection: $timerSeconds) {
                                ForEach(0...59, id: \.self) { second in
                                    Text("\(second) sec").tag(second)
                                }
                            }
                            .pickerStyle(WheelPickerStyle())
                            .frame(width: 80)
                            .clipped()
                        }
                        .frame(height: 100)
                        .onChange(of: timerMinutes) { _ in
                            timerDuration = Double(timerMinutes * 60 + timerSeconds)
                        }
                        .onChange(of: timerSeconds) { _ in
                            timerDuration = Double(timerMinutes * 60 + timerSeconds)
                        }
                    }

                    // NEW: Tie-breaker toggle
                    Divider().padding(.vertical, 8)
                    Toggle("Enable Tie Breaker Question", isOn: $gameManager.tieBreakerEnabled)
                    Text("Configure the tie-breaker question text in Game Setup.")
                        .font(.footnote)
                        .foregroundColor(.secondary)

                    // Custom Game Mode selector with description box
                    Text("Game Mode")
                        .font(.headline)
                        .padding(.top, 12)
                        .padding(.bottom, 4)
                    HStack(alignment: .top, spacing: 24) {
                        HStack(spacing: 40) {
                            Button(action: {
                                gameManager.gameMode = "Stage"
                            }) {
                                VStack(spacing: 8) {
                                    Image(systemName: "theatermasks")
                                        .resizable()
                                        .scaledToFit()
                                        .frame(width: gameManager.gameMode == "Stage" ? 48 : 36, height: gameManager.gameMode == "Stage" ? 48 : 36)
                                        .foregroundColor(gameManager.gameMode == "Stage" ? .accentColor : .secondary)
                                        .padding(8)
                                        .background(gameManager.gameMode == "Stage" ? Color.accentColor.opacity(0.2) : Color.clear)
                                        .clipShape(RoundedRectangle(cornerRadius: 10))
                                    Text("Stage")
                                        .font(gameManager.gameMode == "Stage" ? .headline.bold() : .subheadline)
                                        .foregroundColor(gameManager.gameMode == "Stage" ? .accentColor : .primary)
                                }
                            }
                            .buttonStyle(PlainButtonStyle())

                            Button(action: {
                                gameManager.gameMode = "Party"
                            }) {
                                VStack(spacing: 8) {
                                    Image(systemName: "music.mic")
                                        .resizable()
                                        .scaledToFit()
                                        .frame(width: gameManager.gameMode == "Party" ? 48 : 36, height: gameManager.gameMode == "Party" ? 48 : 36)
                                        .foregroundColor(gameManager.gameMode == "Party" ? .accentColor : .secondary)
                                        .padding(8)
                                        .background(gameManager.gameMode == "Party" ? Color.accentColor.opacity(0.2) : Color.clear)
                                        .clipShape(RoundedRectangle(cornerRadius: 10))
                                    Text("Party")
                                        .font(gameManager.gameMode == "Party" ? .headline.bold() : .subheadline)
                                        .foregroundColor(gameManager.gameMode == "Party" ? .accentColor : .primary)
                                }
                            }
                            .buttonStyle(PlainButtonStyle())
                        }
                        .fixedSize()

                        VStack(alignment: .leading) {
                            if gameManager.gameMode == "Stage" {
                                Text("Stage mode is traditional: reveal scores and results at the end of the game. Ideal for a smaller number of players playing with an audience.")
                            } else if gameManager.gameMode == "Party" {
                                Text("Party mode is fast and fun: players see instant feedback and results after each game. Perfect for lively parties!")
                            } else {
                                Text("Select a game mode to see its description.")
                            }
                        }
                        .padding(12)
                        .background(Color(.systemGray6))
                        .cornerRadius(10)
                        .frame(minWidth: 220)
                    }
                    .padding(.bottom, 12)

                    Button("Change Admin PIN") {
                        showChangePINModal = true
                    }
                    .buttonStyle(.borderedProminent)
                    .padding(.vertical, 8)

                    BrandingPicker(branding: $branding)
                }
                .padding()
            }
            .padding(.horizontal)
        }
        .onAppear {
            loadAdminPIN()
        }
        .onChange(of: timerDuration) { newValue in
            let totalSeconds = Int(newValue)
            if timerMinutes != totalSeconds / 60 {
                timerMinutes = totalSeconds / 60
            }
            if timerSeconds != totalSeconds % 60 {
                timerSeconds = totalSeconds % 60
            }
        }
        .sheet(isPresented: $showChangePINModal, onDismiss: { resetPINModalState() }) {
            ChangePINModal(existingPIN: adminPIN) { newPIN in
                saveAdminPIN(newPIN)
            }
        }
    }

    private func loadAdminPIN() {
        adminPIN = UserDefaults.standard.string(forKey: "adminPIN") ?? "1234"
    }
    private func saveAdminPIN(_ pin: String) {
        UserDefaults.standard.set(pin, forKey: "adminPIN")
        adminPIN = pin
    }
}

private struct ChangePINModal: View {
    let existingPIN: String
    let onComplete: (String) -> Void
    @Environment(\.dismiss) var dismiss

    @State private var stage: Stage = .verifyOldPIN
    @State private var oldPIN: String = ""
    @State private var newPIN: String = ""
    @State private var confirmPIN: String = ""
    @State private var error: String? = nil
    @State private var success = false

    enum Stage { case verifyOldPIN, enterNewPIN, confirmNewPIN, success }

    var body: some View {
        VStack(spacing: 32) {
            Text(titleText)
                .font(.title2.bold())
            if let error { Text(error).foregroundColor(.red) }
            PinEntryView(pin: stage == .verifyOldPIN ? $oldPIN : (stage == .enterNewPIN ? $newPIN : $confirmPIN))
                .padding(.bottom, 8)
            NumberPadView { digit in handleInput(digit) }
                .padding(.bottom, 12)
            if stage == .success {
                Image(systemName: "checkmark.seal.fill").font(.largeTitle).foregroundColor(.green)
                Text("PIN changed successfully!")
                Button("Done") { dismiss() }
                    .padding(.top, 16)
            } else {
                Button("Cancel") { dismiss() }.foregroundColor(.secondary)
            }
        }
        .padding(32)
        .frame(maxWidth: 340)
    }

    private var titleText: String {
        switch stage {
        case .verifyOldPIN: return "Enter Current PIN"
        case .enterNewPIN: return "Enter New PIN"
        case .confirmNewPIN: return "Re-enter New PIN"
        case .success: return "Success"
        }
    }

    private func handleInput(_ input: String) {
        error = nil
        switch stage {
        case .verifyOldPIN:
            if input == "back" {
                if !oldPIN.isEmpty {
                    oldPIN.removeLast()
                }
                return
            }
            if oldPIN.count < 4 { oldPIN.append(input) }
            if oldPIN.count == 4 {
                if oldPIN == existingPIN {
                    stage = .enterNewPIN
                    oldPIN = ""
                } else {
                    error = "Incorrect current PIN."
                    oldPIN = ""
                }
            }
        case .enterNewPIN:
            if input == "back" {
                if !newPIN.isEmpty {
                    newPIN.removeLast()
                }
                return
            }
            if newPIN.count < 4 { newPIN.append(input) }
            if newPIN.count == 4 {
                stage = .confirmNewPIN
            }
        case .confirmNewPIN:
            if input == "back" {
                if !confirmPIN.isEmpty {
                    confirmPIN.removeLast()
                }
                return
            }
            if confirmPIN.count < 4 { confirmPIN.append(input) }
            if confirmPIN.count == 4 {
                if confirmPIN == newPIN {
                    stage = .success
                    onComplete(newPIN)
                } else {
                    error = "PINs do not match. Try again."
                    newPIN = ""
                    confirmPIN = ""
                    stage = .enterNewPIN
                }
            }
        case .success: break
        }
    }
}

private struct PinEntryView: View {
    @Binding var pin: String
    var body: some View {
        HStack(spacing: 18) {
            ForEach(0..<4) { i in
                Circle()
                    .stroke(Color.gray.opacity(0.6), lineWidth: 2)
                    .background(Circle().fill(i < pin.count ? Color.primary : Color.clear))
                    .frame(width: 22, height: 22)
            }
        }
    }
}

private struct NumberPadView: View {
    let onTap: (String) -> Void
    let digits = [
        ["1","2","3"],
        ["4","5","6"],
        ["7","8","9"],
        ["","0","←"]
    ]
    var body: some View {
        VStack(spacing: 12) {
            ForEach(0..<4) { row in
                HStack(spacing: 16) {
                    ForEach(0..<3) { col in
                        let label = digits[row][col]
                        Button(action: {
                            if label == "←" {
                                onTap("back")
                            } else if !label.isEmpty {
                                onTap(label)
                            }
                        }) {
                            ZStack {
                                Circle().fill(Color(UIColor.systemGray6)).frame(width: 50, height: 50)
                                if label == "←" { Image(systemName: "delete.left.fill").font(.title2).foregroundColor(.secondary) }
                                else { Text(label).font(.title) }
                            }
                        }
                        .disabled(label.isEmpty)
                    }
                }
            }
        }
    }
}

private func resetPINModalState() {}
