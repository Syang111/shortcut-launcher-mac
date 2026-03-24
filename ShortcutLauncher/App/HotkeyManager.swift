import Carbon
import Foundation
import OSLog

struct GlobalHotkeyRegistrationToken {
    let id: UUID
    private let unregisterClosure: () -> Void

    init(id: UUID = UUID(), unregister: @escaping () -> Void) {
        self.id = id
        self.unregisterClosure = unregister
    }

    func unregister() {
        unregisterClosure()
    }
}

protocol GlobalHotkeyRegistering {
    func installHandler(_ handler: @escaping (String) -> Void) throws
    func register(
        hotkeyString: String,
        keyCode: UInt32,
        modifiers: UInt32
    ) throws -> GlobalHotkeyRegistrationToken
}

enum HotkeyRegistrarError: Error, Equatable, LocalizedError {
    case eventHandlerInstallationFailed(OSStatus)
    case registrationFailed(OSStatus, String)

    var errorDescription: String? {
        diagnosticMessage
    }

    var diagnosticMessage: String {
        switch self {
        case .eventHandlerInstallationFailed(let status):
            return "failed to install hotkey event handler (\(status))"
        case .registrationFailed(let status, let hotkeyString):
            return "failed to register hotkey '\(hotkeyString)' (\(status))"
        }
    }
}

struct HotkeyRegistrationOutcome: Equatable {
    let activeHotkey: String?
    let attemptedHotkeys: [String]
}

@MainActor
final class HotkeyManager {
    private static let logger = Logger(subsystem: "com.shiyang.shortcut-launcher", category: "Hotkey")
    enum Error: LocalizedError, Equatable {
        case unsupportedHotkey(String)
        case registrarFailure(String)

        var errorDescription: String? {
            switch self {
            case .unsupportedHotkey(let hotkeyString):
                return "unsupported hotkey '\(hotkeyString)'"
            case .registrarFailure(let message):
                return message
            }
        }
    }

    private let diagnosticsStore: DiagnosticsStore
    private let registrar: GlobalHotkeyRegistering
    private var registrationToken: GlobalHotkeyRegistrationToken?
    private var eventHandlerInstalled = false
    private var toggleHandler: (() -> Bool)?
    private(set) var activeHotkeyStringForTesting: String?

    init(
        diagnosticsStore: DiagnosticsStore,
        registrar: GlobalHotkeyRegistering = CarbonGlobalHotkeyRegistrar()
    ) {
        self.diagnosticsStore = diagnosticsStore
        self.registrar = registrar
    }

    func registerToggle(
        preferredHotkey: String,
        fallbackHotkey: String = AppSettings.fallbackToggleHotkey,
        handler: @escaping () -> Bool
    ) throws -> HotkeyRegistrationOutcome {
        toggleHandler = handler
        try installEventHandlerIfNeeded()

        let normalizedPreferredHotkey = normalize(hotkey: preferredHotkey)
        let normalizedFallbackHotkey = normalize(hotkey: fallbackHotkey)

        if activeHotkeyStringForTesting == normalizedPreferredHotkey {
            return HotkeyRegistrationOutcome(
                activeHotkey: normalizedPreferredHotkey,
                attemptedHotkeys: []
            )
        }

        if let currentHotkey = activeHotkeyStringForTesting {
            return HotkeyRegistrationOutcome(
                activeHotkey: try replaceActiveHotkey(
                    currentHotkey: currentHotkey,
                    preferredHotkey: normalizedPreferredHotkey
                ),
                attemptedHotkeys: normalizedPreferredHotkey == currentHotkey ? [] : [normalizedPreferredHotkey]
            )
        }

        return try registerWithoutExistingHotkey(
            preferredHotkey: normalizedPreferredHotkey,
            fallbackHotkey: normalizedFallbackHotkey
        )
    }

    private func installEventHandlerIfNeeded() throws {
        guard !eventHandlerInstalled else {
            return
        }

        do {
            try registrar.installHandler { [weak self] hotkeyString in
                Task { @MainActor [weak self] in
                    self?.handleHotkeyPressed(triggeredHotkey: hotkeyString)
                }
            }
            eventHandlerInstalled = true
        } catch let error as HotkeyRegistrarError {
            throw Error.registrarFailure(error.diagnosticMessage)
        } catch {
            throw Error.registrarFailure(error.localizedDescription)
        }
    }

    private func replaceActiveHotkey(
        currentHotkey: String,
        preferredHotkey: String
    ) throws -> String {
        guard currentHotkey != preferredHotkey else {
            return currentHotkey
        }

        guard let descriptor = makeGlobalHotkeyDescriptor(for: preferredHotkey) else {
            recordDiagnostic(
                level: .error,
                message: "failed to validate replacement hotkey '\(preferredHotkey)'"
            )
            return currentHotkey
        }

        do {
            Self.logger.info("Replacing hotkey from \(currentHotkey, privacy: .public) to \(preferredHotkey, privacy: .public)")
            let replacementToken = try registrar.register(
                hotkeyString: preferredHotkey,
                keyCode: descriptor.keyCode,
                modifiers: descriptor.modifiers
            )
            registrationToken?.unregister()
            registrationToken = replacementToken
            activeHotkeyStringForTesting = preferredHotkey
            diagnosticsStore.record(
                DiagnosticEntry(level: .info, message: "hotkey registered as \(preferredHotkey)")
            )
            return preferredHotkey
        } catch {
            recordDiagnostic(
                level: .error,
                message: diagnosticMessage(for: error, hotkeyString: preferredHotkey)
            )
            return currentHotkey
        }
    }

    private func registerWithoutExistingHotkey(
        preferredHotkey: String,
        fallbackHotkey: String
    ) throws -> HotkeyRegistrationOutcome {
        var attemptedHotkeys: [String] = []

        if let activeHotkey = try attemptFreshRegistration(
            hotkeyString: preferredHotkey,
            attemptedHotkeys: &attemptedHotkeys
        ) {
            return HotkeyRegistrationOutcome(activeHotkey: activeHotkey, attemptedHotkeys: attemptedHotkeys)
        }

        guard preferredHotkey != fallbackHotkey else {
            return HotkeyRegistrationOutcome(activeHotkey: nil, attemptedHotkeys: attemptedHotkeys)
        }

        let fallbackActiveHotkey = try attemptFreshRegistration(
            hotkeyString: fallbackHotkey,
            attemptedHotkeys: &attemptedHotkeys
        )
        return HotkeyRegistrationOutcome(
            activeHotkey: fallbackActiveHotkey,
            attemptedHotkeys: attemptedHotkeys
        )
    }

    private func attemptFreshRegistration(
        hotkeyString: String,
        attemptedHotkeys: inout [String]
    ) throws -> String? {
        attemptedHotkeys.append(hotkeyString)
        Self.logger.info("Attempting hotkey registration for \(hotkeyString, privacy: .public)")

        guard let descriptor = makeGlobalHotkeyDescriptor(for: hotkeyString) else {
            recordDiagnostic(
                level: .error,
                message: "failed to validate hotkey '\(hotkeyString)'"
            )
            return nil
        }

        do {
            let token = try registrar.register(
                hotkeyString: hotkeyString,
                keyCode: descriptor.keyCode,
                modifiers: descriptor.modifiers
            )
            registrationToken = token
            activeHotkeyStringForTesting = hotkeyString
            diagnosticsStore.record(
                DiagnosticEntry(level: .info, message: "hotkey registered as \(hotkeyString)")
            )
            Self.logger.info("Registered hotkey as \(hotkeyString, privacy: .public)")
            return hotkeyString
        } catch {
            Self.logger.error("Hotkey registration failed for \(hotkeyString, privacy: .public): \(error.localizedDescription, privacy: .public)")
            recordDiagnostic(
                level: .error,
                message: diagnosticMessage(for: error, hotkeyString: hotkeyString)
            )
            return nil
        }
    }

    private func diagnosticMessage(for error: Swift.Error, hotkeyString: String) -> String {
        switch error {
        case let registrarError as HotkeyRegistrarError:
            return registrarError.diagnosticMessage
        default:
            return "failed to register hotkey '\(hotkeyString)': \(error.localizedDescription)"
        }
    }

    private func normalize(hotkey: String) -> String {
        hotkey.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func recordDiagnostic(level: DiagnosticLevel, message: String) {
        diagnosticsStore.record(DiagnosticEntry(level: level, message: message))
    }

    private func handleHotkeyPressed(triggeredHotkey: String) {
        guard triggeredHotkey == activeHotkeyStringForTesting else {
            Self.logger.info("Ignoring hotkey event for \(triggeredHotkey, privacy: .public); active is \(self.activeHotkeyStringForTesting ?? "nil", privacy: .public)")
            return
        }

        Self.logger.info("Received active hotkey event for \(triggeredHotkey, privacy: .public)")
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
        registrationToken?.unregister()
    }
}

struct GlobalHotkeyDescriptor {
    let keyCode: UInt32
    let modifiers: UInt32
}

final class CarbonHotkeyRoutingState {
    private var hotkeyHandler: ((String) -> Void)?
    private var hotkeyStringsByID: [UInt32: String] = [:]

    func installHandler(_ handler: @escaping (String) -> Void) {
        hotkeyHandler = handler
    }

    func store(hotkeyString: String, for hotkeyID: UInt32) {
        hotkeyStringsByID[hotkeyID] = hotkeyString
    }

    func removeHotkey(for hotkeyID: UInt32) {
        hotkeyStringsByID.removeValue(forKey: hotkeyID)
    }

    func handleEvent(hotkeyID: UInt32) -> OSStatus {
        guard let hotkeyString = hotkeyStringsByID[hotkeyID] else {
            return OSStatus(eventNotHandledErr)
        }

        hotkeyHandler?(hotkeyString)
        return noErr
    }
}

final class CarbonGlobalHotkeyRegistrar: GlobalHotkeyRegistering {
    private static var nextHotkeyIDSeed: UInt32 = 1
    private static let logger = Logger(subsystem: "com.shiyang.shortcut-launcher", category: "CarbonHotkey")

    private var eventHandlerRef: EventHandlerRef?
    private let routingState = CarbonHotkeyRoutingState()

    func installHandler(_ handler: @escaping (String) -> Void) throws {
        routingState.installHandler(handler)

        guard eventHandlerRef == nil else {
            return
        }

        var eventType = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard),
            eventKind: UInt32(kEventHotKeyPressed)
        )

        let installStatus = InstallEventHandler(
            GetEventDispatcherTarget(),
            { _, eventRef, userData in
                guard let userData else {
                    return noErr
                }

                let registrar = Unmanaged<CarbonGlobalHotkeyRegistrar>
                    .fromOpaque(userData)
                    .takeUnretainedValue()
                return registrar.handleEvent(eventRef: eventRef)
            },
            1,
            &eventType,
            Unmanaged.passUnretained(self).toOpaque(),
            &eventHandlerRef
        )

        guard installStatus == noErr else {
            throw HotkeyRegistrarError.eventHandlerInstallationFailed(installStatus)
        }
    }

    func register(
        hotkeyString: String,
        keyCode: UInt32,
        modifiers: UInt32
    ) throws -> GlobalHotkeyRegistrationToken {
        var hotKeyRef: EventHotKeyRef?
        let hotkeyIDValue = CarbonGlobalHotkeyRegistrar.makeHotkeyID()
        let hotKeyID = EventHotKeyID(signature: fourCharCode(from: "SHLT"), id: hotkeyIDValue)

        let registerStatus = RegisterEventHotKey(
            keyCode,
            modifiers,
            hotKeyID,
            GetEventDispatcherTarget(),
            0,
            &hotKeyRef
        )

        guard registerStatus == noErr, let hotKeyRef else {
            throw HotkeyRegistrarError.registrationFailed(registerStatus, hotkeyString)
        }

        routingState.store(hotkeyString: hotkeyString, for: hotkeyIDValue)
        Self.logger.info("Carbon registered id=\(hotkeyIDValue) hotkey=\(hotkeyString, privacy: .public) keyCode=\(keyCode) modifiers=\(modifiers)")

        return GlobalHotkeyRegistrationToken {
            self.routingState.removeHotkey(for: hotkeyIDValue)
            UnregisterEventHotKey(hotKeyRef)
        }
    }

    private func handleEvent(eventRef: EventRef?) -> OSStatus {
        guard let eventRef else {
            return OSStatus(eventNotHandledErr)
        }

        var hotKeyID = EventHotKeyID()
        let status = GetEventParameter(
            eventRef,
            EventParamName(kEventParamDirectObject),
            EventParamType(typeEventHotKeyID),
            nil,
            MemoryLayout<EventHotKeyID>.size,
            nil,
            &hotKeyID
        )

        guard status == noErr else {
            return OSStatus(eventNotHandledErr)
        }

        Self.logger.info("Carbon event received id=\(hotKeyID.id)")
        return routingState.handleEvent(hotkeyID: hotKeyID.id)
    }

    private static func makeHotkeyID() -> UInt32 {
        defer {
            nextHotkeyIDSeed &+= 1
        }

        return nextHotkeyIDSeed
    }
}

private func fourCharCode(from string: String) -> OSType {
    string.utf8.reduce(0) { ($0 << 8) + OSType($1) }
}

func makeGlobalHotkeyDescriptor(for hotkeyString: String) -> GlobalHotkeyDescriptor? {
    guard let chord = try? ShortcutKeyChord.parse(hotkeyString) else {
        return nil
    }
    return makeGlobalHotkeyDescriptor(for: chord)
}

func makeGlobalHotkeyDescriptor(for chord: ShortcutKeyChord) -> GlobalHotkeyDescriptor? {
    guard let keyCode = keyCodeByKey[chord.key] else {
        return nil
    }

    let modifiers = chord.modifiers.reduce(UInt32(0)) { partialResult, modifier in
        partialResult | modifierFlag(for: modifier)
    }

    return GlobalHotkeyDescriptor(keyCode: keyCode, modifiers: modifiers)
}

private func modifierFlag(for modifier: Modifier) -> UInt32 {
    switch modifier {
    case .control:
        return UInt32(controlKey)
    case .option:
        return UInt32(optionKey)
    case .shift:
        return UInt32(shiftKey)
    case .command:
        return UInt32(cmdKey)
    }
}

private let keyCodeByKey: [String: UInt32] = [
    "A": UInt32(kVK_ANSI_A),
    "B": UInt32(kVK_ANSI_B),
    "C": UInt32(kVK_ANSI_C),
    "D": UInt32(kVK_ANSI_D),
    "E": UInt32(kVK_ANSI_E),
    "F": UInt32(kVK_ANSI_F),
    "G": UInt32(kVK_ANSI_G),
    "H": UInt32(kVK_ANSI_H),
    "I": UInt32(kVK_ANSI_I),
    "J": UInt32(kVK_ANSI_J),
    "K": UInt32(kVK_ANSI_K),
    "L": UInt32(kVK_ANSI_L),
    "M": UInt32(kVK_ANSI_M),
    "N": UInt32(kVK_ANSI_N),
    "O": UInt32(kVK_ANSI_O),
    "P": UInt32(kVK_ANSI_P),
    "Q": UInt32(kVK_ANSI_Q),
    "R": UInt32(kVK_ANSI_R),
    "S": UInt32(kVK_ANSI_S),
    "T": UInt32(kVK_ANSI_T),
    "U": UInt32(kVK_ANSI_U),
    "V": UInt32(kVK_ANSI_V),
    "W": UInt32(kVK_ANSI_W),
    "X": UInt32(kVK_ANSI_X),
    "Y": UInt32(kVK_ANSI_Y),
    "Z": UInt32(kVK_ANSI_Z),
    "0": UInt32(kVK_ANSI_0),
    "1": UInt32(kVK_ANSI_1),
    "2": UInt32(kVK_ANSI_2),
    "3": UInt32(kVK_ANSI_3),
    "4": UInt32(kVK_ANSI_4),
    "5": UInt32(kVK_ANSI_5),
    "6": UInt32(kVK_ANSI_6),
    "7": UInt32(kVK_ANSI_7),
    "8": UInt32(kVK_ANSI_8),
    "9": UInt32(kVK_ANSI_9),
    "-": UInt32(kVK_ANSI_Minus),
    "=": UInt32(kVK_ANSI_Equal),
    "[": UInt32(kVK_ANSI_LeftBracket),
    "]": UInt32(kVK_ANSI_RightBracket),
    ";": UInt32(kVK_ANSI_Semicolon),
    "'": UInt32(kVK_ANSI_Quote),
    ",": UInt32(kVK_ANSI_Comma),
    ".": UInt32(kVK_ANSI_Period),
    "/": UInt32(kVK_ANSI_Slash),
    "\\": UInt32(kVK_ANSI_Backslash),
    "`": UInt32(kVK_ANSI_Grave),
    "Space": UInt32(kVK_Space),
    "⇥": UInt32(kVK_Tab),
    "↩": UInt32(kVK_Return),
    "⎋": UInt32(kVK_Escape),
    "⌫": UInt32(kVK_Delete),
    "⌦": UInt32(kVK_ForwardDelete),
    "←": UInt32(kVK_LeftArrow),
    "→": UInt32(kVK_RightArrow),
    "↑": UInt32(kVK_UpArrow),
    "↓": UInt32(kVK_DownArrow),
    "F1": UInt32(kVK_F1),
    "F2": UInt32(kVK_F2),
    "F3": UInt32(kVK_F3),
    "F4": UInt32(kVK_F4),
    "F5": UInt32(kVK_F5),
    "F6": UInt32(kVK_F6),
    "F7": UInt32(kVK_F7),
    "F8": UInt32(kVK_F8),
    "F9": UInt32(kVK_F9),
    "F10": UInt32(kVK_F10),
    "F11": UInt32(kVK_F11),
    "F12": UInt32(kVK_F12),
    "F13": UInt32(kVK_F13),
    "F14": UInt32(kVK_F14),
    "F15": UInt32(kVK_F15),
    "F16": UInt32(kVK_F16),
    "F17": UInt32(kVK_F17),
    "F18": UInt32(kVK_F18),
    "F19": UInt32(kVK_F19),
    "F20": UInt32(kVK_F20)
]
