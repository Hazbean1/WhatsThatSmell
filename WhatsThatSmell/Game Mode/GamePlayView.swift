import SwiftUI

struct GamePlayView: View {
    @EnvironmentObject var gameManager: GameManager
    // Stubs for undo/reset logic
    @State private var canUndo: Bool = false
    @State private var canReset: Bool = true
    @State private var showResetConfirm: Bool = false
    @State private var showSubmitConfirm: Bool = false
    @State private var timerValue: Int = 60
    // (Replace with real timer logic in next phases)
    @State private var timerRunning: Bool = false
    
    // For now, timer visibility is simulated
    private var timerEnabled: Bool {
        // You might want to bridge this through GameManager
        true // Replace with real binding
    }

    var body: some View {
        ZStack {
            Color(.systemBackground).ignoresSafeArea()

            VStack(spacing: 0) {
                // Top Bar
                HStack {
                    HStack(spacing: 16) {
                        Button(action: { /* Undo logic */ }) {
                            Image(systemName: "arrow.uturn.backward.circle.fill")
                                .font(.system(size: 30, weight: .bold))
                        }
                        .disabled(!canUndo)
                        .opacity(canUndo ? 1.0 : 0.4)
                        .accessibilityLabel("Undo")

                        Button(action: { showResetConfirm = true }) {
                            Image(systemName: "arrow.clockwise.circle.fill")
                                .font(.system(size: 28, weight: .bold))
                        }
                        .disabled(!canReset)
                        .opacity(canReset ? 1.0 : 0.4)
                        .accessibilityLabel("Reset Board")
                        .confirmationDialog("Are you sure you want to reset the board?", isPresented: $showResetConfirm, titleVisibility: .visible) {
                            Button("Reset All", role: .destructive) {
                                // Reset logic
                                canUndo = false
                                canReset = false
                            }
                            Button("Cancel", role: .cancel) {}
                        }
                    }
                    Spacer()
                    if timerEnabled {
                        HStack(spacing: 6) {
                            Image(systemName: "timer")
                                .font(.system(size: 19))
                                .foregroundColor(.accentColor)
                            Text(timerString)
                                .font(.headline.monospacedDigit())
                                .foregroundColor(.accentColor)
                        }
                        .padding(.trailing, 4)
                    }
                }
                .padding([.top, .horizontal])
                .padding(.bottom, 6)

                // Scent Boxes area (pixel-perfect centered, no scroll)
                HStack(spacing: 18) {
                    ForEach(gameManager.scentBoxes) { box in
                        ScentBoxCard(box: box)
                    }
                }
                .frame(height: 210)
                .frame(maxWidth: .infinity, alignment: .center)
                .padding([.horizontal, .top], 14)
                
                Spacer().frame(height: 36)

                // Ride Logo Deck (LazyVGrid centered, no scroll)
                let columns = [GridItem(.adaptive(minimum: 110, maximum: 140), spacing: 18, alignment: .center)]

                VStack {
                    LazyVGrid(columns: columns, alignment: .center, spacing: 18) {
                        ForEach(gameManager.rideLogos) { logo in
                            RideLogoCard(logo: logo)
                        }
                    }
                }
                .frame(minHeight: 160, maxHeight: 350)
                .frame(maxWidth: .infinity, alignment: .center)
                .padding(.horizontal, 24)

                Spacer(minLength: 16)

                // Submit Button
                Button(action: { showSubmitConfirm = true }) {
                    Text("Submit")
                        .font(.title2.bold())
                        .frame(maxWidth: .infinity, minHeight: 54)
                        .background(Color.accentColor)
                        .foregroundColor(.white)
                        .cornerRadius(16)
                        .shadow(radius: 5, y: 4)
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 22)
                .confirmationDialog("Submit your assignments?", isPresented: $showSubmitConfirm, titleVisibility: .visible) {
                    Button("Submit", role: .destructive) {
                        // Submission logic (stub)
                    }
                    Button("Cancel", role: .cancel) {}
                }

                // Help/info icon (bottom right)
                HStack {
                    Spacer()
                    Button(action: { /* Show rules/help */ }) {
                        Image(systemName: "questionmark.circle.fill")
                            .font(.system(size: 32, weight: .bold))
                            .foregroundColor(.accentColor)
                            .opacity(0.85)
                    }
                    .padding(.trailing, 30)
                    .padding(.bottom, 22)
                }
            }
        }
    }

    private var timerString: String {
        let min = timerValue / 60
        let sec = timerValue % 60
        return String(format: "%d:%02d", min, sec)
    }
}

// MARK: - UI Stubs for ScentBox, RideLogo

private struct ScentBoxCard: View {
    let box: ScentBox
    var body: some View {
        VStack {
            Text(box.label)
                .font(.title3.bold())
            Spacer()
            Image(systemName: "shippingbox")
                .resizable()
                .scaledToFit()
                .frame(width: 60, height: 60)
                .foregroundColor(.accentColor)
            Spacer()
            Text("Assigned?")
                .font(.caption)
                .foregroundColor(.secondary)
        }
        .frame(width: 140, height: 180)
        .background(.ultraThinMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .shadow(color: .black.opacity(0.07), radius: 4, y: 2)
    }
}

private struct RideLogoCard: View {
    let logo: RideLogo
    var body: some View {
        VStack(spacing: 7) {
            logo.displayedImage
                .resizable()
                .scaledToFit()
                .frame(width: 80, height: 80)
                .clipShape(RoundedRectangle(cornerRadius: 12))
                .shadow(radius: 2)
            if logo.showName {
                Text(logo.name)
                    .font(.caption)
                    .foregroundColor(.primary)
                    .lineLimit(2)
                    .frame(maxWidth: 95)
            }
        }
        .frame(width: 110, height: 130)
        .background(
            ZStack {
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(.ultraThinMaterial)
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(logo.backgroundColor.swiftUIColor.opacity(0.18))
            }
        )
        .clipShape(RoundedRectangle(cornerRadius: 18))
        .shadow(color: .black.opacity(0.06), radius: 3, y: 2)
    }
}
