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
        VStack(spacing: 12) {
            Image(systemName: "command")
                .font(.system(size: 28, weight: .medium))
                .foregroundStyle(.secondary)

            Text(title)
                .font(.system(size: 18, weight: .semibold))

            Text(message)
                .font(.system(size: 13))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 280)
        }
        .frame(maxWidth: .infinity, minHeight: 220)
    }
}
