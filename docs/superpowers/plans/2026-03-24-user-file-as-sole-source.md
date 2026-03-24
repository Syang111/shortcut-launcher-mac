# User File As Sole Source Implementation Plan

> **For agentic workers:** REQUIRED: Use superpowers:subagent-driven-development (if subagents available) or superpowers:executing-plans to implement this plan. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Make `shortcuts.user.json` the sole runtime shortcut source while keeping builtin JSON only for first-run seeding.

**Architecture:** Keep first-run file creation in the repository, but stop merging builtin records during normal loads. Reload behavior continues to rely on the user file and last-valid in-memory fallback when user JSON becomes invalid.

**Tech Stack:** Swift, SwiftUI, XCTest, Xcodebuild

---

## Chunk 1: Repository Source Semantics

### Task 1: Add failing repository coverage for sole-source loading

**Files:**
- Modify: `ShortcutLauncherTests/ShortcutRepositoryTests.swift`
- Modify: `ShortcutLauncher/Data/ShortcutRepository.swift`

- [ ] **Step 1: Write failing tests**

Add tests for:
- runtime load uses user file only when it exists
- deleting a seeded builtin-derived record from user JSON removes it from runtime records
- missing user file recreates seeded contents from builtin data

- [ ] **Step 2: Run targeted tests to verify failure**

Run: `xcodebuild test -project ShortcutLauncher.xcodeproj -scheme ShortcutLauncher -destination 'platform=macOS' -only-testing:ShortcutLauncherTests/ShortcutRepositoryTests`
Expected: new tests fail because runtime still merges builtin records.

- [ ] **Step 3: Write minimal repository implementation**

Change repository load/reload flow so:
- ensure user file exists when needed
- runtime records decode from user file only
- builtin JSON is used only by `ensureUserOverrideFileExists()`

- [ ] **Step 4: Run targeted tests to verify pass**

Run: `xcodebuild test -project ShortcutLauncher.xcodeproj -scheme ShortcutLauncher -destination 'platform=macOS' -only-testing:ShortcutLauncherTests/ShortcutRepositoryTests`
Expected: pass.

- [ ] **Step 5: Commit**

```bash
git add ShortcutLauncher/Data/ShortcutRepository.swift ShortcutLauncherTests/ShortcutRepositoryTests.swift
git commit -m "refactor: load shortcuts from user file only"
```

## Chunk 2: Reload And Search Acceptance

### Task 2: Add failing reload/search tests for deletion semantics

**Files:**
- Modify: `ShortcutLauncherTests/SearchViewModelTests.swift`
- Modify: `ShortcutLauncher/Data/ShortcutRepository.swift`

- [ ] **Step 1: Write failing tests**

Add tests for:
- seeded shortcut disappears from search after user removes it from file
- existing user file is preserved without builtin backfill
- deleting whole user file recreates seeded content on next reload path

- [ ] **Step 2: Run targeted tests to verify failure**

Run: `xcodebuild test -project ShortcutLauncher.xcodeproj -scheme ShortcutLauncher -destination 'platform=macOS' -only-testing:ShortcutLauncherTests/SearchViewModelTests`
Expected: new tests fail under old merge semantics.

- [ ] **Step 3: Implement minimal reload-path fixes**

Ensure reload coordinator and repository cooperate with the sole-source model without regressing invalid-JSON fallback.

- [ ] **Step 4: Run targeted tests to verify pass**

Run: `xcodebuild test -project ShortcutLauncher.xcodeproj -scheme ShortcutLauncher -destination 'platform=macOS' -only-testing:ShortcutLauncherTests/SearchViewModelTests`
Expected: pass.

- [ ] **Step 5: Commit**

```bash
git add ShortcutLauncherTests/SearchViewModelTests.swift ShortcutLauncher/Data/ShortcutRepository.swift
git commit -m "test: cover sole-source reload behavior"
```

## Chunk 3: First-Open And Menu Acceptance

### Task 3: Verify first-open file creation/open behavior still holds

**Files:**
- Modify: `ShortcutLauncherTests/AppSettingsStoreTests.swift`
- Modify: `ShortcutLauncherTests/HotkeyManagerTests.swift`
- Modify: `ShortcutLauncher/App/AppEnvironment.swift`

- [ ] **Step 1: Add or adjust failing tests**

Cover:
- first open seeds the user file from builtin JSON
- menu open still creates then opens the file

- [ ] **Step 2: Run targeted tests to verify failure if behavior regressed**

Run: `xcodebuild test -project ShortcutLauncher.xcodeproj -scheme ShortcutLauncher -destination 'platform=macOS' -only-testing:ShortcutLauncherTests/AppSettingsStoreTests -only-testing:ShortcutLauncherTests/HotkeyManagerTests`
Expected: fail only if first-open semantics need adjustment.

- [ ] **Step 3: Make minimal implementation changes**

Preserve existing open-with-retry behavior while aligning with sole-source repository semantics.

- [ ] **Step 4: Run targeted tests to verify pass**

Run: `xcodebuild test -project ShortcutLauncher.xcodeproj -scheme ShortcutLauncher -destination 'platform=macOS' -only-testing:ShortcutLauncherTests/AppSettingsStoreTests -only-testing:ShortcutLauncherTests/HotkeyManagerTests`
Expected: pass.

- [ ] **Step 5: Commit**

```bash
git add ShortcutLauncher/App/AppEnvironment.swift ShortcutLauncherTests/AppSettingsStoreTests.swift ShortcutLauncherTests/HotkeyManagerTests.swift
git commit -m "fix: preserve first-open user file creation flow"
```

## Chunk 4: Full Verification And Docs

### Task 4: Verify end-to-end behavior and refresh agent docs if needed

**Files:**
- Modify: `AGENTS.md`
- Modify: `README.md`

- [ ] **Step 1: Update concise docs**

Reflect the new runtime rule: user file is the sole source after first seed.

- [ ] **Step 2: Run full verification**

Run: `xcodebuild test -project ShortcutLauncher.xcodeproj -scheme ShortcutLauncher -destination 'platform=macOS'`
Expected: full suite passes.

- [ ] **Step 3: Manual acceptance spot-check**

Verify:
- first run seeds file
- deleting one shortcut removes it from search
- deleting whole file recreates seed on next open/load

- [ ] **Step 4: Commit**

```bash
git add AGENTS.md README.md
git commit -m "docs: describe user file sole-source behavior"
```
