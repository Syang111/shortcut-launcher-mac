import SwiftUI

struct SearchResultRowView: View {
    let record: ShortcutRecord
    let isSelected: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                Text(record.action)
                    .font(.system(size: 15, weight: .semibold))
                    .lineLimit(1)

                Spacer(minLength: 0)

                Text(displayShortcut)
                    .font(.system(size: 14, weight: .medium, design: .rounded))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            Text(record.app)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(.secondary)
                .lineLimit(1)

            if isSelected, let aliasSummary {
                Text(aliasSummary)
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(isSelected ? Color.accentColor.opacity(0.16) : Color.clear)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(isSelected ? Color.accentColor.opacity(0.25) : Color.secondary.opacity(0.08), lineWidth: 1)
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
