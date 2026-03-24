import SwiftUI

struct QuickActionsView: View {
    @ObservedObject var viewModel: QuickActionsViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Quick Actions")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(.primary)

            VStack(spacing: 6) {
                ForEach(viewModel.actions) { action in
                    row(for: action)
                }
            }
        }
        .padding(16)
        .frame(width: 360, alignment: .topLeading)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(Color(nsColor: NSColor.windowBackgroundColor))
        )
        .onMoveCommand(perform: handleMoveCommand)
        .onExitCommand(perform: viewModel.handleEscape)
    }

    private func row(for action: QuickActionItem) -> some View {
        let isSelected = action.id.rawValue == viewModel.selectedID

        return Button(action.title) {
            viewModel.handleReturn()
        }
        .buttonStyle(.plain)
        .font(.system(size: 14, weight: .medium))
        .foregroundStyle(.primary)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(isSelected ? Color.primary.opacity(0.12) : Color.clear)
        )
        .contentShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        .onTapGesture {
            viewModel.handleReturn()
        }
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
