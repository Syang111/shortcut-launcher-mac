# Shortcut Launcher Agent Map

## Mission / MVP

Build and maintain a native macOS shortcut lookup app that opens search with `Control + Space` by default, exposes a fallback `Quick Actions` panel with `Control + Option + Space`, seeds a user shortcut file from bundled data on first run, then searches only the user file at runtime. MVP is query-and-read only: no in-app editing, no result execution on `Return`, no foreground-app-aware ranking yet.

## Codebase Map

- `ShortcutLauncher/App`: app shell, menu bar item, global hotkey, floating panel, startup wiring in `AppEnvironment`.
- `ShortcutLauncher/Data`: first-run seeding from bundled JSON, runtime user JSON loading, validation, diagnostics, reload coordination, file watching.
- `ShortcutLauncher/Search`: normalization, alias expansion, scoring, in-memory index, search fixtures.
- `ShortcutLauncher/Features`: SwiftUI search UI, result rows, empty state, diagnostics view.
- `ShortcutLauncherTests`: XCTest coverage for normalization, key chord parsing, repository merge/validation, scoring/index ranking, reload/view-model behavior.
- `docs`: canonical design + implementation docs under `docs/superpowers/specs` and `docs/superpowers/plans`.

## Constraints

- Use TDD for behavior changes: add or update XCTest coverage before implementation changes.
- Verify with real commands before claiming work is done.
- Commit in small slices only after the relevant tests pass.
- Use `apply_patch` for file edits.
- Do not revert or overwrite unrelated user/concurrent changes.
- Do not depend on `README.md` for agent-critical context; this file plus the canonical docs below are the agent entry points.

## Collaboration Preferences

- Address the user as `shiyang` at the start of direct replies.
- If you delegate future work to another agent, use `gpt-5.4`.

## Testing / Verification Entry Points

- Generate project if needed: `xcodegen generate`
- Full test suite: `xcodebuild test -project ShortcutLauncher.xcodeproj -scheme ShortcutLauncher -destination 'platform=macOS'`
- App build: `xcodebuild -project ShortcutLauncher.xcodeproj -scheme ShortcutLauncher -configuration Debug -destination 'platform=macOS' build`
- Fast targeted suites live in `ShortcutLauncherTests`, especially `ShortcutRepositoryTests`, `SearchIndexTests`, `SearchScorerTests`, and `SearchViewModelTests`.

## Manual Acceptance Entry Points

- Launch app, then verify `Control + Space` toggles the floating panel and `Esc` dismisses it.
- Verify `Control + Option + Space` opens the fallback `Quick Actions` panel and arrow keys / `Return` / `Esc` work there.
- Query flow: non-empty query auto-selects first result; empty query shows no results; arrow keys do nothing with no results.
- Menu bar fallback: `Open Search`, `Open User Shortcuts`, `Open Settings File`, `Diagnostics`, `Quit`.
- Hotkey settings: edit `~/Library/Application Support/shortcut-launcher/settings.json` and confirm valid `toggleHotkey` / `quickActionsHotkey` changes reload immediately; invalid values preserve the previous working hotkey.
- User shortcut flow: edit `~/Library/Application Support/shortcut-launcher/shortcuts.user.json` and confirm runtime search reflects only that file, keeps last valid data on invalid JSON, removes seeded records when you delete them from the file, and recreates a seeded file when the whole file is deleted.

## Canonical Docs

- `docs/superpowers/specs/`
- `docs/superpowers/plans/`
- `project.yml`

## Current Caveats

- Built-in data is only a first-run seed source: `ShortcutLauncher/Resources/shortcuts.builtin.json` populates the initial `shortcuts.user.json`, then runtime search uses only the user file.
- Existing user files are preserved as-is across upgrades; new builtin shortcuts are not backfilled automatically.
- Search is fully in-memory and currently context-free: no foreground-app prioritization in MVP.
- Panel dismissal resets query/results/selection each time; `Return` is intentionally a no-op.
- `Quick Actions` should expose the same operational entry points as the menu bar so users can still reach settings/user files when the menu bar icon is hidden.
- Hotkey failure should still leave the app usable through the menu bar or `Quick Actions` fallback, with diagnostics recorded.
