import SwiftUI

struct EmptyStateView: View {
    let title: String
    let message: String
    let minHeight: CGFloat

    init(
        title: String = "Search shortcuts",
        message: String = "Type an app, action, alias, or key chord such as cmd c.",
        minHeight: CGFloat = 248
    ) {
        self.title = title
        self.message = message
        self.minHeight = minHeight
    }

    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 24, weight: .medium))
                .foregroundStyle(Color.secondary.opacity(0.78))

            Text(title)
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(Color.primary.opacity(0.92))

            Text(message)
                .font(.system(size: 13))
                .foregroundStyle(Color.secondary.opacity(0.82))
                .multilineTextAlignment(.center)
                .frame(maxWidth: 320)
        }
        .frame(maxWidth: .infinity, minHeight: minHeight)
        .padding(.horizontal, 24)
    }
}
