import SwiftUI

struct DiagnosticsView: View {
    @ObservedObject var store: DiagnosticsStore
    let userOverridePath: String

    init(store: DiagnosticsStore, userOverridePath: String = "") {
        self.store = store
        self.userOverridePath = userOverridePath
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Diagnostics")
                .font(.system(size: 24, weight: .semibold))

            summaryRow(title: "Hotkey", value: hotkeyState)
            summaryRow(title: "Last Trigger", value: lastTrigger)
            summaryRow(title: "Panel Activation", value: lastPanelActivationFailure)
            summaryRow(title: "User Override Path", value: userOverridePath.isEmpty ? "Not resolved yet" : userOverridePath)
            summaryRow(title: "Last Load", value: lastLoadMessage)

            Divider()

            ScrollView {
                LazyVStack(alignment: .leading, spacing: 10) {
                    if store.entries.isEmpty {
                        Text("No diagnostics recorded yet.")
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach(store.entries.reversed()) { entry in
                            VStack(alignment: .leading, spacing: 4) {
                                Text(entry.level.rawValue.capitalized)
                                    .font(.system(size: 11, weight: .bold))
                                    .foregroundStyle(color(for: entry.level))

                                Text(entry.message)
                                    .font(.system(size: 13))

                                if let sourcePath = entry.sourcePath {
                                    Text(sourcePath)
                                        .font(.system(size: 11))
                                        .foregroundStyle(.secondary)
                                }

                                if let recordIndex = entry.recordIndex {
                                    Text("Record Index: \(recordIndex)")
                                        .font(.system(size: 11))
                                        .foregroundStyle(.secondary)
                                }
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(12)
                            .background(
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .fill(Color.secondary.opacity(0.08))
                            )
                        }
                    }
                }
            }
        }
        .padding(20)
        .frame(minWidth: 640, minHeight: 480)
    }

    private var hotkeyState: String {
        store.entries.last(where: { $0.message.localizedCaseInsensitiveContains("hotkey registered") || $0.message.localizedCaseInsensitiveContains("failed to register") })?.message
            ?? "Unknown"
    }

    private var lastTrigger: String {
        store.entries.last(where: { $0.message.localizedCaseInsensitiveContains("hotkey trigger received") })?.message
            ?? "No trigger received yet"
    }

    private var lastPanelActivationFailure: String {
        store.entries.last(where: { $0.message.localizedCaseInsensitiveContains("panel activation failed") })?.message
            ?? "No failures recorded"
    }

    private var lastLoadMessage: String {
        store.entries.last(where: { $0.message.localizedCaseInsensitiveContains("load completed") || $0.message.localizedCaseInsensitiveContains("failed to load") })?.message
            ?? "No load recorded yet"
    }

    private func summaryRow(title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.system(size: 11, weight: .bold))
                .foregroundStyle(.secondary)

            Text(value)
                .font(.system(size: 13))
        }
    }

    private func color(for level: DiagnosticLevel) -> Color {
        switch level {
        case .info:
            return .secondary
        case .warning:
            return .orange
        case .error:
            return .red
        }
    }
}
