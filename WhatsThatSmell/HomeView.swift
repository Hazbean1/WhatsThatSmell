import SwiftUI

struct HomeView: View {
    @EnvironmentObject var gameManager: GameManager

    var body: some View {
        ZStack {
            GlassBackground()

            VStack(spacing: 24) {
                HStack {
                    Image("gameLogo")
                        .resizable()
                        .frame(width: 160, height: 80)
                    Spacer()
                    Button(action: {
                        gameManager.currentView = .admin
                    }) {
                        Image("attractionSourceLogo")
                            .resizable()
                            .frame(width: 60, height: 60)
                    }
                }
                .padding()

                Spacer()

                VStack(spacing: 12) {
                    TextField("First Name", text: $gameManager.firstName)
                        .textFieldStyle(.roundedBorder)
                        .padding(.horizontal)
                    TextField("Last Name", text: $gameManager.lastName)
                        .textFieldStyle(.roundedBorder)
                        .padding(.horizontal)

                    Button("Start Game") {
                        gameManager.startGame()
                    }
                    .buttonStyle(.borderedProminent)
                    .padding()
                }
                .background(.ultraThinMaterial)
                .clipShape(RoundedRectangle(cornerRadius: 20))
                .padding()

                Spacer()
            }
        }
    }
}
