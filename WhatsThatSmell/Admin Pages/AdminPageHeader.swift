import SwiftUI

struct AdminPageHeader<TrailingActions: View>: View {
    let icon: String
    let title: String
    let description: String
    let linkText: String?
    let linkURL: URL?
    let bottomPadding: CGFloat
    @ViewBuilder var trailingActions: TrailingActions

    init(
        icon: String,
        title: String,
        description: String,
        linkText: String? = nil,
        linkURL: URL? = nil,
        bottomPadding: CGFloat = 18,
        @ViewBuilder trailingActions: () -> TrailingActions = { EmptyView() }
    ) {
        self.icon = icon
        self.title = title
        self.description = description
        self.linkText = linkText
        self.linkURL = linkURL
        self.bottomPadding = bottomPadding
        self.trailingActions = trailingActions()
    }

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            // Leading content (icon + text) centered vertically to minimize height
            VStack(spacing: 8) {
                Image(systemName: icon)
                    .font(.system(size: 28, weight: .bold))
                    .foregroundStyle(.tint)
                    .accessibilityHidden(true)

                Text(title)
                    .font(.title2.bold())
                    .foregroundStyle(.primary)
                    .multilineTextAlignment(.center)

                Text(description)
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 12)

                if let linkText, let linkURL {
                    Link(linkText, destination: linkURL)
                        .font(.callout.bold())
                        .foregroundStyle(.tint)
                        .accessibilityHint("Opens help in a browser.")
                }
            }
            .frame(maxWidth: .infinity)

            // Optional trailing actions (e.g., buttons, pickers)
            trailingActions
                .alignmentGuide(.top) { d in d[.top] }
        }
        .frame(maxWidth: .infinity, alignment: .topLeading)
        // Establish consistent outer gaps for all pages:
        .padding(.vertical, 10)     // Vertical padding inside the rounded background
        .padding(.horizontal, 12)   // Horizontal padding inside the rounded background
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(.ultraThinMaterial)
        )
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        // Single source of truth for outer placement relative to the page:
        .padding(.horizontal)       // same horizontal page margin everywhere
        .padding(.top, 16)          // same top gap everywhere
        .padding(.bottom, bottomPadding) // configurable bottom gap (default 18)
        .shadow(radius: 3)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(title). \(description)")
    }
}

#if DEBUG
#Preview {
    VStack(spacing: 16) {
        AdminPageHeader(
            icon: "gearshape.fill",
            title: "Game Setup",
            description: "Configure the rides and scent boxes below. Changes here affect what appears in the game.",
            linkText: "Learn more…",
            linkURL: URL(string: "https://example.com")
        )

        AdminPageHeader(
            icon: "person.3",
            title: "Players",
            description: "View and manage game players. Sort, edit, or review scores."
        ) {
            Button {
            } label: {
                Label("Action", systemImage: "ellipsis.circle")
            }
            .buttonStyle(.bordered)
            .padding(.trailing, 6)
            .padding(.top, 4)
        }
    }
}
#endif
