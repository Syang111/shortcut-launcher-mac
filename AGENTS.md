# Shortcut Launcher Agent Map

## Mission / MVP

Build and maintain a native macOS shortcut lookup app that opens with `Control + Space` by default, searches a bundled shortcut catalog plus user overrides, and shows a fast read-only result list. MVP is query-and-read only: no in-app editing, no `Return` action, no foreground-app-aware ranking yet.

## Codebase Map

- `ShortcutLauncher/App`: app shell, menu bar item, global hotkey, floating panel, startup wiring in `AppEnvironment`.
- `ShortcutLauncher/Data`: bundled + user JSON loading, validation, diagnostics, reload coordination, file watching.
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
- Query flow: non-empty query auto-selects first result; empty query shows no results; arrow keys do nothing with no results.
- Menu bar fallback: `Open Search`, `Open User Shortcuts`, `Open Settings File`, `Diagnostics`, `Quit`.
- Hotkey settings: edit `~/Library/Application Support/com.shiyang.shortcut-launcher/settings.json` and confirm valid hotkey changes reload immediately; invalid values preserve the previous working hotkey.
- User override flow: edit `~/Library/Application Support/com.shiyang.shortcut-launcher/shortcuts.user.json` and confirm reload keeps last valid data on invalid JSON, reverts to builtin when the file is deleted.

## Canonical Docs

- `docs/superpowers/specs/2026-03-22-mac-shortcut-launcher-design.md`
- `docs/superpowers/plans/2026-03-22-mac-shortcut-launcher.md`
- `docs/superpowers/specs/2026-03-23-hotkey-settings-and-panel-polish-design.md`
- `docs/superpowers/plans/2026-03-23-hotkey-settings-and-panel-polish.md`
- `project.yml`

## Current Caveats

- Built-in runtime data is intentionally tiny right now: `ShortcutLauncher/Resources/shortcuts.builtin.json` currently ships only a minimal starter record set, so search breadth is not representative yet.
- User overrides are operationally important because they replace builtin records by `id` or append new ones; they are not partial merges.
- Search is fully in-memory and currently context-free: no foreground-app prioritization in MVP.
- Panel dismissal resets query/results/selection each time; `Return` is intentionally a no-op.
- Hotkey failure should still leave the app usable through the menu bar fallback, with diagnostics recorded.
