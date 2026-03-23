# Spotlight Runtime Acceptance Fixes Implementation Plan

> **For agentic workers:** REQUIRED: Use superpowers:subagent-driven-development (if subagents available) or superpowers:executing-plans to implement this plan. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Fix the runtime issues found during manual acceptance by making arrow-key navigation work from the focused search field, collapsing the initial panel to a compact Spotlight-like shell, and removing the top chrome artifact while keeping single-result visibility correct.

**Architecture:** Keep the search model and ranking unchanged. Treat keyboard navigation as an AppKit first-responder routing problem, move panel sizing to an explicit collapsed/expanded presentation model, and remove titlebar-dependent chrome so the search surface renders as one clean Spotlight-like panel.

**Tech Stack:** SwiftUI, AppKit, XCTest, xcodebuild

---

## File Map

- `ShortcutLauncher/Features/Search/SearchQueryTextField.swift`
  Own AppKit command routing from the active text editor to search commands.
- `ShortcutLauncher/Features/Search/SearchView.swift`
  Own collapsed vs expanded layout, results appearance timing, and scrolling behavior.
- `ShortcutLauncher/Features/Search/SearchViewPresentation.swift`
  Own panel geometry constants and results viewport sizing rules, including the 6-row cap.
- `ShortcutLauncher/App/SearchPanelController.swift`
  Own panel style mask, titlebar/chrome removal, centering, and outer window size updates.
- `ShortcutLauncher/Features/Search/SearchResultRowView.swift`
  Preserve the refined row hierarchy while adapting to the new bounded viewport.
- `ShortcutLauncherTests/SearchViewModelTests.swift`
  Add regression coverage for focused-field command routing and the new compact/expanded sizing contract.
- `docs/superpowers/specs/2026-03-23-spotlight-search-panel-refinement-design.md`
  Source-of-truth spec updated with runtime acceptance feedback.

## Chunk 1: Fix Keyboard Navigation At The Focused Search Field

### Task 1: Capture up/down at the real AppKit command boundary

**Files:**
- Modify: `ShortcutLauncher/Features/Search/SearchQueryTextField.swift`
- Modify: `ShortcutLauncherTests/SearchViewModelTests.swift`

- [ ] **Step 1: Write the failing command-routing tests**

Add tests that prove:
- `moveUp:` maps to selection-up
- `moveDown:` maps to selection-down
- `moveLeft:` and `moveRight:` do not map to search commands
- `insertNewline:` and `cancelOperation:` still map to submit and dismiss

- [ ] **Step 2: Run the targeted tests to verify RED**

Run: `xcodebuild test -project ShortcutLauncher.xcodeproj -scheme ShortcutLauncher -destination 'platform=macOS' -only-testing:ShortcutLauncherTests/SearchTextFieldCommandTests`
Expected: fail because the current text-field wrapper is not yet proven to route commands from the focused field editor correctly.

- [ ] **Step 3: Implement the minimal AppKit routing fix**

Adjust the search field wrapper so command interception happens at the active text-editor / field-editor boundary rather than relying only on outer SwiftUI command handlers.

- [ ] **Step 4: Run the targeted tests to verify GREEN**

Run: `xcodebuild test -project ShortcutLauncher.xcodeproj -scheme ShortcutLauncher -destination 'platform=macOS' -only-testing:ShortcutLauncherTests/SearchTextFieldCommandTests -only-testing:ShortcutLauncherTests/SearchViewModelTests`
Expected: pass, with no regression to selection movement tests.

- [ ] **Step 5: Commit the keyboard fix**

```bash
git add ShortcutLauncher/Features/Search/SearchQueryTextField.swift ShortcutLauncherTests/SearchViewModelTests.swift
git commit -m "fix: route search panel arrow keys from focused field"
```

## Chunk 2: Change The Panel To Compact-Then-Expand Spotlight Behavior

### Task 2: Implement collapsed initial shell and bounded results viewport

**Files:**
- Modify: `ShortcutLauncher/Features/Search/SearchView.swift`
- Modify: `ShortcutLauncher/Features/Search/SearchViewPresentation.swift`
- Optional Modify: `ShortcutLauncher/Features/Search/EmptyStateView.swift`
- Modify: `ShortcutLauncherTests/SearchViewModelTests.swift`

- [ ] **Step 1: Write the failing sizing and visibility tests**

Add tests that prove:
- empty query uses the compact shell sizing contract
- one visible selected result expands enough to fully show one row
- multiple visible results cap the viewport at 6 rows
- list height remains stable once result count exceeds 6

- [ ] **Step 2: Run the targeted tests to verify RED**

Run: `xcodebuild test -project ShortcutLauncher.xcodeproj -scheme ShortcutLauncher -destination 'platform=macOS' -only-testing:ShortcutLauncherTests/SearchViewPresentationTests`
Expected: fail because the current presentation helper still assumes the always-expanded panel and 8-row cap.

- [ ] **Step 3: Implement the presentation helper changes**

Update `SearchViewPresentation` so it owns:
- collapsed shell height
- expanded panel height rules
- `maximumVisibleResults = 6`
- single-result minimum height contract

- [ ] **Step 4: Implement the SwiftUI layout changes**

Update `SearchView` so:
- empty query shows only the search shell
- results region appears only after typing
- one result remains fully visible
- 6 rows are visible before scrolling

- [ ] **Step 5: Run the targeted tests to verify GREEN**

Run: `xcodebuild test -project ShortcutLauncher.xcodeproj -scheme ShortcutLauncher -destination 'platform=macOS' -only-testing:ShortcutLauncherTests/SearchViewPresentationTests -only-testing:ShortcutLauncherTests/SearchViewModelTests`
Expected: pass with the new compact/expanded contract.

- [ ] **Step 6: Commit the layout change**

```bash
git add ShortcutLauncher/Features/Search/SearchView.swift ShortcutLauncher/Features/Search/SearchViewPresentation.swift ShortcutLauncher/Features/Search/EmptyStateView.swift ShortcutLauncherTests/SearchViewModelTests.swift
git commit -m "feat: collapse spotlight panel until search results appear"
```

## Chunk 3: Remove The Top Chrome Artifact And Re-Verify Runtime Acceptance

### Task 3: Replace titlebar-dependent chrome with a clean Spotlight-like surface

**Files:**
- Modify: `ShortcutLauncher/App/SearchPanelController.swift`
- Modify: `ShortcutLauncher/Features/Search/SearchView.swift`
- Modify: `ShortcutLauncher/Features/Search/SearchResultRowView.swift`

- [ ] **Step 1: Inspect the current panel style assumptions**

Confirm which `NSPanel` style-mask and titlebar settings are still producing the darker seam or top-edge artifact.

- [ ] **Step 2: Make the smallest panel-style change that removes the artifact**

Update the panel configuration so the visible rounded surface does not inherit a titlebar strip or extra top chrome while keeping:
- centering behavior
- `Esc` dismissal
- hotkey toggle semantics
- menu-bar open semantics

- [ ] **Step 3: Re-check row and divider alignment**

Adjust the shared surface styling only as needed so the compact and expanded states still read as one Spotlight-like object.

- [ ] **Step 4: Run build verification**

Run: `xcodebuild -project ShortcutLauncher.xcodeproj -scheme ShortcutLauncher -configuration Debug -destination 'platform=macOS' build`
Expected: `BUILD SUCCEEDED`

- [ ] **Step 5: Commit the panel chrome cleanup**

```bash
git add ShortcutLauncher/App/SearchPanelController.swift ShortcutLauncher/Features/Search/SearchView.swift ShortcutLauncher/Features/Search/SearchResultRowView.swift
git commit -m "fix: remove spotlight panel chrome artifact"
```

## Chunk 4: Final Verification Against The Updated Acceptance Criteria

### Task 4: Verify full test/build and perform manual runtime checks

**Files:**
- No planned code changes; verification only unless failures require fixes

- [ ] **Step 1: Run the full test suite**

Run: `xcodebuild test -project ShortcutLauncher.xcodeproj -scheme ShortcutLauncher -destination 'platform=macOS'`
Expected: all tests pass.

- [ ] **Step 2: Run the full app build**

Run: `xcodebuild -project ShortcutLauncher.xcodeproj -scheme ShortcutLauncher -configuration Debug -destination 'platform=macOS' build`
Expected: `BUILD SUCCEEDED`

- [ ] **Step 3: Manual acceptance**

Verify all of the following in the built app:
- opening the panel with an empty query shows only the compact search shell
- query `screen` shows multiple results and `up/down` change the selected row while the field remains focused
- `left/right` still move the cursor inside the query text
- query `selected area` shows one fully visible row with no clipping
- queries with more than 6 results show only 6 visible rows before scrolling
- there is no top gray seam or titlebar artifact
- the panel still centers correctly and dismisses with `Esc`

- [ ] **Step 4: Commit only if verification-required fixes were needed**

```bash
git add ShortcutLauncher/Features/Search/SearchQueryTextField.swift ShortcutLauncher/Features/Search/SearchView.swift ShortcutLauncher/Features/Search/SearchViewPresentation.swift ShortcutLauncher/Features/Search/SearchResultRowView.swift ShortcutLauncher/App/SearchPanelController.swift ShortcutLauncherTests/SearchViewModelTests.swift
git commit -m "fix: close spotlight runtime acceptance gaps"
```

Skip this step if verification passes without additional code changes.
