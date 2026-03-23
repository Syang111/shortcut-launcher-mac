# Spotlight Search Panel Refinement Design

Date: 2026-03-23
Status: Draft for spec review

## Summary

Refine the existing search panel so it uses a single translucent search surface with restrained result rows while preserving the app's shortcut-first read-only workflow. This design covers two kinds of changes only:

- Visual refinement toward the approved `A3` direction: a Spotlight-like floating surface with more restrained information hierarchy.
- Functional fixes for keyboard selection and single-result display so the UI behaves correctly under manual and automated acceptance.

This is a focused UI-and-interaction pass. It does not change the search index, shortcut data model, or result ranking logic.

## Goals

- Make the search panel read visually as one coherent Spotlight-style floating surface.
- Make the initial panel state collapse to a compact search-box-only shell until the user types.
- Emphasize `action + shortcut` as the primary information, with `app` as secondary metadata.
- Ensure up/down keyboard navigation always changes the selected result when multiple results exist, even while the search field remains focused.
- Ensure a single selected result remains fully visible and is not clipped or partially hidden.
- Add automated regression coverage for the above interaction requirements.

## Non-Goals

- No changes to search indexing, matching, scoring, or data loading.
- No changes to the global hotkey behavior or panel lifecycle outside sizing and layout polish.
- No in-app editing, result execution, or additional keyboard shortcuts.
- No pixel-perfect clone of Spotlight; the target is recognizably Spotlight-like while remaining tuned for shortcut readability.

## User-Visible Problems To Fix

### Problem 1: The panel does not feel like Spotlight

The current implementation is softer than before, but it still reads like a generic SwiftUI card instead of a native Spotlight-style panel. The main causes are:

- panel shape and proportions are still too close to a standard card
- top search field and result list do not feel like one continuous surface
- row presentation is still too explicitly card-like
- information density is not yet arranged around a primary `action + shortcut` read

### Problem 2: Arrow-key selection is not advancing through results

The user reports that pressing the up/down keys does not move the effective selection to different shortcut rows. The implementation must be treated as incorrect until automated tests and manual checks prove:

- selection changes when multiple results exist
- selection clamps at the top and bottom
- UI selection state updates with the underlying selection change

### Problem 3: A single selected result is displayed incompletely

When there is exactly one selected result, part of the row is not fully visible. This is a layout bug. The implementation must guarantee that:

- the selected row can render all of its intended content
- container sizing does not crop the selected row
- selected-state auxiliary text does not push content outside the visible container

## Product Direction

This spec is self-contained and fully defines the approved direction for this refinement:

- one shared outer translucent panel surface
- restrained result rows inside that shared surface
- default emphasis on `action + shortcut`
- `app` retained as secondary text only
- no persistent helper text in rows if it risks crowding or clipping

The design target is therefore a single floating search surface with lightweight rows inside it, not a stack of standalone cards.

## Design

### Panel Structure

The panel should keep the current search-first interaction but visually present as a single surface:

1. Compact initial shell
   - when the query is empty, the panel should render only the search field region
   - no large empty-state body should appear before the user types
   - the compact shell should still feel like the same Spotlight-style floating surface

2. Search header
   - integrated magnifying-glass icon
   - search input text that is at least 8 points larger than result action text
   - one low-contrast separator between header and results

3. Results region
   - visually continuous with the header
   - compact, vertically scannable list
   - no strong "card pile" feeling for unselected rows
   - appears only after the user enters a non-empty query

The overall silhouette should move closer to Spotlight by adjusting:

- corner radius
- interior padding
- header height
- results viewport height
- panel width/height ratio in `SearchPanelController`

Concrete structure requirements:

- the header and results region must share one outer rounded container
- the panel must use one outer material/background treatment instead of separate top/bottom blocks
- unselected rows must not render as individually boxed cards with their own elevated shadows
- selected-row emphasis must come from an in-surface highlight treatment, not a separate floating card treatment
- the panel must not show a darker or gray titlebar strip, edge seam, or other top-chrome artifact above the rounded surface

### Results Viewport Rule

The panel should expand only as far as needed for the current result set:

- when the query is empty, only the compact search shell is visible
- when exactly one result is visible, the results viewport must expand enough to fully show that one selected row without clipping
- when multiple results are visible, the viewport should show at most 6 rows before scrolling is required
- if more than 6 results match, the panel should preserve a stable height and rely on scrolling for the remaining rows

The default visible-row cap for this refinement is therefore:

- `maximumVisibleResults = 6`

### Result Row Hierarchy

Each result row should use the following hierarchy:

1. Primary: action
2. Primary-secondary: shortcut glyph/string
3. Secondary: app
4. Tertiary: omitted for this refinement pass

Design rules:

- Unselected rows should be mostly flat and lightweight.
- Unselected rows must not have their own opaque fill, elevated shadow, or bordered-card treatment.
- Selected row should read as a highlighted lane within the same surface, not as a separate elevated card.
- Shortcut display must remain visible at the right edge of the row without truncating before the action text.
- App name should stay visible but use a smaller size or lighter contrast than the action text.
- Alias/helper text should not be shown in result rows during this refinement pass.

### Single-Result Layout Rule

When exactly one result is visible and selected:

- the row must fit fully inside the results viewport
- vertical padding and computed list height must account for selected-state content
- scrolling should not be required just to see the only result

The layout should therefore derive its minimum visible height from the tallest valid selected-row state, not from the unselected-row estimate.

Ownership:

- `SearchPanelController` owns the outer window size and centering behavior
- `SearchView` owns results viewport sizing and any minimum-height computation needed to avoid clipping
- `SearchResultRowView` owns the row's internal selected/unselected layout contract
- if a dedicated layout helper is introduced for row-height or viewport-height computation, it must be owned by the search feature layer and covered by tests

## Interaction Requirements

### Keyboard Selection

When the panel is shown:

- query is empty
- visible results are empty until the user types
- no row is selected
- the search field remains the active first responder

For a non-empty query with results:

- the first result is selected by default
- `down` moves selection to the next result while leaving text entry active
- `up` moves selection to the previous result while leaving text entry active
- selection stops at bounds and does not wrap
- when only one result exists, up/down remain harmless no-ops while preserving the selected result
- `left` and `right` continue to move the text cursor inside the search field
- `Esc` dismisses the panel

Root-cause expectation for implementation:

- if up/down do not move selection while the search field is focused, treat the issue as an AppKit first-responder or field-editor command-routing bug
- do not accept a fix that relies only on outer SwiftUI `onMoveCommand` handling if the focused text field still consumes the relevant commands first

When the result set changes:

- if a query change produces zero results, selection clears
- if a query change produces one or more results, selection resets to the first visible result
- if a previously multi-result query becomes a single-result query, that sole result becomes the selected row and remains fully visible

### UI Synchronization

Selection behavior is only acceptable if both conditions hold:

- the underlying selection identifier changes correctly in the view model
- the visible highlighted row updates to reflect that identifier

If the current bug is caused by view-model state, fix it there. If the bug is caused by SwiftUI view update or layout behavior, fix the view layer. The implementation may touch both, but only as needed to satisfy the acceptance criteria.

The implementation must expose at least one concrete UI-facing verification path for this synchronization. Acceptable options:

- a SwiftUI view test or snapshot-like assertion that identifies which row is visually selected after move commands
- extraction of a deterministic presentation helper that maps `selectedID` to row selection state and is covered by unit tests

The planner must choose one of these explicitly; it is not acceptable to verify selection synchronization only through raw view-model state.

## Implementation Boundaries

Primary files expected to change:

- `ShortcutLauncher/Features/Search/SearchView.swift`
- `ShortcutLauncher/Features/Search/SearchResultRowView.swift`
- `ShortcutLauncher/App/SearchPanelController.swift`
- relevant search view-model and test files only if needed for keyboard-selection correctness

Optional file:

- `ShortcutLauncher/Features/Search/EmptyStateView.swift` only if the empty-state styling still needs to be aligned with the refined panel treatment

Boundaries:

- keep the search pipeline unchanged
- avoid introducing new data dependencies
- avoid broad refactors unrelated to the panel
- preserve current dismiss/show semantics

For this spec, "preserve current dismiss/show semantics" means all of the following remain true after the refinement:

- showing the panel resets to an empty query, empty visible results, and no selection
- pressing `Esc` still dismisses the panel
- toggling through the global hotkey or fallback menu still shows and hides the same panel controller
- panel resizing must not break centering on the active screen

## Error Handling And Regression Safety

- If helper text creates layout instability, prefer removing or conditionally hiding it rather than forcing more vertical density.
- If panel resizing is needed, it must still center correctly on the active screen and preserve existing show/hide behavior.
- If the selection bug exposes a mismatch between model state and rendered state, the fix must be covered by regression tests before visual polish is considered complete.

## Acceptance Criteria

### Manual Acceptance

Use deterministic queries from the current shipped dataset or installed user overrides:

- multi-result query: `screen`
- single-result query: `selected area`

- opening the panel with an empty query shows only a compact search shell rather than a large empty content area
- after typing, header and results appear inside one continuous outer rounded panel
- there is no visible split into separate white/gray blocks
- there is no darker or gray titlebar strip or seam above the panel surface
- unselected rows appear flat within the shared list surface rather than as separate floating cards
- selected row is highlighted more strongly than surrounding rows without introducing a second card layer
- search input text is rendered larger than result-row action text
- action text remains on the leading edge and shortcut remains visible on the trailing edge of the same row
- app text remains visible under or beside the action text with a weaker visual treatment than the action text
- no alias/helper text is shown inside result rows
- pressing `down` repeatedly while the search field is focused advances through rows until the last row
- pressing `up` repeatedly while the search field is focused advances back to the first row
- pressing `left` and `right` still edits within the query text
- when a query returns one result, that row is fully visible with no clipping
- when a query returns more than 6 results, the panel shows only the first 6 rows before scrolling
- opening the panel shows an empty query, no results, and no selection before typing
- opening the panel still centers it on the active screen
- showing and dismissing the panel still work through both the existing toggle path and `Esc`

### Automated Acceptance

At minimum, automated tests must prove:

- non-empty query selects the first result when results exist
- repeated move-down operations advance selection across multiple records and clamp at the end
- repeated move-up operations advance selection across multiple records and clamp at the start
- zero-result queries clear selection
- transitions from multiple results to one result preserve a valid selected row for that single result
- one-result scenarios keep a stable valid selection under move commands
- the command-routing path used by the focused search field maps AppKit `moveUp:` and `moveDown:` selectors to search-selection commands without affecting `moveLeft:` and `moveRight:`
- the UI-facing selected-row presentation path changes when move commands change the selected result
- a dedicated sizing/layout helper used to guarantee single-result visibility and a 6-row maximum viewport is directly covered by automated tests and is mandatory for this refinement

Manual verification still confirms the final rendered no-clipping behavior in the built app, but the implementation is not planning-complete without the automated sizing helper coverage above.

## Verification

Required verification commands before claiming completion:

- `xcodebuild test -project ShortcutLauncher.xcodeproj -scheme ShortcutLauncher -destination 'platform=macOS'`
- `xcodebuild -project ShortcutLauncher.xcodeproj -scheme ShortcutLauncher -configuration Debug -destination 'platform=macOS' build`

Manual verification is still required for the final visual comparison against Spotlight-like behavior.
