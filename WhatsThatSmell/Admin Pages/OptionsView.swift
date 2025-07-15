import SwiftUI

struct OptionsView: View {
    @Binding var timerEnabled: Bool
    @Binding var timerDuration: Double
    @Binding var adminPIN: String
    @Binding var branding: Branding
    @EnvironmentObject var gameManager: GameManager

    @State private var timerMinutes: Int
    @State private var timerSeconds: Int

    init(timerEnabled: Binding<Bool>, timerDuration: Binding<Double>, adminPIN: Binding<String>, branding: Binding<Branding>) {
        self._timerEnabled = timerEnabled
        self._timerDuration = timerDuration
        self._adminPIN = adminPIN
        self._branding = branding

        let totalSeconds = Int(timerDuration.wrappedValue)
        _timerMinutes = State(initialValue: totalSeconds / 60)
        _timerSeconds = State(initialValue: totalSeconds % 60)
    }

    var body: some View {
        ScrollView(.vertical) {
            VStack {
                VStack {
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

                    HStack {
                        Text("Admin PIN")
                        SecureField("PIN", text: $adminPIN)
                            .frame(width: 80)
                    }
                    BrandingPicker(branding: $branding)
                }
                .padding()
            }
            .padding(.horizontal)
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
    }
}

