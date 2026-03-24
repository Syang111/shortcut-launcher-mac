# Quick Actions And App Icon Design

**Goal**

Add a keyboard-first fallback entry point for menu actions when the menu bar item is hidden or clipped, and create a product-appropriate app icon source asset.

## Problem

Users rely on the menu bar menu to open:
- `Open User Shortcuts`
- `Open Settings File`

When the menu bar item is hidden by the system or crowded out by other menu extras, those entry points become inaccessible. The current search hotkey only opens the search panel, not operational shortcuts.

## Decision

Implement a separate `Quick Actions` panel opened by its own global hotkey. This panel becomes a stable fallback for the menu bar actions and does not attempt to programmatically reveal the menu bar extra itself.

Builtin menu bar behavior stays unchanged. `Quick Actions` is an additional, keyboard-first fallback path.

## UX

### Quick Actions Panel

- Small floating panel, visually aligned with the current Spotlight-like surface language.
- No search field in v1.
- Fixed action list:
  - `Open Search`
  - `Open User Shortcuts`
  - `Open Settings File`
  - `Diagnostics`
  - `Quit`
- Keyboard navigation:
  - `↑` / `↓` move selection
  - `Return` executes selected action
  - `Esc` dismisses panel
- Mouse click also executes an action.

### Hotkey

- Existing search hotkey remains `Control+Space`.
- Add a second app-level hotkey for quick actions.
- Default recommendation: `Control+Option+Space`.
- This quick-actions hotkey should live in `settings.json` so advanced users can change it.

## Settings Impact

Extend `settings.json` with:

```json
{
  "toggleHotkey": "Control+Space",
  "quickActionsHotkey": "Control+Option+Space"
}
```

Validation rules match the existing hotkey validation model:
- malformed values are rejected
- unsupported-but-parsable global combinations are rejected
- invalid settings preserve the previous working quick-actions hotkey

## Architecture

### New Concepts

- A second global hotkey registration path in the environment
- A lightweight quick-actions panel controller
- A small view model or state holder for quick-actions selection and execution

### Existing Components To Reuse

- `HotkeyManager` registration pattern
- `SearchPanelController` style for floating panel behavior
- `MenuBarController` action definitions as the canonical action set
- existing file-opening and diagnostics actions already owned by `AppEnvironment`

### Boundaries

- `MenuBarController` still owns only the menu bar menu.
- `AppEnvironment` owns action wiring and both hotkey registrations.
- `QuickActionsPanelController` owns panel presentation and dismissal.
- `QuickActionsViewModel` owns selection and action dispatch for the panel contents.

## App Icon

Create an SVG source asset for the product icon with this direction:

- Spotlight / light-beam motif
- clear “search utility” feel
- restrained macOS-friendly palette
- central shortcut-related glyph treatment

The SVG is the editable source artifact for future exports; converting to the final `.appiconset` can be done in a follow-up or in the same implementation pass if lightweight.

## Acceptance Criteria

1. Pressing the quick-actions hotkey opens the action panel even if the menu bar icon is not visible.
2. The panel can open the user shortcuts file and settings file without relying on the menu bar item.
3. `Esc` dismisses the quick-actions panel.
4. Arrow keys move selection and `Return` executes the selected action.
5. `settings.json` can override the quick-actions hotkey.
6. Invalid quick-actions hotkey settings do not break the existing search hotkey.
7. The repo contains a product-appropriate SVG source asset for the app icon.

## Files Likely Affected

- `ShortcutLauncher/Data/AppSettings.swift`
- `ShortcutLauncher/Data/AppSettingsStore.swift`
- `ShortcutLauncher/App/AppEnvironment.swift`
- `ShortcutLauncher/App/HotkeyManager.swift`
- `ShortcutLauncher/App/MenuBarController.swift`
- `ShortcutLauncher/App/SearchPanelController.swift` or a new sibling controller
- `ShortcutLauncher/Features/...` for quick-actions UI
- `ShortcutLauncherTests/AppSettingsStoreTests.swift`
- `ShortcutLauncherTests/HotkeyManagerTests.swift`
- `ShortcutLauncherTests/MenuBarControllerTests.swift`
- new tests for quick-actions view model / panel behavior
- `ShortcutLauncher/Resources/...` for SVG icon source
