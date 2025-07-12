import SwiftUI

struct OptionsView: View {
    @Binding var timerEnabled: Bool
    @Binding var timerDuration: Double
    @Binding var adminPIN: String
    @Binding var branding: Branding
    @EnvironmentObject var gameManager: GameManager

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
                        HStack {
                            Text("Duration (seconds)")
                            Slider(value: $timerDuration, in: 10...300, step: 1)
                            Text("\(Int(timerDuration))s")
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
    }
}
