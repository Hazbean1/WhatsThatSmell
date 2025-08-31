import SwiftUI

struct AdminPageHeader<TrailingActions: View>: View {
    let icon: String
    let title: String
    let description: String
    let linkText: String?
    let linkURL: URL?
    @ViewBuilder var trailingActions: TrailingActions

    init(
        icon: String,
        title: String,
        description: String,
        linkText: String? = nil,
        linkURL: URL? = nil,
        @ViewBuilder trailingActions: () -> TrailingActions = { EmptyView() }
    ) {
        self.icon = icon
        self.title = title
        self.description = description
        self.linkText = linkText
        self.linkURL = linkURL
        self.trailingActions = trailingActions()
    }

    var body: some View {
        VStack(spacing: 12) {
            HStack(alignment: .top) {
                VStack(spacing: 12) {
                    Image(systemName: icon)
                        .font(.system(size: 40, weight: .bold))
                        .foregroundStyle(.tint)
                        .accessibilityHidden(true)
                    Text(title)
                        .font(.title.bold())
                        .foregroundStyle(.primary)
                        .multilineTextAlignment(.center)
                    Text(description)
                        .font(.body)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 18)
                    if let linkText, let linkURL {
                        Link(linkText, destination: linkURL)
                            .font(.callout.bold())
                            .foregroundStyle(.tint)
                            .padding(.bottom, 4)
                            .accessibilityHint("Opens help in a browser.")
                    } else {
                        Spacer(minLength: 8)
                    }
                }
                .frame(maxWidth: .infinity)
                trailingActions
                    .alignmentGuide(.top) { d in d[.top] }
            }
            .frame(maxWidth: .infinity, alignment: .top)
            .padding(.top, 12)
            .padding(.horizontal, 8)
            .padding(.bottom, 12)
        }
        .background(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(.ultraThinMaterial)
        )
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .padding(.horizontal)
        .shadow(radius: 5)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(title). \(description)")
    }
}

#if DEBUG
#Preview {
    AdminPageHeader(
        icon: "gearshape.fill",
        title: "Game Setup",
        description: "Configure the rides and scent boxes below. Changes here affect what appears in the game.",
        linkText: "Learn more…",
        linkURL: URL(string: "https://example.com")
    ) {
        Button {
        } label: {
            Label("Action", systemImage: "ellipsis.circle")
        }
        .buttonStyle(.bordered)
        .padding(.trailing, 12)
        .padding(.top, 8)
    }
    .padding()
}
#endif
