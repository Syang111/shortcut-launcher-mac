# Quick Actions And App Icon Implementation Plan

> **For agentic workers:** REQUIRED: Use superpowers:subagent-driven-development (if subagents available) or superpowers:executing-plans to implement this plan. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Add a keyboard-opened quick-actions panel that exposes menu actions without relying on the menu bar icon, and add an SVG source asset for the app icon.

**Architecture:** Keep the current search panel unchanged and add a second, smaller floating panel for operational actions. Extend app settings with a second hotkey, wire it through the existing hotkey registration flow, and reuse `AppEnvironment` as the single owner of file-opening and diagnostics actions.

**Tech Stack:** Swift, AppKit, SwiftUI, XCTest, Xcodebuild, SVG

---

## Chunk 1: Settings And Hotkey Model

### Task 1: Add quick-actions hotkey settings coverage and implementation

**Files:**
- Modify: `ShortcutLauncher/Data/AppSettings.swift`
- Modify: `ShortcutLauncher/Data/AppSettingsStore.swift`
- Modify: `ShortcutLauncherTests/AppSettingsStoreTests.swift`
- Modify: `ShortcutLauncherTests/HotkeyManagerTests.swift`

- [ ] **Step 1: Write failing tests**

Cover:
- default `quickActionsHotkey`
- valid parsing/validation
- invalid values preserving the previous working quick-actions hotkey

- [ ] **Step 2: Run targeted tests to verify failure**

Run: `xcodebuild test -project ShortcutLauncher.xcodeproj -scheme ShortcutLauncher -destination 'platform=macOS' -only-testing:ShortcutLauncherTests/AppSettingsStoreTests -only-testing:ShortcutLauncherTests/HotkeyManagerTests`
Expected: fail because the settings model has no second hotkey yet.

- [ ] **Step 3: Implement minimal settings support**

Add `quickActionsHotkey` to app settings and validation logic without changing the existing search hotkey semantics.

- [ ] **Step 4: Run targeted tests to verify pass**

Run the same command as step 2.
Expected: pass.

- [ ] **Step 5: Commit**

```bash
git add ShortcutLauncher/Data/AppSettings.swift ShortcutLauncher/Data/AppSettingsStore.swift ShortcutLauncherTests/AppSettingsStoreTests.swift ShortcutLauncherTests/HotkeyManagerTests.swift
git commit -m "feat: add quick actions hotkey setting"
```

## Chunk 2: Quick Actions Panel Behavior

### Task 2: Add panel/view-model behavior with TDD

**Files:**
- Create: `ShortcutLauncher/Features/QuickActions/QuickActionsViewModel.swift`
- Create: `ShortcutLauncher/Features/QuickActions/QuickActionsView.swift`
- Create: `ShortcutLauncher/App/QuickActionsPanelController.swift`
- Create: `ShortcutLauncherTests/QuickActionsViewModelTests.swift`

- [ ] **Step 1: Write failing tests**

Cover:
- default selection behavior
- `↑` / `↓` navigation
- `Return` executes selected action
- `Esc` dismisses

- [ ] **Step 2: Run targeted tests to verify failure**

Run: `xcodebuild test -project ShortcutLauncher.xcodeproj -scheme ShortcutLauncher -destination 'platform=macOS' -only-testing:ShortcutLauncherTests/QuickActionsViewModelTests`
Expected: fail because the feature does not exist.

- [ ] **Step 3: Implement minimal quick-actions UI**

Build the fixed action list and keyboard interaction model.

- [ ] **Step 4: Run targeted tests to verify pass**

Run the same command as step 2.
Expected: pass.

- [ ] **Step 5: Commit**

```bash
git add ShortcutLauncher/Features/QuickActions ShortcutLauncher/App/QuickActionsPanelController.swift ShortcutLauncherTests/QuickActionsViewModelTests.swift
git commit -m "feat: add quick actions panel"
```

## Chunk 3: Environment Wiring And Fallback Actions

### Task 3: Wire the second hotkey and action execution path

**Files:**
- Modify: `ShortcutLauncher/App/AppEnvironment.swift`
- Modify: `ShortcutLauncher/App/HotkeyManager.swift`
- Modify: `ShortcutLauncher/App/MenuBarController.swift`
- Modify: `ShortcutLauncherTests/HotkeyManagerTests.swift`
- Modify: `ShortcutLauncherTests/MenuBarControllerTests.swift`

- [ ] **Step 1: Add failing tests**

Cover:
- quick-actions hotkey registration
- invalid quick-actions settings not breaking main search hotkey
- quick-actions actions call the same handlers as menu actions

- [ ] **Step 2: Run targeted tests to verify failure**

Run: `xcodebuild test -project ShortcutLauncher.xcodeproj -scheme ShortcutLauncher -destination 'platform=macOS' -only-testing:ShortcutLauncherTests/HotkeyManagerTests -only-testing:ShortcutLauncherTests/MenuBarControllerTests`
Expected: fail before wiring exists.

- [ ] **Step 3: Implement minimal environment wiring**

Register the second hotkey, present the quick-actions panel, and reuse existing app actions.

- [ ] **Step 4: Run targeted tests to verify pass**

Run the same command as step 2.
Expected: pass.

- [ ] **Step 5: Commit**

```bash
git add ShortcutLauncher/App/AppEnvironment.swift ShortcutLauncher/App/HotkeyManager.swift ShortcutLauncher/App/MenuBarController.swift ShortcutLauncherTests/HotkeyManagerTests.swift ShortcutLauncherTests/MenuBarControllerTests.swift
git commit -m "feat: wire quick actions fallback entry"
```

## Chunk 4: App Icon Source And User Docs

### Task 4: Add SVG source asset and refresh user-facing docs

**Files:**
- Create: `ShortcutLauncher/Resources/AppIconSource/shortcut-launcher-icon.svg`
- Modify: `README.md`
- Modify: `AGENTS.md`

- [ ] **Step 1: Add the SVG source asset**

Create a product-appropriate icon source matching the spotlight/light-beam + shortcut glyph direction.

- [ ] **Step 2: Update user-facing docs**

Document:
- quick-actions hotkey
- why it exists
- how users can open settings/user shortcuts if the menu bar icon is hidden

- [ ] **Step 3: Run verification**

Run: `xcodebuild test -project ShortcutLauncher.xcodeproj -scheme ShortcutLauncher -destination 'platform=macOS'`
Expected: full suite passes.

- [ ] **Step 4: Commit**

```bash
git add ShortcutLauncher/Resources/AppIconSource/shortcut-launcher-icon.svg README.md AGENTS.md
git commit -m "docs: add quick actions usage and icon source"
```
