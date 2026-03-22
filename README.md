# ShortcutLauncher

Native macOS shortcut lookup app.

## Development

- Generate the project with `xcodegen generate`
- Build with `xcodebuild -project ShortcutLauncher.xcodeproj -scheme ShortcutLauncher -configuration Debug -destination 'platform=macOS' build`
- Test with `xcodebuild test -project ShortcutLauncher.xcodeproj -scheme ShortcutLauncher -destination 'platform=macOS' -derivedDataPath /tmp/shortcutlauncher-derived`
- User overrides live at `~/Library/Application Support/com.shiyang.shortcut-launcher/shortcuts.user.json`

## Verification

- Launch the app and confirm the menu bar item appears
- Press `Option + Space` to show and hide the panel
- Try queries such as `copy`, `⌘c`, `jie tu`, and `safari close tab`
- Confirm `Esc`, click-outside, and resign-key dismiss the panel
- Edit the user override file and confirm valid reloads preserve the current query and selection
- Save invalid JSON and confirm the previous valid index keeps serving results
