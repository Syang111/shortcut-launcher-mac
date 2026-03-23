# ShortcutLauncher

Native macOS shortcut lookup app.

## Current MVP

- Native macOS menu bar utility
- Toggle the search panel with `Control + Space` by default
- Search supports fuzzy keyword matching and shortcut-chord matching
- Result list is read-only in the current MVP
- `Return` is intentionally a no-op in the current MVP

## Quick Start

### 1. Generate And Open The Project

- Run `xcodegen generate`
- Open `ShortcutLauncher.xcodeproj` in Xcode

### 2. Launch The App

- In Xcode, choose the `ShortcutLauncher` scheme
- Select `My Mac` as the run destination
- Press Run

After launch:

- A menu bar item with the title `⌘` appears in the macOS menu bar
- You can open the search panel with `Control + Space` (or your configured hotkey)
- Or click the menu bar item and choose `Open Search`

## How To Use The App

### Search Panel

- Open the panel with `Control + Space` (default)
- Type a query such as `copy`, `cmd c`, or `⌘c`
- Use Up and Down to move selection
- Press `Esc` to dismiss
- Clicking outside the panel also dismisses it

### Menu Bar

- `Open Search`: shows or hides the panel
- `Open User Shortcuts`: opens `shortcuts.user.json` in Finder/default editor
- `Open Settings File`: opens `settings.json` in Finder/default editor
- `Diagnostics`: shows the latest diagnostics messages in an alert
- `Quit`: exits the app

## Important Note About Built-In Data

The current bundled dataset is intentionally minimal. Right now the app ships with one built-in record:

- `Finder` / `Copy` / `Command+C`

So if you launch the app immediately, the most reliable real queries are:

- `copy`
- `cmd c`
- `⌘c`

Queries such as `jie tu` or `safari close tab` are covered by tests and fixtures, but they are not yet bundled into the runtime JSON file.

## User Override File

User overrides live at:

- `~/Library/Application Support/com.shiyang.shortcut-launcher/shortcuts.user.json`

You can create that file manually to add more searchable shortcuts without rebuilding the app.

Example:

```json
[
  {
    "id": "finder.copy",
    "app": "Finder",
    "bundleID": "com.apple.finder",
    "action": "Copy",
    "shortcut": "Command+Shift+C",
    "tokens": ["copy item", "cmd shift c"]
  },
  {
    "id": "macos.screenshot.area",
    "app": "macOS",
    "bundleID": null,
    "action": "Capture Selected Area",
    "shortcut": "Shift+Command+4",
    "tokens": ["screenshot", "screen capture", "jie tu", "截图"]
  },
  {
    "id": "safari.close.tab",
    "app": "Safari",
    "bundleID": "com.apple.Safari",
    "action": "Close Tab",
    "shortcut": "Command+W",
    "tokens": ["close current tab", "close tab"]
  }
]
```

Behavior:

- Saving valid JSON triggers an automatic reload
- If your current query still matches, the query is preserved
- If the selected item still exists, selection is preserved
- If the file contains invalid JSON, the previous valid index keeps serving results

## App Settings File

App settings live at:

- `~/Library/Application Support/com.shiyang.shortcut-launcher/settings.json`

Example:

```json
{"toggleHotkey":"Control+Space"}
```

Behavior:

- Missing file falls back to `Control+Space`
- Valid changes hot-reload without restarting the app
- Invalid JSON or invalid hotkey keeps the previous working hotkey and records diagnostics

## Development

- Generate the project with `xcodegen generate`
- Build with `xcodebuild -project ShortcutLauncher.xcodeproj -scheme ShortcutLauncher -configuration Debug -destination 'platform=macOS' build`
- Test with `xcodebuild test -project ShortcutLauncher.xcodeproj -scheme ShortcutLauncher -destination 'platform=macOS' -derivedDataPath /tmp/shortcutlauncher-derived`

## Verification

### Automated

- Run `xcodebuild test -project ShortcutLauncher.xcodeproj -scheme ShortcutLauncher -destination 'platform=macOS' -derivedDataPath /tmp/shortcutlauncher-derived`

### GUI Manual Acceptance

1. Launch the app from Xcode and confirm the `⌘` menu bar item appears.
2. Press `Control + Space` and confirm the floating search panel appears in the center of the current display.
3. Type `copy` and confirm the `Finder / Copy / ⌘C` result appears.
4. Clear the query, then type `cmd c` and `⌘c` and confirm the same result is still found.
5. Use Up and Down arrow keys and confirm selection clamps instead of wrapping.
6. Press `Esc` and confirm the panel closes immediately.
7. Open the panel again and confirm it starts from a fresh empty query.
8. Click the menu bar item and use `Open Search`, `Open User Shortcuts`, `Open Settings File`, `Diagnostics`, and `Quit` once each.
9. Create the user override file shown above and save it.
10. Reopen the panel and search `jie tu` or `safari close tab`; confirm the new records now appear.
11. Keep a query open, edit the JSON with another valid change, save, and confirm query plus selection survive reload when possible.
12. Break the JSON deliberately, save it, and confirm the old valid results still work.
13. Edit `settings.json` to `{"toggleHotkey":"Option+Escape"}`, save, and confirm hotkey switches without restart.
14. Break `settings.json` with invalid JSON or invalid hotkey and confirm the previous working hotkey stays active.

### Current Gaps In Manual Acceptance

The following spec items still need a real manual pass on your machine:

- repeated `Control + Space` toggle feel and latency
- click-outside and resign-key dismissal behavior
- fullscreen-space behavior
- hotkey conflict behavior on your macOS setup
