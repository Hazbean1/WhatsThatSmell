import SwiftUI

struct DataView: View {
    var body: some View {
        VStack(alignment: .leading) {
            Text("Data Management")
                .font(.title2.bold())
            Button("Export Setup via AirDrop") {
                // Implement AirDrop export
            }
            Button("Import Setup") {
                // Implement Import
            }
            Button("Check Duplicate Names") {
                // Implement duplicate checking
            }
            .padding(.vertical)
        }
        .padding()
    }
}
