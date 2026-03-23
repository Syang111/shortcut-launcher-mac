import SwiftUI

struct SearchView: View {
    @ObservedObject var viewModel: SearchViewModel
    let dismiss: () -> Void

    init(viewModel: SearchViewModel, dismiss: @escaping () -> Void = {}) {
        self.viewModel = viewModel
        self.dismiss = dismiss
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 12) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(.secondary)

                SearchQueryTextField(
                    text: queryBinding,
                    placeholder: "Search shortcuts",
                    fontSize: SearchViewPresentation.searchFieldFontSize,
                    onCommand: handleQueryCommand
                )
                .frame(height: 34)
            }
            .padding(.horizontal, SearchViewPresentation.headerHorizontalPadding)
            .padding(.top, SearchViewPresentation.headerTopPadding)
            .padding(.bottom, SearchViewPresentation.headerBottomPadding)

            Rectangle()
                .fill(Color.primary.opacity(0.09))
                .frame(height: 1)
                .padding(.horizontal, SearchViewPresentation.dividerHorizontalInset)

            Group {
                if viewModel.query.isEmpty {
                    EmptyStateView()
                } else if viewModel.results.isEmpty {
                    EmptyStateView(
                        title: "No shortcuts found",
                        message: "Try a broader action, app name, alias, or key chord."
                    )
                } else {
                    ScrollViewReader { proxy in
                        ScrollView {
                            LazyVStack(spacing: 2) {
                                ForEach(viewModel.results) { record in
                                    SearchResultRowView(
                                        record: record,
                                        isSelected: SearchViewPresentation.isSelected(
                                            recordID: record.id,
                                            selectedID: viewModel.selectedID
                                        )
                                    )
                                    .id(record.id)
                                }
                            }
                            .padding(.horizontal, SearchViewPresentation.resultsHorizontalPadding)
                            .padding(.vertical, SearchViewPresentation.listVerticalPadding)
                        }
                        .frame(
                            minHeight: listHeight,
                            maxHeight: listHeight,
                            alignment: .top
                        )
                        .onChange(of: viewModel.selectedID) { selectedID in
                            guard let selectedID else {
                                return
                            }

                            withAnimation(.easeOut(duration: 0.12)) {
                                proxy.scrollTo(selectedID, anchor: .center)
                            }
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .padding(.bottom, SearchViewPresentation.resultsBottomPadding)
        }
        .frame(
            width: SearchViewPresentation.panelWidth,
            height: SearchViewPresentation.panelHeight,
            alignment: .top
        )
        .background(
            ZStack {
                RoundedRectangle(
                    cornerRadius: SearchViewPresentation.panelCornerRadius,
                    style: .continuous
                )
                .fill(.regularMaterial)

                RoundedRectangle(
                    cornerRadius: SearchViewPresentation.panelCornerRadius,
                    style: .continuous
                )
                .fill(
                    LinearGradient(
                        colors: [
                            Color(nsColor: .windowBackgroundColor).opacity(0.82),
                            Color(nsColor: .underPageBackgroundColor).opacity(0.68)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
            }
        )
        .overlay(
            RoundedRectangle(
                cornerRadius: SearchViewPresentation.panelCornerRadius,
                style: .continuous
            )
                .strokeBorder(Color.white.opacity(0.18), lineWidth: 1)
        )
        .shadow(color: Color.black.opacity(0.16), radius: 28, x: 0, y: 18)
        .onMoveCommand(perform: handleMoveCommand)
        .onExitCommand(perform: dismiss)
    }

    private var queryBinding: Binding<String> {
        Binding(
            get: { viewModel.query },
            set: { viewModel.updateQuery($0) }
        )
    }

    private var hasSelectedVisibleRow: Bool {
        guard let selectedID = viewModel.selectedID else {
            return false
        }

        return viewModel.results.contains(where: { $0.id == selectedID })
    }

    private var listHeight: CGFloat {
        SearchViewPresentation.minimumVisibleListHeight(
            resultCount: viewModel.results.count,
            hasSelectedVisibleRow: hasSelectedVisibleRow
        )
    }

    private func handleMoveCommand(_ direction: MoveCommandDirection) {
        switch direction {
        case .down:
            viewModel.moveSelectionDown()
        case .up:
            viewModel.moveSelectionUp()
        default:
            break
        }
    }

    private func handleQueryCommand(_ command: SearchTextFieldCommand) {
        switch command {
        case .moveDown:
            viewModel.moveSelectionDown()
        case .moveUp:
            viewModel.moveSelectionUp()
        case .submit:
            viewModel.handleReturn()
        case .cancel:
            dismiss()
        }
    }
}
