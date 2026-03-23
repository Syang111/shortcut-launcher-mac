# Hotkey Settings And Panel Polish Design

Date: 2026-03-23
Status: Draft for spec review

## Summary

This refinement pass covers two user-visible gaps only:

- remove the remaining gray corner artifacts so the floating search panel reads as one clean Spotlight-like surface
- add editable app-level hotkey settings with a default toggle shortcut of `Control+Space`, plus menu-bar entries that open both the user shortcut data file and the app settings file

This pass does not change search ranking, result execution, or the structure of shortcut records.

## Goals

- eliminate the residual gray corner artifacts around the search panel surface
- keep the existing Spotlight-like visual direction while making the outer panel look clean at the edges
- move the default global toggle hotkey from `Option+Space` to `Control+Space`
- let the user edit the toggle hotkey through a plain JSON settings file
- make hotkey changes apply automatically after the settings file changes whenever registration succeeds
- expose menu-bar actions for opening the user shortcut data file and the app settings file

## Non-Goals

- no in-app hotkey editor UI in this pass
- no changes to shortcut search data format beyond opening the existing user file
- no changes to search scoring, indexing, or result-row ranking
- no attempt to support arbitrarily complex macOS shortcut grammars beyond the existing key-chord model

## Product Decisions

### File Split

Shortcut data and app settings remain separate:

- user shortcut data file:
  `~/Library/Application Support/com.shiyang.shortcut-launcher/shortcuts.user.json`
- app settings file:
  `~/Library/Application Support/com.shiyang.shortcut-launcher/settings.json`

`shortcuts.user.json` remains responsible only for shortcut records.

`settings.json` owns app-level behavior such as the toggle hotkey.

### Settings Shape

The initial settings file format is:

```json
{
  "toggleHotkey": "Control+Space"
}
```

This keeps the file hand-editable and leaves room for future app settings.

### Menu Bar Entries

The status-item menu should contain:

1. `Open Search`
2. `Open User Shortcuts`
3. `Open Settings File`
4. `Diagnostics`
5. `Quit`

If either file does not yet exist, the app should create its parent directory and create a default file before opening it.

Default file contents:

- `shortcuts.user.json`: `[]`
- `settings.json`: `{"toggleHotkey":"Control+Space"}`

### Hotkey Behavior

Default behavior:

- if no settings file exists, use `Control+Space`
- if the settings file is invalid or the configured hotkey cannot be registered, keep the last valid registered hotkey
- if there is no previous valid hotkey, attempt to register `Control+Space`
- if `Control+Space` also cannot be registered, leave the app without a global hotkey for that session, keep the menu-bar fallback usable, and record diagnostics that include the attempted hotkey string

Runtime reload behavior:

- watch `settings.json` for changes using the same file-watching style already used for user shortcut overrides
- on change, reload settings, validate the configured hotkey, and attempt to re-register the global hotkey
- when re-registration succeeds, the new hotkey becomes active immediately without requiring app restart
- when validation or registration fails, the app records diagnostics and preserves the previous working hotkey

### Panel Edge Polish

The remaining gray corner artifacts must be treated as a window/panel rendering issue, not as a search-view feature issue.

Allowed implementation area:

- `SearchPanelController`
- `SearchView`
- closely related presentation constants if needed

The fix should preserve:

- current collapsed-then-expanded Spotlight behavior
- current search, selection, and dismiss semantics
- current dragged-position preservation behavior within the visible session
- a single continuous rounded outer surface in both compact and expanded states, with no detached gray corner chips visible outside the intended rounded silhouette

## Architecture

### Settings Layer

Add a lightweight settings component that owns:

- canonical settings file URL
- default-file creation
- JSON decode/validation
- fallback-to-default or fallback-to-last-valid behavior

This component should be separate from shortcut-record loading because the two files have different schemas and error handling semantics.

### Hotkey Registration Boundary

`HotkeyManager` should stop hardcoding `Option+Space` and instead register a parsed key chord provided by the settings layer.

The hotkey subsystem should support:

- initial registration from loaded settings
- replacement of the currently registered hotkey when settings change
- diagnostic messages that include the attempted hotkey string when registration fails
- replacement logic that does not discard the current working hotkey until the next valid registration target has been determined

### File Watching

Reuse the existing watcher pattern already used for `shortcuts.user.json`.

The app environment should own two independent reload paths:

- shortcut data reload path
- settings / hotkey reload path

These paths should fail independently so a bad settings file does not block shortcut data reloads, and vice versa.

## Error Handling

- invalid JSON in `settings.json` should not crash the app
- an invalid `toggleHotkey` string should not unregister the current working hotkey
- hotkey registration failure should surface through `Diagnostics`
- opening either file from the menu bar should create missing directories/files before opening the JSON file in the user's default editor

## Acceptance Criteria

### Automated

- tests cover the canonical settings file path and default file contents
- tests cover parsing and validating `toggleHotkey`
- tests cover fallback to `Control+Space` when settings are missing
- tests cover the no-working-hotkey startup path where both the configured hotkey and fallback `Control+Space` fail registration
- tests cover keeping the last valid hotkey when settings become invalid
- tests cover registration-failure diagnostics including the attempted hotkey string
- tests cover settings reload and shortcut-data reload as independent failure domains
- tests cover menu-bar actions for opening the user shortcut file and settings file
- tests cover that the old default `Option+Space` is no longer the configured fallback default
- tests cover the panel-edge polish regression boundary through deterministic panel or presentation assertions rather than subjective screenshots

### Manual

- the menu bar shows `Open User Shortcuts` and `Open Settings File`
- clicking either menu item opens the corresponding JSON file in the default editor, creating it first if necessary
- with no settings file present, `Control+Space` opens the panel
- with no settings file present, `Option+Space` no longer acts as the default toggle hotkey
- after editing `settings.json` to a valid new chord, the new chord works without restarting the app
- if the user writes an invalid hotkey string, the previously working hotkey still works
- if the configured hotkey and fallback `Control+Space` are both unavailable, the menu bar remains usable and diagnostics records the attempted hotkey strings
- breaking `settings.json` does not stop shortcut data reloads, and breaking `shortcuts.user.json` does not stop a valid hotkey update from taking effect
- diagnostics records invalid settings or hotkey registration failures
- in both the compact empty-query state and the expanded results state, the rounded panel outline no longer shows detached gray corner blocks outside the intended rounded silhouette

## Implementation Boundaries

Primary files expected to change:

- `ShortcutLauncher/App/AppEnvironment.swift`
- `ShortcutLauncher/App/HotkeyManager.swift`
- `ShortcutLauncher/App/MenuBarController.swift`
- new settings-specific file(s) under `ShortcutLauncher/App` or `ShortcutLauncher/Data`
- `ShortcutLauncher/App/SearchPanelController.swift`
- `ShortcutLauncher/Features/Search/SearchView.swift`
- `ShortcutLauncherTests/*` for hotkey, menu, and panel regression coverage

Do not:

- merge settings into `shortcuts.user.json`
- add a Preferences window in this pass
- change search result behavior while fixing panel corners
