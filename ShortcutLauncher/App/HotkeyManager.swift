import Carbon
import Foundation

@MainActor
final class HotkeyManager {
    enum Error: LocalizedError {
        case eventHandlerInstallationFailed(OSStatus)
        case registrationFailed(OSStatus)

        var errorDescription: String? {
            diagnosticMessage
        }

        var diagnosticMessage: String {
            switch self {
            case .eventHandlerInstallationFailed(let status):
                return "failed to install hotkey event handler (\(status))"
            case .registrationFailed(let status):
                return "failed to register Option+Space hotkey (\(status))"
            }
        }
    }

    private let diagnosticsStore: DiagnosticsStore
    private var hotKeyRef: EventHotKeyRef?
    private var eventHandlerRef: EventHandlerRef?
    private var toggleHandler: (() -> Bool)?

    init(diagnosticsStore: DiagnosticsStore) {
        self.diagnosticsStore = diagnosticsStore
    }

    func registerToggle(handler: @escaping () -> Bool) throws {
        toggleHandler = handler

        if eventHandlerRef == nil {
            var eventType = EventTypeSpec(
                eventClass: OSType(kEventClassKeyboard),
                eventKind: UInt32(kEventHotKeyPressed)
            )
            let installStatus = InstallEventHandler(
                GetEventDispatcherTarget(),
                { _, _, userData in
                    guard let userData else {
                        return noErr
                    }

                    let manager = Unmanaged<HotkeyManager>.fromOpaque(userData).takeUnretainedValue()
                    manager.handleHotkeyPressed()
                    return noErr
                },
                1,
                &eventType,
                Unmanaged.passUnretained(self).toOpaque(),
                &eventHandlerRef
            )

            guard installStatus == noErr else {
                throw Error.eventHandlerInstallationFailed(installStatus)
            }
        }

        if let hotKeyRef {
            UnregisterEventHotKey(hotKeyRef)
            self.hotKeyRef = nil
        }

        var hotKeyRef: EventHotKeyRef?
        let hotKeyID = EventHotKeyID(signature: fourCharCode(from: "SHLT"), id: 1)
        let registerStatus = RegisterEventHotKey(
            UInt32(kVK_Space),
            UInt32(optionKey),
            hotKeyID,
            GetEventDispatcherTarget(),
            0,
            &hotKeyRef
        )

        guard registerStatus == noErr, let hotKeyRef else {
            throw Error.registrationFailed(registerStatus)
        }

        self.hotKeyRef = hotKeyRef
        diagnosticsStore.record(
            DiagnosticEntry(level: .info, message: "hotkey registered; not triggered yet in this session")
        )
    }

    private func handleHotkeyPressed() {
        let timestamp = ISO8601DateFormatter().string(from: Date())
        diagnosticsStore.record(
            DiagnosticEntry(level: .info, message: "hotkey trigger received at \(timestamp)")
        )

        let didToggle = toggleHandler?() ?? false
        if !didToggle {
            diagnosticsStore.record(
                DiagnosticEntry(level: .error, message: "hotkey trigger received but panel activation failed")
            )
        }
    }

    deinit {
        if let hotKeyRef {
            UnregisterEventHotKey(hotKeyRef)
        }
    }
}

private func fourCharCode(from string: String) -> OSType {
    string.utf8.reduce(0) { ($0 << 8) + OSType($1) }
}
