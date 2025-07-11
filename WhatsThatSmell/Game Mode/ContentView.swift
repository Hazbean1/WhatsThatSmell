import SwiftUI

struct ContentView: View {
    @State private var showInstructions = false

    var body: some View {
        HomeView(showInstructions: $showInstructions)
    }
}

struct ContentView_Previews: PreviewProvider {
    static var previews: some View {
        ContentView()
    }
}
