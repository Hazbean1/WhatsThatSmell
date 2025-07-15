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
            // Background glass effect always visible
            Color.clear.background(.thinMaterial).ignoresSafeArea()
            ScrollView {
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

                // Name entry form visible only when not showing instructions, countdown, or gameplay
                if !showInstructions && !showCountdown && !showGamePlay {
                    VStack {
                        Spacer()
                        ZStack {
                            RoundedRectangle(cornerRadius: 40, style: .continuous)
                                .fill(.ultraThinMaterial)
                                .frame(maxWidth: 400)
                                .shadow(radius: 10)
                            VStack(spacing: 18) {
                                Text("What's your name?").font(.title2.bold())
                                TextField("First Name", text: $firstName)
                                    .textFieldStyle(.roundedBorder)
                                    .textInputAutocapitalization(.words)
                                    .frame(maxWidth: 320)
                                    .focused($firstNameFocused)
                                    .submitLabel(.next)
                                    .onSubmit { lastNameFocused = true }
                                TextField("Last Name", text: $lastName)
                                    .textFieldStyle(.roundedBorder)
                                    .textInputAutocapitalization(.words)
                                    .frame(maxWidth: 320)
                                    .focused($lastNameFocused)
                                    .submitLabel(.go)
                                    .onSubmit { submitName() }
                                Button("Continue") { submitName() }
                                    .disabled(firstName.isEmpty || lastName.isEmpty)
                                    .frame(maxWidth: 200)
                                    .padding(.top, 8)
                            }
                            .padding(24)
                            .frame(maxWidth: 360)
                        }
                        Spacer()
                    }
                    .frame(minHeight: 0, maxHeight: .infinity)
                    .padding(.vertical, 24)
                }

                // Instructions card visible only when showing instructions and not showing countdown or gameplay
                if showInstructions && !showCountdown && !showGamePlay {
                    // Wrap instructions content in a glassy background container
                    ZStack {
                        // Background glass effect with corner radius
                        RoundedRectangle(cornerRadius: 32, style: .continuous)
                            .fill(.ultraThinMaterial)
                        VStack(spacing: 28) {
                            Text("How to Play")
                                .font(.largeTitle.bold())
                                .padding(.top, 8)
                            Text("Match each mysterious scent to the correct ride or attraction!")
                            if gameManager.timerEnabled {
                                Text("Can you sniff out every answer before time runs out?")
                                    .multilineTextAlignment(.center)
                                    .font(.title3)
                                    .foregroundColor(.secondary)
                                    .padding(.horizontal, 32)
                            }

                            VStack(spacing: 28) {
                                VStack(spacing: 4) {
                                    Image(systemName: "nose")
                                        .font(.system(size: 36))
                                        .foregroundColor(.accentColor)
                                        .frame(maxWidth: .infinity, alignment: .center)
                                    Text("Sniff each scent box!")
                                        .font(.headline)
                                        .multilineTextAlignment(.center)
                                        .frame(maxWidth: .infinity, alignment: .center)
                                    Text("Decide which ride or attraction you think it matches.")
                                        .font(.subheadline)
                                        .foregroundColor(.secondary)
                                        .multilineTextAlignment(.center)
                                        .frame(maxWidth: .infinity, alignment: .center)
                                }

                                VStack(spacing: 4) {
                                    Image(systemName: "hand.tap")
                                        .font(.system(size: 36))
                                        .foregroundColor(.accentColor)
                                        .frame(maxWidth: .infinity, alignment: .center)
                                    Text("Assign rides to boxes")
                                        .font(.headline)
                                        .multilineTextAlignment(.center)
                                        .frame(maxWidth: .infinity, alignment: .center)
                                    Text("Tap a ride logo, then tap a box — or tap a box then a ride logo — to assign your guess.")
                                        .font(.subheadline)
                                        .foregroundColor(.secondary)
                                        .multilineTextAlignment(.center)
                                        .frame(maxWidth: .infinity, alignment: .center)
                                }

                                VStack(spacing: 4) {
                                    Image(systemName: "arrow.uturn.left")
                                        .font(.system(size: 36))
                                        .foregroundColor(.accentColor)
                                        .frame(maxWidth: .infinity, alignment: .center)
                                    Text("Change your mind?")
                                        .font(.headline)
                                        .multilineTextAlignment(.center)
                                        .frame(maxWidth: .infinity, alignment: .center)
                                    Text("Double-tap an assigned ride to unassign it from a box. Or use the Undo button.")
                                        .font(.subheadline)
                                        .foregroundColor(.secondary)
                                        .multilineTextAlignment(.center)
                                        .frame(maxWidth: .infinity, alignment: .center)
                                }

                                VStack(spacing: 4) {
                                    Image(systemName: "checkmark.seal")
                                        .font(.system(size: 36))
                                        .foregroundColor(.accentColor)
                                        .frame(maxWidth: .infinity, alignment: .center)
                                    Text("Submit when you're ready!")
                                        .font(.headline)
                                        .multilineTextAlignment(.center)
                                        .frame(maxWidth: .infinity, alignment: .center)
                                    if gameManager.gameMode == "Party" {
                                        Text("You'll see your results at the end.")
                                            .font(.subheadline)
                                            .foregroundColor(.secondary)
                                            .multilineTextAlignment(.center)
                                            .frame(maxWidth: .infinity, alignment: .center)
                                    } else {
                                        Text("The results will be revealed later. Good luck!")
                                            .font(.subheadline)
                                            .foregroundColor(.secondary)
                                            .multilineTextAlignment(.center)
                                            .frame(maxWidth: .infinity, alignment: .center)
                                    }
                                }

                                if gameManager.timerEnabled {
                                    VStack(spacing: 4) {
                                        Image(systemName: "timer")
                                            .font(.system(size: 36))
                                            .foregroundColor(.accentColor)
                                            .frame(maxWidth: .infinity, alignment: .center)
                                        Text("Time limit: \(Int(gameManager.timerDuration)) seconds")
                                            .font(.headline)
                                            .multilineTextAlignment(.center)
                                            .frame(maxWidth: .infinity, alignment: .center)
                                        Text("Try to finish before the timer runs out!")
                                            .font(.subheadline)
                                            .foregroundColor(.secondary)
                                            .multilineTextAlignment(.center)
                                            .frame(maxWidth: .infinity, alignment: .center)
                                    }
                                }
                            }
                            .padding(.horizontal, 18)
                            .padding(.bottom, 18)
                            Button("Start Game") { showCountdown = true }
                                .font(.headline)
                                .frame(maxWidth: 200)
                                .padding()
                                .background(Color.accentColor)
                                .foregroundColor(.white)
                                .cornerRadius(14)
                        }
                        .padding(.vertical, 24)
                        .padding(.horizontal, 24)
                    }
                    .padding()
                }
                Spacer()
                }
                .padding(.bottom, keyboardObserver.keyboardHeight)
            }
            .scrollDismissesKeyboard(.interactively)
            .task {
                await MainActor.run {
                    if firstName.isEmpty && lastName.isEmpty {
                        firstNameFocused = true
                        lastNameFocused = false
                    } else if !firstName.isEmpty && lastName.isEmpty {
                        firstNameFocused = false
                        lastNameFocused = true
                    } else {
                        firstNameFocused = false
                        lastNameFocused = false
                    }
                }
            }
        }
        .ignoresSafeArea()
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .fullScreenCover(isPresented: $showCountdown) {
            CountdownView(onCountdownComplete: {
                showCountdown = false
                gameManager.currentView = .gamePlay
                showGamePlay = true
            })
        }
        .fullScreenCover(isPresented: Binding(
            get: { showGamePlay && gameManager.currentView != .home },
            set: { showGamePlay = $0 }
        )) {
            GamePlayView()
        }
        .onChange(of: gameManager.currentView) { _, newValue in
            if newValue == .home {
                dismiss()
            }
        }
    }

    private func submitName() {
        guard !firstName.isEmpty, !lastName.isEmpty else { return }
        gameManager.firstName = smartCapitalizeName(firstName.trimmingCharacters(in: .whitespacesAndNewlines))
        gameManager.lastName = smartCapitalizeName(lastName.trimmingCharacters(in: .whitespacesAndNewlines))
        withAnimation {
            showInstructions = true
            firstNameFocused = false
            lastNameFocused = false
        }
    }

    private func smartCapitalizeName(_ name: String) -> String {
        // Lowercase particles to keep lowercase
        let lowercaseParticles = ["de", "van", "von", "da", "di", "le", "la", "du", "del", "della", "der", "den", "het", "het", "ter", "ten", "und", "ap", "af", "el"]

        // Helper function to capitalize a single word smartly
        func capitalizeWord(_ word: String) -> String {
            let lowercasedWord = word.lowercased()
            if lowercaseParticles.contains(lowercasedWord) {
                return lowercasedWord
            }

            // Handle prefixes Mc, Mac, O'
            if lowercasedWord.hasPrefix("mc") && lowercasedWord.count > 2 {
                let indexAfterPrefix = lowercasedWord.index(lowercasedWord.startIndex, offsetBy: 2)
                let afterPrefix = lowercasedWord[indexAfterPrefix...]
                return "Mc" + afterPrefix.prefix(1).uppercased() + afterPrefix.dropFirst()
            }

            if lowercasedWord.hasPrefix("mac") && lowercasedWord.count > 3 {
                let indexAfterPrefix = lowercasedWord.index(lowercasedWord.startIndex, offsetBy: 3)
                let afterPrefix = lowercasedWord[indexAfterPrefix...]
                return "Mac" + afterPrefix.prefix(1).uppercased() + afterPrefix.dropFirst()
            }

            if lowercasedWord.hasPrefix("o'") && lowercasedWord.count > 2 {
                let indexAfterPrefix = lowercasedWord.index(lowercasedWord.startIndex, offsetBy: 2)
                let afterPrefix = lowercasedWord[indexAfterPrefix...]
                return "O'" + afterPrefix.prefix(1).uppercased() + afterPrefix.dropFirst()
            }

            // Default: capitalize first letter, rest lowercase
            return lowercasedWord.prefix(1).uppercased() + lowercasedWord.dropFirst()
        }

        // Split by spaces, hyphens and process each component
        let separators = CharacterSet(charactersIn: " -")
        var resultWords: [String] = []

        // We split the original string by spaces, but we want to preserve separators (space or hyphen).
        // So we process by scanning characters.
        var currentWord = ""
        var result = ""

        for char in name {
            if separators.contains(char.unicodeScalars.first!) {
                // process current word
                if !currentWord.isEmpty {
                    resultWords.append(currentWord)
                    currentWord = ""
                }
                resultWords.append(String(char))
            } else {
                currentWord.append(char)
            }
        }
        if !currentWord.isEmpty {
            resultWords.append(currentWord)
        }

        // Process each word or separator
        for item in resultWords.indices {
            let part = resultWords[item]
            if part == " " || part == "-" {
                // separator, just append
                continue
            } else {
                // split further by apostrophes if any
                let apostropheSeparated = part.split(separator: "'", omittingEmptySubsequences: false)
                let processedParts = apostropheSeparated.map { capitalizeWord(String($0)) }
                // rejoin with apostrophes
                resultWords[item] = processedParts.joined(separator: "'")
            }
        }

        // Recombine all parts
        var finalName = ""
        for part in resultWords {
            if part == " " || part == "-" {
                finalName.append(part)
            } else {
                // Append word
                if !finalName.isEmpty && !finalName.hasSuffix(" ") && !finalName.hasSuffix("-") {
                    finalName.append(" ")
                }
                finalName.append(part)
            }
        }

        // Remove extra spaces (in case)
        return finalName.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
