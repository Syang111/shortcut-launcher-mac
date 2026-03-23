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

                if !isSelected {
                    Text(Self.displayShortcut(for: record))
                        .font(
                            .system(
                                size: SearchViewPresentation.shortcutFontSize,
                                weight: .semibold,
                                design: .rounded
                            )
                        )
                        .foregroundStyle(Color.secondary.opacity(0.82))
                        .lineLimit(1)
                        .fixedSize(horizontal: true, vertical: false)
                }
            }

            if isSelected {
                selectedMetadataText
                    .lineLimit(1)
            } else {
                Text(record.app)
                    .font(.system(size: SearchViewPresentation.appFontSize, weight: .medium))
                    .foregroundStyle(Color.secondary.opacity(0.72))
                    .lineLimit(1)
            }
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

    private var selectedMetadataText: Text {
        Text(record.app)
            .font(.system(size: SearchViewPresentation.appFontSize, weight: .medium))
            .foregroundStyle(Color.secondary.opacity(0.88)) +
        Text("  ")
            .font(.system(size: SearchViewPresentation.appFontSize, weight: .medium))
            .foregroundStyle(Color.secondary.opacity(0.74)) +
        Text(Self.displayShortcut(for: record))
            .font(
                .system(
                    size: SearchViewPresentation.shortcutFontSize,
                    weight: .semibold,
                    design: .rounded
                )
            )
            .foregroundStyle(Color.accentColor.opacity(0.96))
    }

    static func selectedMetadataLine(for record: ShortcutRecord) -> String {
        "\(record.app)  \(displayShortcut(for: record))"
    }

    static func displayShortcut(for record: ShortcutRecord) -> String {
        (try? ShortcutKeyChord.parse(record.shortcut).displayString) ?? record.shortcut
    }
}
