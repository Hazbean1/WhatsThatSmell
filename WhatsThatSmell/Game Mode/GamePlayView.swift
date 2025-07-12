import SwiftUI

struct GamePlayView: View {
    var body: some View {
        ZStack {
            Color(.systemBackground).ignoresSafeArea()
            Text("Game in Progress")
                .font(.largeTitle.bold())
                .padding()
        }
    }
}
