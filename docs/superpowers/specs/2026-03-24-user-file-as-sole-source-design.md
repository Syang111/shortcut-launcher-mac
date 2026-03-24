# User File As Sole Source Design

**Goal**

Make `shortcuts.user.json` the only runtime shortcut data source. Builtin data remains only as a first-run seed when the user file does not exist.

**Why**

The current builtin-plus-override model does not support intuitive deletion. If a user removes a default shortcut from their file, that shortcut still appears because it falls back to builtin data. The product direction is now simpler: users own their shortcut catalog entirely after first seed.

## Rules

1. If `~/Library/Application Support/shortcut-launcher/shortcuts.user.json` does not exist, the app creates it from the bundled builtin dataset.
2. Runtime search loads only `shortcuts.user.json`.
3. Builtin data is not merged at runtime after the file exists.
4. Opening the user shortcuts file from the menu also respects rule 1: create first, then open.
5. Existing users with an existing `shortcuts.user.json` keep their current file unchanged. No automatic backfill, merge, or overwrite happens.

## Data Model Impact

- `ShortcutRepository.load()` and `reloadKeepingLastValid()` should decode only the user file payload for runtime records.
- Builtin JSON is still needed for first-run file creation.
- Validation rules for user records stay the same.
- Invalid user JSON still keeps the last valid in-memory index during reload.

## UX Impact

- Deleting a seeded default shortcut from `shortcuts.user.json` removes it from search results.
- Search results now always reflect exactly what is in the user file.
- App upgrades do not automatically inject newly shipped builtin shortcuts into existing user files.

## Acceptance Criteria

1. First launch with no user file creates `shortcuts.user.json` from builtin data, and search returns seeded shortcuts from that file.
2. After the user file exists, removing a seeded shortcut from the file removes it from search results after reload.
3. Existing users with a pre-existing user file do not get builtin records re-added.
4. Deleting the entire user file causes the app to recreate it from builtin data on the next load/open path.
5. Menu action `Open User Shortcuts` never shows a missing-file error on first use.

## Files Likely Affected

- `ShortcutLauncher/Data/ShortcutRepository.swift`
- `ShortcutLauncher/Data/UserOverrideWatcher.swift`
- `ShortcutLauncher/App/AppEnvironment.swift`
- `ShortcutLauncherTests/ShortcutRepositoryTests.swift`
- `ShortcutLauncherTests/SearchViewModelTests.swift`
- `ShortcutLauncherTests/AppSettingsStoreTests.swift`
