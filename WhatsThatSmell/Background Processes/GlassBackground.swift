import SwiftUI

struct GlassBackground: View {
    var body: some View {
        LinearGradient(gradient: Gradient(colors: [
            Color.blue.opacity(0.3),
            Color.purple.opacity(0.2)
        ]), startPoint: .topLeading, endPoint: .bottomTrailing)
            .ignoresSafeArea()
    }
}
