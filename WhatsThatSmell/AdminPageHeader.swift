import SwiftUI

struct AdminPageHeader: View {
    let icon: String
    let title: String
    let description: String
    let linkText: String?
    let linkURL: URL?

    init(icon: String, title: String, description: String, linkText: String? = nil, linkURL: URL? = nil) {
        self.icon = icon
        self.title = title
        self.description = description
        self.linkText = linkText
        self.linkURL = linkURL
    }

    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 40, weight: .bold))
                .foregroundColor(.accentColor)
                .frame(maxWidth: .infinity)
                .padding(.top, 20)
            Text(title)
                .font(.title.bold())
                .multilineTextAlignment(.center)
            Text(description)
                .font(.body)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 18)
            if let linkText, let linkURL {
                Link(linkText, destination: linkURL)
                    .font(.callout.bold())
                    .foregroundColor(.blue)
                    .padding(.bottom, 20)
            } else {
                Spacer(minLength: 20)
            }
        }
        .background(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(Color.white)
                .background(.ultraThinMaterial)
        )
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .padding(.horizontal)
        .shadow(radius: 5)
    }
}

#if DEBUG
#Preview {
    AdminPageHeader(
        icon: "gearshape.fill",
        title: "Game Setup",
        description: "Configure the rides and scent boxes below. Changes here affect what appears in the game.",
        linkText: "Learn more…",
        linkURL: URL(string: "https://yourapp.help/admin/game-setup")
    )
    .padding()
}
#endif
