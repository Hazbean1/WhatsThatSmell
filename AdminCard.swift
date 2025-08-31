import SwiftUI

struct AdminCard<Content: View>: View {
    let title: String?
    let icon: String?
    let tint: Color
    @ViewBuilder var content: Content

    init(title: String? = nil, icon: String? = nil, tint: Color = .accentColor, @ViewBuilder content: () -> Content) {
        self.title = title
        self.icon = icon
        self.tint = tint
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            if title != nil || icon != nil {
                HStack(spacing: 10) {
                    if let icon {
                        Image(systemName: icon)
                            .foregroundStyle(tint)
                            .font(.title3.weight(.semibold))
                            .accessibilityHidden(true)
                    }
                    if let title {
                        Text(title)
                            .font(.headline)
                            .foregroundStyle(.primary)
                    }
                    Spacer()
                }
                .padding(.top, 2)
            }
            content
        }
        .padding(18)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(.ultraThinMaterial)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .strokeBorder(.white.opacity(0.08))
        )
        .shadow(color: .black.opacity(0.08), radius: 6, y: 2)
    }
}

#if DEBUG
#Preview {
    VStack(spacing: 16) {
        AdminCard(title: "Example", icon: "gear") {
            Text("Body content")
            Button("Action") {}
                .buttonStyle(.borderedProminent)
        }
        AdminCard {
            Text("No header card")
        }
    }
    .padding()
}
#endif
