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
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 12) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(.secondary)

                TextField("Search shortcuts", text: queryBinding)
                    .textFieldStyle(.plain)
                    .font(.system(size: 27, weight: .medium))
                    .focused($queryFocused)
                    .onSubmit {
                        viewModel.handleReturn()
                    }
            }
            .padding(.horizontal, 20)
            .padding(.top, 18)
            .padding(.bottom, 16)

            Rectangle()
                .fill(Color.primary.opacity(0.09))
                .frame(height: 1)
                .padding(.horizontal, 14)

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
                        LazyVStack(spacing: 6) {
                            ForEach(viewModel.results) { record in
                                SearchResultRowView(
                                    record: record,
                                    isSelected: viewModel.selectedID == record.id
                                )
                            }
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 10)
                    }
                    .frame(maxHeight: listHeight)
                }
            }
            .padding(.bottom, 12)
        }
        .frame(width: 640)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(.regularMaterial)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .strokeBorder(Color.white.opacity(0.18), lineWidth: 1)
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
        CGFloat(min(viewModel.results.count, 8)) * 74 + 8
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
