import SwiftUI

struct SearchResultRowView: View {
    let record: ShortcutRecord
    let isSelected: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                Text(record.action)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Color.primary.opacity(isSelected ? 1 : 0.94))
                    .lineLimit(1)

                Spacer(minLength: 0)

                Text(displayShortcut)
                    .font(.system(size: 13, weight: .semibold, design: .rounded))
                    .foregroundStyle(isSelected ? Color.accentColor.opacity(0.9) : Color.secondary.opacity(0.95))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(
                        Capsule()
                            .fill(isSelected ? Color.accentColor.opacity(0.12) : Color.black.opacity(0.04))
                    )
                    .lineLimit(1)
            }

            Text(record.app)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(Color.secondary.opacity(isSelected ? 0.92 : 0.88))
                .lineLimit(1)

            if isSelected, let aliasSummary {
                Text(aliasSummary)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(Color.secondary.opacity(0.84))
                    .lineLimit(1)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(isSelected ? Color.accentColor.opacity(0.14) : Color.white.opacity(0.001))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(
                    isSelected ? Color.accentColor.opacity(0.28) : Color.primary.opacity(0.06),
                    lineWidth: 1
                )
        )
        .shadow(
            color: isSelected ? Color.black.opacity(0.08) : Color.clear,
            radius: 8,
            x: 0,
            y: 2
        )
    }

    private var displayShortcut: String {
        (try? ShortcutKeyChord.parse(record.shortcut).displayString) ?? record.shortcut
    }

    private var aliasSummary: String? {
        let aliases = (record.tokens ?? []).prefix(3)
        guard !aliases.isEmpty else {
            return nil
        }

        return aliases.joined(separator: " · ")
    }
}
