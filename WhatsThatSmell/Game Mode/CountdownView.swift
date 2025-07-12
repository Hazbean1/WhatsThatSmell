import SwiftUI

struct CountdownView: View {
    let onCountdownComplete: () -> Void
    
    @State private var countdownStep = 0
    
    private let stepImages = ["countdown3", "countdown2", "countdown1", "countdownSniff"]
    private let imageScales = [0.7, 1.5, 2, UIScreen.main.bounds.width / 320 * 0.9]
    
    var body: some View {
        Image(stepImages[countdownStep])
            .resizable()
            .scaledToFit()
            .frame(width: 320 * imageScales[countdownStep])
            .onAppear {
                startCountdown()
            }
    }
    
    private func startCountdown() {
        DispatchQueue.main.asyncAfter(deadline: .now() + 1) {
            if countdownStep < stepImages.count - 1 {
                countdownStep += 1
                startCountdown()
            } else {
                onCountdownComplete()
            }
        }
    }
}
