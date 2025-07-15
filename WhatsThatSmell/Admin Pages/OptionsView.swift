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
                    Picker("Game Mode", selection: $gameManager.gameMode) {
                        Text("Stage").tag("Stage")
                        Text("Party").tag("Party")
                    }
                    .pickerStyle(.segmented)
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
