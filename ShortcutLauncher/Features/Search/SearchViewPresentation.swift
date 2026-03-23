import CoreGraphics

enum SearchViewPresentation {
    static let panelWidth: CGFloat = 720
    static let panelHeight: CGFloat = 612
    static let panelCornerRadius: CGFloat = 26
    static let searchFieldFontSize: CGFloat = 28
    static let actionFontSize: CGFloat = 18
    static let shortcutFontSize: CGFloat = 14
    static let appFontSize: CGFloat = 13
    static let headerHorizontalPadding: CGFloat = 22
    static let headerTopPadding: CGFloat = 20
    static let headerBottomPadding: CGFloat = 18
    static let dividerHorizontalInset: CGFloat = 18
    static let resultsHorizontalPadding: CGFloat = 14
    static let resultsBottomPadding: CGFloat = 16
    static let rowHorizontalPadding: CGFloat = 18
    static let rowCornerRadius: CGFloat = 14
    static let selectedRowMinHeight: CGFloat = 74
    static let unselectedRowMinHeight: CGFloat = 58
    static let listVerticalPadding: CGFloat = 10
    static let maximumVisibleResults = 8

    static func isSelected(recordID: String, selectedID: String?) -> Bool {
        recordID == selectedID
    }

    static func rowMinHeight(isSelected: Bool) -> CGFloat {
        isSelected ? selectedRowMinHeight : unselectedRowMinHeight
    }

    static func minimumVisibleListHeight(resultCount: Int, hasSelectedVisibleRow: Bool) -> CGFloat {
        guard resultCount > 0 else {
            return 0
        }

        let visibleResultCount = min(resultCount, maximumVisibleResults)
        let selectedRowCount = hasSelectedVisibleRow ? 1 : 0
        let unselectedRowCount = max(visibleResultCount - selectedRowCount, 0)

        let rowsHeight =
            (CGFloat(selectedRowCount) * selectedRowMinHeight) +
            (CGFloat(unselectedRowCount) * unselectedRowMinHeight)

        return rowsHeight + (listVerticalPadding * 2)
    }
}
