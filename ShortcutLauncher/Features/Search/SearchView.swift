import SwiftUI

struct SearchView: View {
    @ObservedObject var viewModel: SearchViewModel
    let dismiss: () -> Void

    @FocusState private var queryFocused: Bool

    init(viewModel: SearchViewModel, dismiss: @escaping () -> Void = {}) {
        self.viewModel = viewModel
        self.dismiss = dismiss
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            TextField("Search shortcuts", text: queryBinding)
                .textFieldStyle(.plain)
                .font(.system(size: 26, weight: .medium))
                .focused($queryFocused)
                .onSubmit {
                    viewModel.handleReturn()
                }

            Group {
                if viewModel.query.isEmpty {
                    EmptyStateView()
                } else if viewModel.results.isEmpty {
                    EmptyStateView(
                        title: "No shortcuts found",
                        message: "Try a broader action, app name, alias, or key chord."
                    )
                } else {
                    ScrollView {
                        LazyVStack(spacing: 8) {
                            ForEach(viewModel.results) { record in
                                SearchResultRowView(
                                    record: record,
                                    isSelected: viewModel.selectedID == record.id
                                )
                            }
                        }
                        .padding(.vertical, 2)
                    }
                    .frame(maxHeight: listHeight)
                }
            }
        }
        .padding(20)
        .frame(width: 640)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(.regularMaterial)
        )
        .onAppear {
            queryFocused = true
        }
        .onMoveCommand(perform: handleMoveCommand)
        .onExitCommand(perform: dismiss)
    }

    private var queryBinding: Binding<String> {
        Binding(
            get: { viewModel.query },
            set: { viewModel.updateQuery($0) }
        )
    }

    private var listHeight: CGFloat {
        CGFloat(min(viewModel.results.count, 8)) * 68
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
}
