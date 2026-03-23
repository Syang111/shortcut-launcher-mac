# Hotkey Settings And Panel Polish Implementation Plan

> **For agentic workers:** REQUIRED: Use superpowers:subagent-driven-development (if subagents available) or superpowers:executing-plans to implement this plan. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Add editable app-level hotkey settings with a default `Control+Space` toggle, expose menu items that open both user JSON files, and remove the remaining gray corner artifacts from the floating search panel.

**Architecture:** Keep shortcut search data and app settings separate. Add a small settings layer that owns `settings.json`, reuse the existing file-watching pattern for runtime reload, and refactor hotkey registration so it accepts a parsed key chord instead of a hardcoded modifier/key pair. Keep the corner-artifact fix tightly scoped to the panel/view rendering path without touching search logic.

**Tech Stack:** Swift, AppKit, SwiftUI, Carbon, XCTest, xcodebuild

---

## File Map

- `ShortcutLauncher/Data/AppSettings.swift`
  Create the app-settings model and defaults, including the canonical fallback `Control+Space`.
- `ShortcutLauncher/Data/AppSettingsStore.swift`
  Create the canonical settings file path, default-file creation, JSON load/validation, and fallback behavior.
- `ShortcutLauncher/Data/ShortcutRepository.swift`
  Reuse the existing canonical user shortcut file path instead of moving shortcut-file ownership into the settings layer.
- `ShortcutLauncher/App/HotkeyManager.swift`
  Replace the hardcoded `Option+Space` registration path with a chord-driven registration API and add attempted-hotkey diagnostics.
- `ShortcutLauncher/App/AppEnvironment.swift`
  Load settings at startup, watch `settings.json`, re-register the hotkey on change, and wire the new menu actions.
- `ShortcutLauncher/App/MenuBarController.swift`
  Add `Open User Shortcuts` and `Open Settings File` entries and expose closures for those actions.
- `ShortcutLauncher/Data/UserOverrideWatcher.swift`
  Reuse the existing generic directory watcher for `settings.json` as a second independently wired watcher instance.
- `ShortcutLauncher/Features/Search/SearchView.swift`
  Remove any remaining view-layer surface treatment that can create detached gray corner chips.
- `ShortcutLauncher/App/SearchPanelController.swift`
  Adjust only the outer panel/window rendering details if the artifact is coming from the NSPanel surface rather than the SwiftUI view.
- `ShortcutLauncherTests/SearchViewSurfaceStyleTests.swift`
  Add deterministic surface-style regression tests for the outer rounded panel treatment.
- `ShortcutLauncherTests/AppSettingsStoreTests.swift`
  Add focused tests for settings file paths, default content, and fallback behavior.
- `ShortcutLauncherTests/HotkeyManagerTests.swift`
  Add focused tests for attempted registration, fallback order, and diagnostics.
- `ShortcutLauncherTests/MenuBarControllerTests.swift`
  Add focused tests for menu structure and action routing.
- `ShortcutLauncherTests/SearchViewModelTests.swift`
  Extend existing panel regression coverage if panel-surface checks need to live with `SearchPanelControllerTests`.
- `docs/superpowers/specs/2026-03-23-hotkey-settings-and-panel-polish-design.md`
  Source-of-truth spec for this plan.

Notes:

- `project.yml` already includes `ShortcutLauncher` and `ShortcutLauncherTests` as directory-based source roots, so adding new Swift files should not require `xcodegen generate`.
- Do not touch `shortcuts.user.json` schema. Only open/create that file from the menu.

## Chunk 1: Add Settings File Support And Default App Hotkey Model

### Task 1: Create the settings model and store with deterministic defaults

**Files:**
- Create: `ShortcutLauncher/Data/AppSettings.swift`
- Create: `ShortcutLauncher/Data/AppSettingsStore.swift`
- Create: `ShortcutLauncherTests/AppSettingsStoreTests.swift`

- [ ] **Step 1: Write the failing settings-path and default-content tests**

Add tests that prove:
- the canonical settings path is `~/Library/Application Support/com.shiyang.shortcut-launcher/settings.json`
- missing settings fall back to `Control+Space`
- parsing and validating `toggleHotkey` accepts `Control+Space` and rejects malformed values before registration is attempted
- creating the settings file writes:

```json
{"toggleHotkey":"Control+Space"}
```

- reusing the existing canonical user shortcuts path still produces:

```json
[]
```

- [ ] **Step 2: Run the targeted tests to verify RED**

Run:

```bash
xcodebuild test -project ShortcutLauncher.xcodeproj -scheme ShortcutLauncher -destination 'platform=macOS' -only-testing:ShortcutLauncherTests/AppSettingsStoreTests
```

Expected: FAIL because the settings store/types do not exist yet.

- [ ] **Step 3: Implement the minimal settings model**

Create a small settings model such as:

```swift
struct AppSettings: Equatable, Codable {
    static let fallbackToggleHotkey = "Control+Space"

    var toggleHotkey: String

    static let `default` = AppSettings(toggleHotkey: fallbackToggleHotkey)
}
```

- [ ] **Step 4: Implement the minimal settings store**

Create a store that owns:
- canonical settings URL
- default file creation for both JSON files
- JSON decoding with fallback to `.default`

Prefer dependency injection for `FileManager`, bundle identifier, and test roots so path/file creation is unit-testable.

Do not move `shortcuts.user.json` ownership into `AppSettingsStore`. Reuse `ShortcutRepository.userOverrideURL()` or extract only the shared path/default-file creation helper without changing shortcut-data ownership boundaries.

- [ ] **Step 5: Run the targeted tests to verify GREEN**

Run:

```bash
xcodebuild test -project ShortcutLauncher.xcodeproj -scheme ShortcutLauncher -destination 'platform=macOS' -only-testing:ShortcutLauncherTests/AppSettingsStoreTests
```

Expected: PASS.

- [ ] **Step 6: Commit the settings-store slice**

```bash
git add ShortcutLauncher/Data/AppSettings.swift ShortcutLauncher/Data/AppSettingsStore.swift ShortcutLauncherTests/AppSettingsStoreTests.swift
git commit -m "feat: add app settings store for hotkey config"
```

## Chunk 2: Make Hotkey Registration Settings-Driven And Reloadable

### Task 2: Refactor hotkey registration to use settings and preserve last valid state

**Files:**
- Modify: `ShortcutLauncher/App/HotkeyManager.swift`
- Modify: `ShortcutLauncher/App/AppEnvironment.swift`
- Optional Modify: `ShortcutLauncher/Data/UserOverrideWatcher.swift`
- Create: `ShortcutLauncherTests/HotkeyManagerTests.swift`

- [ ] **Step 1: Write the failing hotkey-behavior tests**

Add tests that prove:
- the startup default attempts `Control+Space`, not `Option+Space`
- invalid settings preserve the previously working hotkey
- invalid `settings.json` content records diagnostics before fallback behavior is applied
- if both the configured hotkey and fallback `Control+Space` fail, no global hotkey is active but diagnostics records the attempted hotkey strings
- settings reload and shortcut-data reload can fail independently without blocking each other

Use a registrar abstraction instead of calling Carbon directly in tests. The abstraction should let tests record attempted key-code/modifier registrations and force specific failures.

- [ ] **Step 2: Run the targeted tests to verify RED**

Run:

```bash
xcodebuild test -project ShortcutLauncher.xcodeproj -scheme ShortcutLauncher -destination 'platform=macOS' -only-testing:ShortcutLauncherTests/HotkeyManagerTests
```

Expected: FAIL because `HotkeyManager` is still hardcoded to `Option+Space` and has no injection boundary for deterministic tests.

- [ ] **Step 3: Introduce a registration boundary in `HotkeyManager`**

Refactor `HotkeyManager` so it accepts a small registrar surface, for example:

```swift
protocol GlobalHotkeyRegistering {
    func register(keyCode: UInt32, modifiers: UInt32, id: EventHotKeyID) -> OSStatus
    func unregister(_ ref: EventHotKeyRef)
}
```

Do not keep direct hardcoded `kVK_Space` + `optionKey` inside the public registration path.

- [ ] **Step 4: Add a settings-driven hotkey API**

Add a higher-level method that accepts a parsed hotkey source string such as `Control+Space`, validates it through the existing chord parser or a dedicated conversion helper, and then registers the Carbon hotkey.

Implementation rules:
- preserve the current working hotkey until the replacement target is validated
- record diagnostics including the attempted hotkey string on failure
- return enough information for `AppEnvironment` to decide whether to keep the old hotkey or accept the new one

- [ ] **Step 5: Wire initial settings load and startup hotkey registration in `AppEnvironment`**

Update `AppEnvironment` startup so it does all of the following:
- load `AppSettings`
- register the initial toggle hotkey using the loaded settings or fallback default

- [ ] **Step 6: Run the targeted tests after startup wiring**

Run:

```bash
xcodebuild test -project ShortcutLauncher.xcodeproj -scheme ShortcutLauncher -destination 'platform=macOS' -only-testing:ShortcutLauncherTests/HotkeyManagerTests
```

Expected: PASS for startup registration and fallback-path assertions, with settings-reload behavior still missing.

- [ ] **Step 7: Wire the second watcher and reload path in `AppEnvironment`**

Update `AppEnvironment` so it additionally:
- starts a second watcher instance on `settings.json`
- reloads settings and re-registers the hotkey immediately on valid changes
- keeps shortcut-reload failure handling separate from settings-reload failure handling

- [ ] **Step 8: Run the targeted tests to verify GREEN**

Run:

```bash
xcodebuild test -project ShortcutLauncher.xcodeproj -scheme ShortcutLauncher -destination 'platform=macOS' -only-testing:ShortcutLauncherTests/HotkeyManagerTests -only-testing:ShortcutLauncherTests/AppSettingsStoreTests
```

Expected: PASS.

- [ ] **Step 9: Commit the hotkey-reload slice**

```bash
git add ShortcutLauncher/App/HotkeyManager.swift ShortcutLauncher/App/AppEnvironment.swift ShortcutLauncher/Data/UserOverrideWatcher.swift ShortcutLauncherTests/HotkeyManagerTests.swift ShortcutLauncherTests/AppSettingsStoreTests.swift
git commit -m "feat: reload global hotkey from app settings"
```

## Chunk 3: Add Menu Entries And File Opening Behavior

### Task 3: Expose the two JSON files from the menu bar

**Files:**
- Modify: `ShortcutLauncher/App/MenuBarController.swift`
- Modify: `ShortcutLauncher/App/AppEnvironment.swift`
- Modify: `ShortcutLauncher/Data/AppSettingsStore.swift`
- Modify: `ShortcutLauncher/Data/ShortcutRepository.swift`
- Create: `ShortcutLauncherTests/MenuBarControllerTests.swift`

- [ ] **Step 1: Write the failing menu and action tests**

Add tests that prove:
- the menu order is `Open Search`, `Open User Shortcuts`, `Open Settings File`, `Diagnostics`, `Quit`
- selecting `Open User Shortcuts` routes to a callback distinct from `Open Settings File`
- opening either file ensures parent directory + default file contents exist before the app asks the system to open the JSON file

Keep the actual editor-opening side effect behind an injectable closure or helper so the tests can assert the URL passed for opening.

- [ ] **Step 2: Run the targeted tests to verify RED**

Run:

```bash
xcodebuild test -project ShortcutLauncher.xcodeproj -scheme ShortcutLauncher -destination 'platform=macOS' -only-testing:ShortcutLauncherTests/MenuBarControllerTests
```

Expected: FAIL because the menu currently exposes only `Open Search`, `Diagnostics`, and `Quit`.

- [ ] **Step 3: Extend `MenuBarController` with the two new actions**

Add new callbacks on the action handler, for example:

```swift
var onOpenUserShortcuts: (() -> Void)?
var onOpenSettingsFile: (() -> Void)?
```

Update the menu structure without disturbing the existing `Open Search`, diagnostics, or quit actions.

- [ ] **Step 4: Wire file creation + opening in `AppEnvironment`**

Implement small helpers in `AppEnvironment` that:
- call the settings store to ensure `settings.json` exists with default content
- call the existing shortcut-data path owner to ensure `shortcuts.user.json` exists with default content
- use `NSWorkspace.shared.open(fileURL)` to open the JSON file in the user's default editor
- record diagnostics on failure rather than silently doing nothing

- [ ] **Step 5: Run the targeted tests to verify GREEN**

Run:

```bash
xcodebuild test -project ShortcutLauncher.xcodeproj -scheme ShortcutLauncher -destination 'platform=macOS' -only-testing:ShortcutLauncherTests/MenuBarControllerTests -only-testing:ShortcutLauncherTests/AppSettingsStoreTests
```

Expected: PASS.

- [ ] **Step 6: Commit the menu/file-opening slice**

```bash
git add ShortcutLauncher/App/MenuBarController.swift ShortcutLauncher/App/AppEnvironment.swift ShortcutLauncher/Data/AppSettingsStore.swift ShortcutLauncher/Data/ShortcutRepository.swift ShortcutLauncherTests/MenuBarControllerTests.swift ShortcutLauncherTests/AppSettingsStoreTests.swift
git commit -m "feat: open user shortcut and settings files from menu bar"
```

## Chunk 4: Remove The Remaining Gray Corner Artifacts

### Task 4: Make the search panel render as one clean rounded surface

**Files:**
- Modify: `ShortcutLauncher/Features/Search/SearchView.swift`
- Modify: `ShortcutLauncher/App/SearchPanelController.swift`
- Modify: `ShortcutLauncherTests/SearchViewModelTests.swift`
  This file already contains the `SearchPanelControllerTests` test class used by the targeted `-only-testing:ShortcutLauncherTests/SearchPanelControllerTests` commands below.
- Create: `ShortcutLauncherTests/SearchViewSurfaceStyleTests.swift`

- [ ] **Step 1: Write the failing surface-style regression tests**

Add or update tests that pin the non-subjective surface contract:
- borderless panel with clear outer window background remains true
- extract a small surface-style helper from `SearchView` if needed so the tests can assert the outer panel uses a single rounded-surface treatment rather than stacked competing outer decorations that can create detached gray corner chips

- [ ] **Step 2: Run the targeted tests to verify RED**

Run:

```bash
xcodebuild test -project ShortcutLauncher.xcodeproj -scheme ShortcutLauncher -destination 'platform=macOS' -only-testing:ShortcutLauncherTests/SearchPanelControllerTests -only-testing:ShortcutLauncherTests/SearchViewSurfaceStyleTests
```

Expected: FAIL because the new surface-style regression check catches the current outer surface setup.

- [ ] **Step 3: Simplify the outer panel surface styling**

Inspect `SearchView` first. The likely culprits are the stacked material/gradient fills, border stroke, or clipping order. Make the smallest change that preserves the Spotlight-like look while ensuring the outer silhouette is a single rounded surface.

If the artifact is still coming from the NSPanel layer after the view change, adjust `SearchPanelController` only as needed.

- [ ] **Step 4: Run the targeted tests to verify GREEN**

Run:

```bash
xcodebuild test -project ShortcutLauncher.xcodeproj -scheme ShortcutLauncher -destination 'platform=macOS' -only-testing:ShortcutLauncherTests/SearchPanelControllerTests -only-testing:ShortcutLauncherTests/SearchViewSurfaceStyleTests
```

Expected: PASS.

- [ ] **Step 5: Run build verification**

Run:

```bash
xcodebuild -project ShortcutLauncher.xcodeproj -scheme ShortcutLauncher -configuration Debug -destination 'platform=macOS' build
```

Expected: `BUILD SUCCEEDED`

- [ ] **Step 6: Commit the panel-polish slice**

```bash
git add ShortcutLauncher/Features/Search/SearchView.swift ShortcutLauncher/App/SearchPanelController.swift ShortcutLauncherTests/SearchViewSurfaceStyleTests.swift ShortcutLauncherTests/SearchViewModelTests.swift
git commit -m "fix: remove remaining spotlight panel corner artifacts"
```

## Chunk 5: Full Verification And Manual Acceptance

### Task 5: Verify the integrated behavior end to end

**Files:**
- No planned code changes unless verification reveals a regression

- [ ] **Step 1: Run the full test suite**

Run:

```bash
xcodebuild test -project ShortcutLauncher.xcodeproj -scheme ShortcutLauncher -destination 'platform=macOS'
```

Expected: all tests pass.

- [ ] **Step 2: Run the Debug app build**

Run:

```bash
xcodebuild -project ShortcutLauncher.xcodeproj -scheme ShortcutLauncher -configuration Debug -destination 'platform=macOS' build
```

Expected: `BUILD SUCCEEDED`

- [ ] **Step 3: Manual acceptance**

Verify all of the following in the built app:
- the menu bar shows `Open User Shortcuts` and `Open Settings File`
- clicking either entry creates and opens the corresponding JSON file in the default editor
- with no settings file present, `Control+Space` opens the panel
- with no settings file present, `Option+Space` does not act as the default toggle hotkey
- editing `settings.json` to a valid hotkey makes the new hotkey work without app restart
- editing `settings.json` to an invalid hotkey preserves the previous working hotkey
- writing invalid JSON into `settings.json` records diagnostics and preserves the previous working hotkey
- if hotkey registration fails, `Diagnostics` records the attempted hotkey string and the menu bar remains usable
- breaking `shortcuts.user.json` does not block a valid settings hotkey change from taking effect
- in both compact and expanded panel states, there are no detached gray corner blocks outside the rounded outer silhouette

- [ ] **Step 4: Commit only if verification-required fixes were needed**

```bash
git add ShortcutLauncher/App/AppEnvironment.swift ShortcutLauncher/App/HotkeyManager.swift ShortcutLauncher/App/MenuBarController.swift ShortcutLauncher/App/SearchPanelController.swift ShortcutLauncher/Data/AppSettings.swift ShortcutLauncher/Data/AppSettingsStore.swift ShortcutLauncher/Data/ShortcutRepository.swift ShortcutLauncher/Features/Search/SearchView.swift ShortcutLauncherTests/AppSettingsStoreTests.swift ShortcutLauncherTests/HotkeyManagerTests.swift ShortcutLauncherTests/MenuBarControllerTests.swift ShortcutLauncherTests/SearchViewModelTests.swift ShortcutLauncherTests/SearchViewSurfaceStyleTests.swift
git commit -m "fix: close hotkey settings and panel polish acceptance gaps"
```

Skip this step if verification passes without additional code changes.
