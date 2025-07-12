import SwiftUI

struct CountdownView: View {
    @State private var countdownStep = 0
    let stepImages = ["countdown3", "countdown2", "countdown1", "countdownSniff"]
    let onCountdownComplete: () -> Void

    var body: some View {
        VStack {
            Spacer()
            
            Image(stepImages[countdownStep])
                .resizable()
                .scaledToFit()
                .frame(maxWidth: 320, maxHeight: 320)
                .transition(.scale)
                .id(countdownStep)
            
            Spacer()
        }
        .onAppear {
            startCountdown()
        }
    }

    private func startCountdown() {
        if countdownStep < stepImages.count - 1 {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1) {
                countdownStep += 1
                startCountdown()
            }
        } else {
            // countdownStep == stepImages.count - 1, show last image for 1 second then complete
            DispatchQueue.main.asyncAfter(deadline: .now() + 1) {
                onCountdownComplete()
            }
        }
    }
}

struct CountdownView_Previews: PreviewProvider {
    static var previews: some View {
        CountdownView(onCountdownComplete: {})
    }
}
