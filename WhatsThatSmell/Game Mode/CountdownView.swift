import SwiftUI

struct CountdownView: View {
    @State private var countdownStep = 0
    let steps = ["3", "2", "1", "Sniff!"]
    let onCountdownComplete: () -> Void
    
    init(onCountdownComplete: @escaping () -> Void) {
        self.onCountdownComplete = onCountdownComplete
    }
    
    var body: some View {
        ZStack {
            Color.black.opacity(0.8)
                .ignoresSafeArea()

            Text(steps[countdownStep])
                .font(.system(size: 80, weight: .bold))
                .foregroundStyle(.white)
                .transition(.scale)
                .id(countdownStep)
        }
        .onAppear(perform: startCountdown)
        .animation(.easeInOut, value: countdownStep)
    }
    
    private func startCountdown() {
        advanceStep()
    }
    
    private func advanceStep() {
        if countdownStep < steps.count - 1 {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
                countdownStep += 1
                advanceStep()
            }
        } else {
            // Wait a beat before calling completion
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
                onCountdownComplete()
            }
        }
    }
}
