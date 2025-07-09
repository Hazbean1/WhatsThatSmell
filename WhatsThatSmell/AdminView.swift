import SwiftUI

struct AdminView: View {
    @Binding var rideLogos: [String: Color]
    var onClose: () -> Void

    var body: some View {
        VStack {
            Text("Admin Portal")
                .font(.largeTitle)

            Button("Back to Home") {
                onClose()
            }
        }
    }
}
