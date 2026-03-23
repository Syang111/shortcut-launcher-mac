import SwiftUI

struct EmptyStateView: View {
    let title: String
    let message: String

    init(
        title: String = "Search shortcuts",
        message: String = "Type an app, action, alias, or key chord such as cmd c."
    ) {
        self.title = title
        self.message = message
    }

    var body: some View {
        VStack(spacing: 10) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 26, weight: .medium))
                .foregroundStyle(Color.secondary.opacity(0.9))

            Text(title)
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(Color.primary.opacity(0.92))

            Text(message)
                .font(.system(size: 13))
                .foregroundStyle(Color.secondary.opacity(0.9))
                .multilineTextAlignment(.center)
                .frame(maxWidth: 300)
        }
        .frame(maxWidth: .infinity, minHeight: 236)
        .padding(.horizontal, 24)
    }
}
