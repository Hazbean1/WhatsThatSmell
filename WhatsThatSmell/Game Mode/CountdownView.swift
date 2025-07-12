import SwiftUI

struct CountdownView: View {
    let onCountdownComplete: () -> Void
    
    @State private var countdownStep = 0
    
    private let stepImages = ["countdown3", "countdown2", "countdown1", "countdownSniff"]
    private let imageScales = [0.2, 0.4, 0.8, 0.98]
    
    var body: some View {
        GeometryReader { geometry in
            Image(stepImages[countdownStep])
                .resizable()
                .scaledToFit()
                .frame(width: geometry.size.width * imageScales[countdownStep])
                .onAppear {
                    startCountdown()
                }
                .position(x: geometry.size.width / 2, y: geometry.size.height / 2)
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
