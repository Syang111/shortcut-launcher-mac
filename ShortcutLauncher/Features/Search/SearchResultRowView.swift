import SwiftUI

struct SearchResultRowView: View {
    let record: ShortcutRecord
    let isSelected: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .firstTextBaseline, spacing: 16) {
                Text(record.action)
                    .font(.system(size: SearchViewPresentation.actionFontSize, weight: .semibold))
                    .foregroundStyle(Color.primary.opacity(isSelected ? 0.98 : 0.9))
                    .lineLimit(1)
                    .frame(maxWidth: .infinity, alignment: .leading)

                Text(Self.displayShortcut(for: record))
                    .font(
                        .system(
                            size: SearchViewPresentation.shortcutFontSize,
                            weight: .semibold,
                            design: .rounded
                        )
                    )
                    .foregroundStyle(Color.secondary.opacity(isSelected ? 0.92 : 0.82))
                    .lineLimit(1)
                    .fixedSize(horizontal: true, vertical: false)
            }

            Text(Self.metadataLine(for: record))
                .font(.system(size: SearchViewPresentation.appFontSize, weight: .medium))
                .foregroundStyle(Color.secondary.opacity(isSelected ? 0.8 : 0.72))
                .lineLimit(1)
        }
        .frame(
            maxWidth: .infinity,
            minHeight: SearchViewPresentation.rowMinHeight(isSelected: isSelected),
            alignment: .leading
        )
        .padding(.horizontal, SearchViewPresentation.rowHorizontalPadding)
        .contentShape(RoundedRectangle(cornerRadius: SearchViewPresentation.rowCornerRadius, style: .continuous))
        .background(
            Group {
                if isSelected {
                    RoundedRectangle(
                        cornerRadius: SearchViewPresentation.rowCornerRadius,
                        style: .continuous
                    )
                    .fill(Color.accentColor.opacity(0.12))
                }
            }
        )
        .overlay(
            Group {
                if isSelected {
                    RoundedRectangle(
                        cornerRadius: SearchViewPresentation.rowCornerRadius,
                        style: .continuous
                    )
                    .stroke(Color.accentColor.opacity(0.16), lineWidth: 1)
                }
            }
        )
    }

    static func metadataLine(for record: ShortcutRecord) -> String {
        "\(record.app)  \(textualShortcut(for: record))"
    }

    static func displayShortcut(for record: ShortcutRecord) -> String {
        (try? ShortcutKeyChord.parse(record.shortcut).displayString) ?? record.shortcut
    }

    private static func textualShortcut(for record: ShortcutRecord) -> String {
        let rawParts = record.shortcut
            .split(separator: "+")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        guard !rawParts.isEmpty else {
            return record.shortcut.lowercased()
        }

        return rawParts
            .map { textualShortcutToken(for: $0) }
            .joined(separator: "+")
    }

    private static func textualShortcutToken(for token: String) -> String {
        switch token.lowercased() {
        case "cmd", "⌘":
            return "command"
        case "ctrl", "ctl", "⌃":
            return "control"
        case "opt", "alt", "⌥":
            return "option"
        case "⇧":
            return "shift"
        default:
            return token.lowercased()
        }
    }
}
