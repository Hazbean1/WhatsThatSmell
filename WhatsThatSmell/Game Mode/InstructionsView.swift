import SwiftUI

struct InstructionsView: View {
    var onExit: (() -> Void)? = nil
    var body: some View {
        VStack(spacing: 32) {
            Spacer()
            // Logo placeholder (replace with your logo asset)
            Image(systemName: "star.fill")
                .resizable()
                .aspectRatio(contentMode: .fit)
                .frame(width: 80, height: 80)
                .foregroundStyle(.yellow)
                .padding(.top, 16)
            Text("How to Play")
                .font(.largeTitle).bold()
                .padding(.top, 8)
            VStack(alignment: .leading, spacing: 24) {
                HStack(alignment: .top, spacing: 16) {
                    // Replace with relevant icon
                    Image(systemName: "number")
                        .font(.title2)
                    Text("Smell each scent in the numbered boxes")
                }
                HStack(alignment: .top, spacing: 16) {
                    Image(systemName: "photo")
                        .font(.title2)
                    Text("Match each scent to the ride or attraction logo")
                }
                HStack(alignment: .top, spacing: 16) {
                    Image(systemName: "hand.tap")
                        .font(.title2)
                    Text("Drag or tap to assign your guesses")
                }
                HStack(alignment: .top, spacing: 16) {
                    Image(systemName: "timer")
                        .font(.title2)
                    Text("Submit when finished or when time runs out")
                }
            }
            .frame(maxWidth: 360, alignment: .leading)
            Spacer()
            Button(action: {
                // Add action to proceed to the game
            }) {
                Text("Ready to Play")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(Color.accentColor)
                    .foregroundColor(.white)
                    .cornerRadius(12)
            }
            .frame(maxWidth: 240)
            .padding(.bottom, 32)
        }
        .padding([.horizontal, .top])
        .background(Color(.systemBackground))
        .toolbar {
            ToolbarItem(placement: .navigationBarLeading) {
                if let onExit {
                    Button("Exit") {
                        onExit()
                    }
                }
            }
        }
    }
}

#Preview {
    InstructionsView()
}
