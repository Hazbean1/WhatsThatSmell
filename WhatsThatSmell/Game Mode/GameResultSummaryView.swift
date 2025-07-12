import SwiftUI

private struct ResultRow: Identifiable {
    let id: UUID
    let box: ScentBox
    let logo: RideLogo?
    let isCorrect: Bool
}

struct GameResultSummaryView: View {
    let score: Int
    let total: Int
    let correctBoxes: [UUID]
    let incorrectBoxes: [UUID]
    let timeTaken: TimeInterval?
    let boxResults: [(ScentBox, RideLogo?, Bool)]
    
    private var correctRows: [ResultRow] {
        boxResults.filter { $0.2 }.map { ResultRow(id: $0.0.id, box: $0.0, logo: $0.1, isCorrect: $0.2) }
    }
    private var incorrectRows: [ResultRow] {
        boxResults.filter { !$0.2 }.map { ResultRow(id: $0.0.id, box: $0.0, logo: $0.1, isCorrect: $0.2) }
    }

    var body: some View {
        VStack(spacing: 24) {
            Text("Results").font(.largeTitle.bold())
            Text("Score: \(score)/\(total)").font(.title)
            if let time = timeTaken {
                Text("Time: \(formatTime(time))").font(.headline)
            }
            Divider()
            VStack(alignment: .leading, spacing: 10) {
                Text("Correct:").bold()
                ForEach(correctRows) { row in
                    GameResultSummaryRowView(box: row.box, logo: row.logo, isCorrect: row.isCorrect)
                }
                Text("Incorrect:").bold().padding(.top, 8)
                ForEach(incorrectRows) { row in
                    GameResultSummaryRowView(box: row.box, logo: row.logo, isCorrect: row.isCorrect)
                }
            }
            .padding()
            .background(Color(.systemGray6))
            .cornerRadius(14)
            Spacer()
            Button("Close") {
                // Dismissal is handled by parent .sheet binding
            }
            .font(.headline)
            .padding()
            .background(Color.accentColor)
            .foregroundColor(.white)
            .cornerRadius(12)
        }
        .padding()
    }
    private func formatTime(_ interval: TimeInterval) -> String {
        let min = Int(interval) / 60
        let sec = Int(interval) % 60
        return String(format: "%d:%02d", min, sec)
    }
}

private struct GameResultSummaryRowView: View {
    let box: ScentBox
    let logo: RideLogo?
    let isCorrect: Bool
    var body: some View {
        HStack {
            Text(box.label)
            Spacer()
            if let logo = logo {
                Text(logo.name)
            }
            Image(systemName: isCorrect ? "checkmark.circle.fill" : "xmark.circle.fill")
                .foregroundColor(isCorrect ? .green : .red)
        }
    }
}

#if DEBUG
struct GameResultSummaryView_Previews: PreviewProvider {
    static var previews: some View {
        GameResultSummaryView(
            score: 2,
            total: 4,
            correctBoxes: [UUID(), UUID()],
            incorrectBoxes: [UUID(), UUID()],
            timeTaken: 58,
            boxResults: [
                (ScentBox(id: UUID(), label: "Box One", correctRideID: nil), RideLogo(id: UUID(), imageName: "altonmanor-logo", name: "The Curse at Alton Manor", showName: false, backgroundColor: CodableColor(UIColor.purple)), true),
                (ScentBox(id: UUID(), label: "Box Two", correctRideID: nil), RideLogo(id: UUID(), imageName: "hex-logo", name: "Hex", showName: true, backgroundColor: CodableColor(UIColor.systemTeal)), false),
                (ScentBox(id: UUID(), label: "Box Three", correctRideID: nil), nil, false),
                (ScentBox(id: UUID(), label: "Box Four", correctRideID: nil), nil, false)
            ]
        )
    }
}
#endif
