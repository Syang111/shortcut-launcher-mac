# Spotlight Search Panel Refinement Implementation Plan

> **For agentic workers:** REQUIRED: Use superpowers:subagent-driven-development (if subagents available) or superpowers:executing-plans to implement this plan. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Refine the search panel to use the approved single-surface Spotlight-like presentation, fix arrow-key result switching, and prevent single-result clipping with automated regression coverage.

**Architecture:** Keep search/index behavior unchanged. Add regression tests first, extract deterministic presentation/layout helpers where needed, then update the search panel and result-row views to consume those helpers and tighter panel sizing rules.

**Tech Stack:** SwiftUI, AppKit, XCTest, xcodebuild

---

## Chunk 1: Behavior And Layout Safety

### Task 1: Add failing regression tests for selection movement and single-result sizing

**Files:**
- Modify: `ShortcutLauncherTests/SearchViewModelTests.swift`
- Create or Modify: `ShortcutLauncherTests/SearchViewPresentationTests.swift`
- Spec: `docs/superpowers/specs/2026-03-23-spotlight-search-panel-refinement-design.md`

- [ ] **Step 1: Write failing selection-state regression tests**

Add tests that explicitly cover the spec-required state transitions:
- default first-result selection for non-empty queries with results
- zero-result queries clear selection
- non-empty query changes that still return results reset selection to the first visible result
- multi-result queries move down and up across intermediate records
- selection clamps at the first row without wrapping
- selection clamps at the last row without wrapping
- one-result queries keep the same selected item when move commands fire
- multi-result to single-result transitions preserve a valid selected row for the sole visible result

- [ ] **Step 2: Run the targeted selection tests to verify RED**

Run: `xcodebuild test -project ShortcutLauncher.xcodeproj -scheme ShortcutLauncher -destination 'platform=macOS' -only-testing:ShortcutLauncherTests/SearchViewModelTests`
Expected: at least one new assertion fails because current tests do not yet prove the full required selection behavior set.

- [ ] **Step 3: Write failing UI-presentation and single-result visibility tests**

Add tests around a deterministic search-presentation/layout helper that assert:
- selected-row presentation changes when `selectedID` changes
- the minimum visible list height for one selected result is large enough to contain the selected-row layout without clipping

- [ ] **Step 4: Run the targeted presentation tests to verify RED**

Run: `xcodebuild test -project ShortcutLauncher.xcodeproj -scheme ShortcutLauncher -destination 'platform=macOS' -only-testing:ShortcutLauncherTests/SearchViewPresentationTests`
Expected: fail because the helper does not exist yet.

- [ ] **Step 5: Commit the red tests**

```bash
git add ShortcutLauncherTests/SearchViewModelTests.swift ShortcutLauncherTests/SearchViewPresentationTests.swift
git commit -m "test: add search panel refinement regressions"
```

### Task 2: Implement deterministic selection/presentation helpers to satisfy the tests

**Files:**
- Modify: `ShortcutLauncher/Features/Search/SearchViewModel.swift`
- Create: `ShortcutLauncher/Features/Search/SearchViewPresentation.swift`
- Modify: `ShortcutLauncherTests/SearchViewModelTests.swift`
- Modify: `ShortcutLauncherTests/SearchViewPresentationTests.swift`

- [ ] **Step 1: Implement the minimal selection-state fix**

Keep `SearchViewModel` responsible for query/result/selection state and explicitly verify or implement:
- first-result default selection for non-empty result sets
- zero-result selection clearing
- non-empty query change reset-to-first behavior
- bounded movement across multiple results
- one-result move-command no-op behavior
- multi-result to single-result transition behavior

If these cases already pass in `SearchViewModel`, do not force production edits there. In that case, keep the tests and move the fix to the UI synchronization/presentation layer only.

- [ ] **Step 2: Implement a required presentation/layout helper**

Create a small helper in the search feature that owns constants/logic for:
- selected row minimum height
- unselected row minimum height
- list viewport minimum height for one selected result
- row selection presentation mapping from `selectedID`

- [ ] **Step 3: Re-run the targeted tests to verify GREEN**

Run:
- `xcodebuild test -project ShortcutLauncher.xcodeproj -scheme ShortcutLauncher -destination 'platform=macOS' -only-testing:ShortcutLauncherTests/SearchViewModelTests`
- `xcodebuild test -project ShortcutLauncher.xcodeproj -scheme ShortcutLauncher -destination 'platform=macOS' -only-testing:ShortcutLauncherTests/SearchViewPresentationTests`

Expected: both suites pass.

- [ ] **Step 4: Refactor only if the tests stay green**

Keep responsibilities split:
- `SearchViewModel` for state transitions
- `SearchViewPresentation` for row/list sizing and selection presentation

- [ ] **Step 5: Commit the green behavior/layout helper**

```bash
git add ShortcutLauncher/Features/Search/SearchViewModel.swift ShortcutLauncher/Features/Search/SearchViewPresentation.swift ShortcutLauncherTests/SearchViewModelTests.swift ShortcutLauncherTests/SearchViewPresentationTests.swift
git commit -m "fix: stabilize search panel selection behavior"
```

## Chunk 2: UI Refinement And Final Verification

### Task 3: Apply the approved panel and row styling using the deterministic helpers

**Files:**
- Modify: `ShortcutLauncher/Features/Search/SearchView.swift`
- Modify: `ShortcutLauncher/Features/Search/SearchResultRowView.swift`
- Modify: `ShortcutLauncher/App/SearchPanelController.swift`
- Optional Modify: `ShortcutLauncher/Features/Search/EmptyStateView.swift`
- Modify: `ShortcutLauncher/Features/Search/SearchViewPresentation.swift`

- [ ] **Step 1: Update `SearchView` to a single shared panel surface**

Implement one outer rounded material container, an integrated magnifying-glass icon in the header, one low-contrast header/results divider, and a results region that uses the presentation helper’s list-height rules. Set the search input text size to remain at least 8 points larger than the result action text size.

- [ ] **Step 2: Update `SearchResultRowView` to match the spec**

Implement rows so that:
- unselected rows have no standalone card fill/shadow treatment
- selected row uses an in-surface highlight only
- action stays leading, shortcut stays trailing
- app stays secondary
- alias/helper text is removed from the row

- [ ] **Step 3: Update `SearchPanelController` sizing**

Adjust panel width/height to better fit the refined header/list proportions while preserving centering and existing show/hide semantics.

- [ ] **Step 4: Run a build after the UI changes**

Run: `xcodebuild -project ShortcutLauncher.xcodeproj -scheme ShortcutLauncher -configuration Debug -destination 'platform=macOS' build`
Expected: `BUILD SUCCEEDED`

- [ ] **Step 5: Commit the UI refinement**

```bash
git add ShortcutLauncher/Features/Search/SearchView.swift ShortcutLauncher/Features/Search/SearchResultRowView.swift ShortcutLauncher/App/SearchPanelController.swift ShortcutLauncher/Features/Search/SearchViewPresentation.swift ShortcutLauncher/Features/Search/EmptyStateView.swift
git commit -m "feat: refine spotlight search panel"
```

### Task 4: Run full verification and manual acceptance spot checks

**Files:**
- No planned code changes; verification only unless failures require fixes

- [ ] **Step 1: Run the full test suite**

Run: `xcodebuild test -project ShortcutLauncher.xcodeproj -scheme ShortcutLauncher -destination 'platform=macOS'`
Expected: all tests pass.

- [ ] **Step 2: Run the full app build**

Run: `xcodebuild -project ShortcutLauncher.xcodeproj -scheme ShortcutLauncher -configuration Debug -destination 'platform=macOS' build`
Expected: `BUILD SUCCEEDED`

- [ ] **Step 3: Manual acceptance against deterministic queries**

Launch the built app and verify:
- opening shows empty query, no results, no selection
- query `screen` produces multiple results and arrow keys change the highlighted row
- query `lock screen` produces one result that remains fully visible
- header/results share one outer surface
- there is no visible split into separate top/bottom blocks
- unselected rows no longer look like floating cards
- selected-row highlight reads as an in-surface highlight rather than a separate card
- search input text is larger than result action text
- action stays leading and shortcut stays trailing in the same row
- app text remains weaker than action text
- alias/helper text is absent from result rows
- opening centers the panel on the active screen
- the global hotkey toggle path still opens and hides the panel
- the fallback menu path still opens and hides the panel
- `Esc` still dismisses the panel

- [ ] **Step 4: Commit only if verification-required fixes were needed**

```bash
git add ShortcutLauncher/Features/Search/SearchView.swift ShortcutLauncher/Features/Search/SearchResultRowView.swift ShortcutLauncher/App/SearchPanelController.swift ShortcutLauncher/Features/Search/SearchViewPresentation.swift ShortcutLauncher/Features/Search/SearchViewModel.swift ShortcutLauncherTests/SearchViewModelTests.swift ShortcutLauncherTests/SearchViewPresentationTests.swift
git commit -m "fix: address search panel verification regressions"
```

Skip this step if verification passes without additional code changes.
