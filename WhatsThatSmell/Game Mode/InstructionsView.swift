import SwiftUI

struct InstructionsView: View {
    @EnvironmentObject var gameManager: GameManager
    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var keyboardObserver = KeyboardObserver()
    @State private var firstName = ""
    @State private var lastName = ""
    @State private var showInstructions = false
    @State private var showCountdown = false
    @State private var showGamePlay = false
    @FocusState private var firstNameFocused: Bool
    @FocusState private var lastNameFocused: Bool
    var onExit: (() -> Void)? = nil

    var body: some View {
        ZStack {
            Color.clear.background(.thinMaterial).ignoresSafeArea()
            VStack(spacing: 0) {
                HStack {
                    Button(action: { onExit?() ?? dismiss() }) {
                        Image(systemName: "xmark.circle.fill")
                            .font(.largeTitle)
                            .foregroundColor(.primary)
                            .padding()
                    }
                    Spacer()
                }
                .padding(.top, 8)
                Spacer(minLength: 10)
                if !showInstructions {
                    VStack(spacing: 18) {
                        Text("Enter Your Name").font(.title2.bold())
                        TextField("First Name", text: $firstName)
                            .textFieldStyle(.roundedBorder)
                            .frame(maxWidth: 320)
                            .focused($firstNameFocused)
                            .submitLabel(.next)
                            .onSubmit { lastNameFocused = true }
                        TextField("Last Name", text: $lastName)
                            .textFieldStyle(.roundedBorder)
                            .frame(maxWidth: 320)
                            .focused($lastNameFocused)
                            .submitLabel(.go)
                            .onSubmit { submitName() }
                        Button("Continue") { submitName() }
                            .disabled(firstName.isEmpty || lastName.isEmpty)
                            .frame(maxWidth: 200)
                            .padding(.top, 8)
                    }
                    .padding(.vertical, 24)
                } else {
                    VStack(spacing: 28) {
                        Text("How to Play")
                            .font(.largeTitle.bold())
                        Text("Smell each scent... Match... Drag or tap... Submit...")
                            .multilineTextAlignment(.center)
                            .font(.title3)
                            .foregroundColor(.secondary)
                            .padding(.horizontal, 32)
                        Button("Start Game") { showCountdown = true }
                            .font(.headline)
                            .frame(maxWidth: 200)
                            .padding()
                            .background(Color.accentColor)
                            .foregroundColor(.white)
                            .cornerRadius(14)
                    }
                    .padding(.vertical, 60)
                }
                Spacer()
            }
            .padding(.bottom, keyboardObserver.keyboardHeight)
        }
        .ignoresSafeArea()
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .fullScreenCover(isPresented: $showCountdown) {
            CountdownView(onCountdownComplete: {
                showCountdown = false
                showGamePlay = true
            })
        }
        .fullScreenCover(isPresented: $showGamePlay) {
            GamePlayView()
        }
    }

    private func submitName() {
        guard !firstName.isEmpty, !lastName.isEmpty else { return }
        gameManager.firstName = firstName
        gameManager.lastName = lastName
        withAnimation {
            showInstructions = true
            firstNameFocused = false
            lastNameFocused = false
        }
    }
}
