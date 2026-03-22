# Mac Shortcut Launcher Design

Date: 2026-03-22
Status: Ready for user review after spec-review revisions

## Summary

Build a macOS shortcut lookup app that feels as fast and direct as Spotlight. The product direction is a hybrid app that can eventually prioritize shortcuts for the current foreground application, but the first MVP only ships the pure query flow: invoke a global floating search panel, type fuzzy keywords, and get a ranked list of shortcuts immediately.

The first implementation will be native, using SwiftUI for the interface and AppKit for panel behavior, plus a native global hotkey API for registration. Shortcut data will ship as a bundled JSON dataset, with a user-editable local override file layered on top.

For MVP planning, assume a non-sandboxed signed app distributed outside the Mac App Store, with bundle identifier `com.shiyang.shortcut-launcher`.

## Goals

- Open a Spotlight-style floating panel from anywhere with `Option + Space`
- Return shortcut results with fuzzy matching and strong relevance ordering
- Search across app name, action name, aliases, and related keywords
- Display results in a compact but informative format: action, shortcut, and app name
- Ship with a built-in shortcut catalog and allow user-local overrides through a file
- Keep the app resident and responsive, with in-memory indexing for low-latency search

## Non-Goals For MVP

- No current-foreground-app prioritization yet
- No in-app CRUD editor for shortcut data
- No action on `Return`; the app is query-and-read only
- No deletion or disable flag for built-in records through user overrides
- No cloud sync, account system, or remote dataset updates
- No automatic shortcut extraction from menus, accessibility APIs, or system metadata

## Product Scope

### User Flow

1. User presses `Option + Space`
2. A floating search panel appears centered on screen and focuses the input immediately
3. User types a keyword, shortcut abbreviation, pinyin, app name, or mixed query
4. Results update in real time as the query changes
5. User navigates results with arrow keys
6. User reads the shortcut directly from the list
7. User presses `Esc` to dismiss the panel

### Explicit MVP Behaviors

- Pressing `Option + Space` while the panel is hidden shows the panel
- Pressing `Option + Space` while the panel is visible hides the panel
- Every open starts from a fresh state: empty query, empty selection, and no persisted previous results
- `Esc` always dismisses the panel; it does not first clear the query
- Hiding the panel clears the current query and selection
- The first result becomes selected automatically only when the query is non-empty and at least one result exists
- Arrow keys are no-ops when there are no results

### UX Constraints

- The interaction must feel instant, not form-like
- The list must be scannable in one pass
- The app must tolerate imprecise input, not require exact phrases
- The user should not need to open a detail view to understand a result

## Recommended Technical Approach

Use a native lightweight architecture:

- UI: `SwiftUI`
- Windowing and system integration: `AppKit`
- Global hotkey registration: Carbon `RegisterEventHotKey` wrapper
- Persistence format: built-in JSON plus user override JSON
- Search runtime: in-memory normalized records plus a custom scoring layer

This approach is preferred because MVP success depends on invocation speed, focus behavior, and interactive search latency more than on persistence sophistication. SQLite would help later for more complex editing or migrations, but it is unnecessary weight for the first version.

## Architecture

### High-Level Components

1. `AppShell`
   - Starts the resident application
   - Runs as an accessory-style utility app for MVP
   - Owns a permanent menu bar status item used for fallback access and diagnostics
   - Boots data loading and search indexing

2. `HotkeyManager`
   - Registers the global `Option + Space` shortcut
   - Emits show/hide requests for the search panel
   - Uses Carbon hotkey registration rather than accessibility event taps
   - Surfaces registration failures clearly

3. `SearchPanelController`
   - Owns the floating `NSPanel`
   - Ensures focus is placed in the query field when shown
   - Handles dismissal on `Esc`
   - Places the panel on the active display and above fullscreen spaces

4. `SearchView`
   - SwiftUI view for input, result list, empty state, and selected-row metadata
   - Supports arrow-key navigation with a fast list refresh cycle

5. `ShortcutRepository`
   - Loads built-in records from the app bundle
   - Loads user override records from `Application Support`
   - Merges records into a single canonical dataset

6. `SearchIndex`
   - Stores normalized search documents in memory
   - Executes fuzzy matching and ranking
   - Returns top ordered results for the current query

7. `Diagnostics`
   - Records malformed records, duplicate IDs, and load failures
   - Avoids crashing on bad user data
   - Exposes user-visible errors through a simple diagnostics sheet or alert

### Runtime Data Flow

1. App launches and initializes the shell
2. Repository loads built-in data
3. Repository attempts to load the user override file
4. Records are validated and merged
5. Search index is built in memory
6. Global hotkey toggles panel visibility
7. Query changes trigger local in-memory scoring
8. Ranked results are rendered immediately

The future hybrid mode will extend this design by injecting foreground-application context into scoring, not by replacing storage or UI layers.

### Window Placement And Activation Rules

- MVP must not require Accessibility or Screen Recording permission
- If the frontmost app is in fullscreen, the current fullscreen Space takes precedence over mouse-pointer display selection
- The panel appears on the display containing the mouse pointer at invocation time
- If the mouse location cannot be resolved, fall back to the main display
- The panel activates this app so the text field can become first responder immediately
- The panel must be configured to appear across Spaces and as an auxiliary panel in fullscreen contexts
- Invoking the panel must not switch Spaces or exit fullscreen; it appears as an overlay in the current Space
- Dismissing the panel best-effort returns focus to the previously frontmost app when that app is still running and activatable
- The panel opens centered within the chosen display's visible frame

## Data Model

Each shortcut record should use a stable schema:

```json
{
  "id": "macos.screenshot.area",
  "app": "macOS",
  "bundleID": null,
  "action": "Capture selected area",
  "shortcut": "Shift+Command+4",
  "tokens": ["screenshot", "screen capture", "capture area", "jie tu", "截图", "区域截图"],
  "category": "Screenshots"
}
```

### Field Definitions

- `id`: stable unique identifier used for overrides and future migrations
- `app`: display name of the owning application or platform area
- `bundleID`: optional stable application identifier for future foreground-app-aware ranking
- `action`: primary display name of the command
- `shortcut`: canonical textual shortcut string in modifier-plus-key format
- `tokens`: aliases, synonyms, abbreviations, pinyin aliases, and search helper terms
- `category`: optional grouping metadata
- `source`: generated at load time as `builtin` or `user`, not stored in source JSON

### Record Validation Rules

A record is valid only if all of the following are true:

- `id`, `app`, `action`, and `shortcut` are non-empty strings after trimming
- `bundleID` is either `null` or a non-empty string
- `tokens` is optional; when present it must be an array of non-empty strings
- `category` is optional; when present it must be a non-empty string
- `id` is unique after per-file duplicate resolution
- `shortcut` parses into zero or more modifiers plus exactly one terminal key

Invalid records are skipped and logged with their source file and index position.

### User Override Rules

- User records live at `~/Library/Application Support/<bundle-id>/shortcuts.user.json` for non-sandboxed builds, or the equivalent app-container `Application Support` location when sandboxed
- `<bundle-id>` is the app's bundle identifier, not a display name
- MVP examples use bundle identifier `com.shiyang.shortcut-launcher`, so the canonical non-sandboxed path is `~/Library/Application Support/com.shiyang.shortcut-launcher/shortcuts.user.json`
- A matching `id` in user data replaces the entire built-in record; MVP does not support partial field merges
- A new `id` appends a record
- Invalid records are skipped, not fatal
- Duplicate `id` values within the same source are resolved by last record wins based on file order, and each conflict is logged
- Merge pipeline is: load source file, normalize records, resolve same-file duplicate `id` values by last-wins, validate surviving records, then merge builtin plus user with user replacement by `id`

## Search Design

### Query Normalization

Normalize query input before matching:

- apply Unicode NFKC normalization
- fold Latin case to lowercase
- trim and collapse whitespace
- convert full-width ASCII letters and digits to half-width
- convert `_`, `-`, `/`, `+`, and repeated punctuation into whitespace separators
- preserve Hanzi as entered
- do not perform runtime Hanzi-to-pinyin transliteration in MVP; pinyin support comes from pre-authored `tokens`
- preserve ASCII tokens for abbreviations such as `cmd`, `tab`, `copy`

### Tokenization Rules

- Query tokenization runs after normalization
- Split the query on whitespace
- Discard empty tokens
- Indexed `action`, `app`, and each entry in `tokens` are normalized the same way
- Multi-word entries such as `screen capture` contribute both a phrase string and token strings `screen` and `capture`
- An empty query returns no results and shows an instructional empty state
- A non-empty query uses soft-coverage semantics: records matching more query tokens outrank records matching fewer query tokens

### Indexed Fields

Search must evaluate:

- `action`
- `app`
- `tokens`
- `shortcut`

### Shortcut Search Tokens

- `shortcut` is normalized into searchable aliases in addition to display rendering
- `Command+C` contributes aliases such as `command c`, `cmd c`, `⌘c`, and `command+c`
- Modifier glyphs `⌘`, `⌥`, `⇧`, and `⌃` normalize to `command`, `option`, `shift`, and `control`
- Shortcut-token search is part of MVP

### Ranking Strategy

Use weighted composite scoring rather than a single fuzzy metric. Score each query token against `action`, `tokens`, `app`, and `shortcut`, keep the best field score per token, then sum all token scores for the record. The fixed fixture outcomes below are authoritative; implementation details may vary as long as those outcomes and the acceptance criteria hold.

Field multipliers:

- `action`: `1.00`
- `tokens`: `0.70`
- `app`: `0.45`
- `shortcut`: `0.85`

Base match classes before field multiplier:

- exact whole-token match: `100`
- exact prefix match: `70`
- substring match: `45`
- ordered fuzzy subsequence match: `25 - gapPenalty`, minimum `5`

For ordered fuzzy subsequence matches:

- match query characters left to right against the candidate token
- `gapPenalty` is the total number of skipped candidate characters between consecutive matched query characters
- cap `gapPenalty` at `20`
- example: query `scrn` against `screen` has gaps `0 + 0 + 1`, so score `24` before field multiplier

Eligibility rules:

- A record is eligible when at least one query token achieves a qualifying match
- Exact, prefix, and substring matches always qualify
- Fuzzy subsequence matches qualify only when the query token length is at least `2` and the final base score is at least `15`
- Records are ranked first by query-token coverage count, then by total score
- Phrase candidates from `action` and authored multi-word `tokens` participate only for full-query phrase matching, not as separate unmatched token placeholders

Additional boosts:

- full-query phrase match inside `action`: `+20`
- full-query phrase match inside an authored token phrase: `+15`
- all query tokens matched in the same field: `+10`
- exact app-name token plus exact action token in the same record: `+15`

Boost interpretation:

- Coverage count uses the field that produced the best score for each query token
- `all query tokens matched in the same field` means every covered query token chose that same best-scoring field
- `higher action subtotal` means the sum of best-scoring token contributions whose winning field was `action`

Tie-breakers, in order:

1. higher `action` subtotal
2. more exact and prefix matches
3. shorter `action` string length
4. `app` in `en_US_POSIX` case-insensitive ascending order
5. `action` in `en_US_POSIX` case-insensitive ascending order
6. UTF-8 byte-order comparison of `id`

Expected ranking behavior for fixed test fixtures:

- query `copy` prefers records whose `action` is exactly `Copy` over records where `copy` appears only in `tokens`
- query `safari close tab` ranks Safari `Close Tab` above Chrome `Close Tab`
- query `jie tu` ranks screenshot records through authored pinyin aliases
- query `screen capture` ranks screenshot records through authored phrase aliases

### Deterministic Integration Fixture

Integration tests must include at least this fixed fixture dataset:

```json
[
  {
    "id": "finder.copy",
    "app": "Finder",
    "bundleID": "com.apple.finder",
    "action": "Copy",
    "shortcut": "Command+C",
    "tokens": ["duplicate selection", "copy item"]
  },
  {
    "id": "notes.copy.link",
    "app": "Notes",
    "bundleID": "com.apple.notes",
    "action": "Copy Link",
    "shortcut": "Shift+Command+L",
    "tokens": ["copy", "share link"]
  },
  {
    "id": "safari.close.tab",
    "app": "Safari",
    "bundleID": "com.apple.safari",
    "action": "Close Tab",
    "shortcut": "Command+W",
    "tokens": ["close current tab"]
  },
  {
    "id": "chrome.close.tab",
    "app": "Google Chrome",
    "bundleID": "com.google.chrome",
    "action": "Close Tab",
    "shortcut": "Command+W",
    "tokens": ["close current tab"]
  },
  {
    "id": "macos.screenshot.area",
    "app": "macOS",
    "bundleID": null,
    "action": "Capture Selected Area",
    "shortcut": "Shift+Command+4",
    "tokens": ["screenshot", "screen capture", "jie tu", "截图", "区域截图"]
  },
  {
    "id": "screen.studio.start.recording",
    "app": "Screen Studio",
    "bundleID": "com.screenstudio.app",
    "action": "Start Recording",
    "shortcut": "Control+Option+R",
    "tokens": ["screen recorder", "record"]
  }
]
```

Expected top results for this fixture:

- query `copy`: `finder.copy` ranks above `notes.copy.link`
- query `safari close tab`: `safari.close.tab` ranks above `chrome.close.tab`
- query `jie tu`: `macos.screenshot.area` ranks first
- query `screen capture`: `macos.screenshot.area` ranks above `screen.studio.start.recording`

### Search Output

The result row should show:

- action name
- shortcut string
- app name

The selected row may reveal a secondary line of aliases or synonyms for extra confidence.

### Result Set Contract

- `SearchIndex` returns at most the top `20` results for any query
- The panel shows up to `8` rows without scrolling; additional rows scroll in the list
- Empty query returns zero rows

## Interaction Design

### Invocation

- Default hotkey: `Option + Space`
- The hotkey should toggle the panel
- Use Carbon hotkey registration for MVP because it does not require accessibility permission for this use case
- If registration fails, show a foreground alert on first launch and expose the same error in the menu bar status item menu
- The menu bar status item must always offer `Open Search`, `Diagnostics`, and `Quit`
- MVP does not support custom hotkey editing; if `Option + Space` conflicts, the fallback open path is the menu bar item
- Diagnostics must distinguish among `registration failed`, `registered but never triggered in this session`, and `trigger received but panel activation failed`
- MVP does not attempt to bypass secure-input suppression; if the hotkey is blocked externally, the supported fallback is the menu bar `Open Search` command

### Panel Behavior

- centered floating panel on the display containing the mouse pointer
- if a fullscreen app is frontmost, the panel opens in that fullscreen Space even if the mouse pointer is on another display
- immediate focus in the text field
- appears across Spaces and over fullscreen apps
- when invoked from a fullscreen app, the panel appears as an auxiliary overlay in that same fullscreen Space
- dismiss on `Esc`
- dismiss when the panel resigns key or the user clicks outside it
- no heavy transitions that slow perceived invocation
- empty query shows an instructional empty state, not a result list

### Keyboard Navigation

- up and down arrows move selection
- selection clamps at the first and last result; it does not wrap
- arrow-key navigation works while the text field remains first responder
- query edits preserve responsiveness
- selection resets to the first row after every query change that returns results
- when results shrink, selection clamps to the last available row
- no row is selected while the query is empty
- `Return` performs no action in MVP: it does not dismiss, mutate data, or trigger side effects

### Result Density

Adopt the balanced list layout:

- primary content: action plus shortcut
- secondary visible context: app name
- optional selected-row aliases

This gives enough information to disambiguate common actions across apps while staying fast to scan.

### Shortcut Rendering

- Source data stores shortcuts as canonical text such as `Shift+Command+4`
- The parser accepts modifier order in any order from user files
- Parsing is case-insensitive and ignores optional surrounding whitespace around `+`
- Accepted modifier synonyms are `command`, `cmd`, `⌘`; `option`, `opt`, `alt`, `⌥`; `shift`, `⇧`; `control`, `ctrl`, `ctl`, `⌃`
- Accepted terminal-key synonyms include `esc` for `Escape`, `del` for `Delete`, and `enter` for `Return`
- Internally, modifiers normalize to `Control`, `Option`, `Shift`, `Command`, then the terminal key
- The UI renders shortcuts using macOS glyphs where possible, for example `⇧⌘4`
- Supported terminal keys in MVP include letters, digits, function keys, arrows, `Space`, `Tab`, `Escape`, `Delete`, `ForwardDelete`, `Return`, and common punctuation keys
- Supported punctuation key names are `Comma`, `Period`, `Slash`, `Backslash`, `Semicolon`, `Quote`, `Backtick`, `Minus`, `Equal`, `LeftBracket`, and `RightBracket`
- `Return` renders as `↩`, `Escape` as `⎋`, arrows as arrow glyphs, and `Space` as `Space`
- Example valid user strings include `Shift+Command+4`, `shift + cmd + 4`, `⌘+c`, and `opt+enter`
- Unknown key names make the record invalid

## Persistence And File Strategy

### Built-In Data

- Bundle a curated JSON dataset with macOS common shortcuts and an initial set of mainstream apps
- Keep the schema simple and hand-editable
- Built-in dataset is a JSON resource in the app bundle, not compiled Swift source

### User Data

- Store overrides in `Application Support`
- Support manual editing by advanced users
- Watch for file changes and trigger a lightweight reload of repository plus index
- Handle atomic save patterns by reloading after a `300ms` debounce window
- Parse and rebuild the next immutable index off the main thread, then swap it in on completion
- If the panel is open during a reload, preserve the current query, rerun search against the new index, and keep the selected record if its `id` still exists; otherwise select the first result if any
- Delete or rename-away of the user file reverts the app to builtin-only data on the next reload cycle
- If a reload reads invalid JSON or invalid records, keep serving the previous valid index and append diagnostics for the failed reload
- Multiple file-change events during a running reload coalesce into one follow-up reload using the newest file contents

### Failure Handling

- Missing user file: load built-in data only
- malformed user JSON: treat the whole user file as unusable for that reload, keep the previous valid index, and log the error
- valid user JSON with invalid records: skip invalid records, continue with valid ones, and log each skipped record
- malformed built-in JSON: fail loudly during development and surface diagnostics in release

## Error Handling

The app must degrade gracefully:

- never crash because of a bad user record
- never block panel presentation on background reload issues
- provide internal logging for duplicate IDs, invalid schema, and hotkey registration problems
- if hotkey registration fails, the app remains launchable and searchable through a fallback manual open command

If the search index cannot be built, the UI should present a clear empty/error state rather than a blank panel.

### Diagnostics Surface Minimum Contents

The diagnostics surface must include at least:

- current hotkey registration state
- last successful hotkey trigger timestamp for this session, if any
- last panel-activation failure, if any
- resolved user override file path
- last successful data-load timestamp
- count of loaded records and skipped records
- parse and validation errors with source file and record index

## Testing Strategy

### Automated Tests

1. Unit tests
   - query normalization
   - weighted scoring behavior
   - merge logic between built-in and user datasets
   - duplicate ID resolution
   - shortcut parsing and normalized rendering data

2. Integration tests
   - sample dataset queries such as `copy`, `截图`, `close tab`, `screen`, and pinyin aliases
   - top result ordering assertions
   - user override replacing built-in rows
   - file-watch reload swapping in a rebuilt index without blocking reads

### Manual Verification

- cold launch to ready state is under `1.0s` on a release build running on an Apple Silicon Mac in the M1-or-better class, on macOS 14 or newer, under normal power conditions
- `Option + Space` opens the panel reliably
- hotkey-to-panel-visible latency is under `150ms` at p95 with a dataset of up to `5,000` records
- the text field is focused on open
- query-to-visible-results latency is under `50ms` at p95 with a dataset of up to `5,000` records
- repeated typing does not stutter
- malformed user data does not crash the app
- arrow-key navigation stays in sync with the result list
- clicking outside the panel dismisses it
- while another app is fullscreen, invoking the panel does not switch Spaces or exit fullscreen
- when a fullscreen app is frontmost and the mouse is on another display, the panel still opens in the fullscreen app's Space

### Performance Measurement Contract

- `hotkey-to-panel-visible` starts when the registered hotkey callback fires and ends when the panel is key and visible on screen
- `query-to-visible-results` starts on text-change delivery to the search pipeline and ends after the bound result-list model has been updated and one main-runloop cycle has completed while the panel is visible
- p95 is measured over at least `100` interactions after initial indexing completes
- dataset-size targets refer to the merged built-in plus user dataset

## Future Extensions

These are explicitly out of MVP but should fit the architecture:

- foreground-app-aware ranking
- per-app mode switch
- in-app shortcut editor
- clipboard copy action
- menu/help/API-based shortcut ingestion
- richer metadata such as descriptions or related commands

## Open Implementation Decisions

The following should be settled during implementation planning rather than design:

- the exact app lifecycle model for a menu-bar-only or accessory-style app
- the initial built-in dataset size for the first shippable milestone

## Acceptance Criteria

- Pressing `Option + Space` when hidden shows a focused floating search panel, and pressing it again hides the panel
- Opening the panel always starts with an empty query and no persisted prior selection
- Hiding the panel clears the current query and selection
- The panel appears across Spaces and over fullscreen apps
- When the frontmost app is not fullscreen, the panel opens on the display containing the mouse pointer
- When the frontmost app is fullscreen, the panel opens in that same fullscreen Space even if the mouse pointer is on another display
- If mouse location cannot be resolved and the frontmost app is not fullscreen, the panel opens on the main display
- The panel does not require Accessibility or Screen Recording permission
- Invoking the panel does not switch Spaces or exit fullscreen
- The menu bar status item always exposes `Open Search`, `Diagnostics`, and `Quit`
- If hotkey registration fails, the app shows a foreground alert and remains usable through the menu bar `Open Search` command
- Diagnostics show hotkey registration state, last trigger timestamp, panel activation failures, resolved user-file path, load timestamps, record counts, and parse errors
- Searching returns ranked results without exact-match dependency
- Non-empty queries use soft-coverage semantics, so records covering more query tokens outrank records covering fewer
- A query token counts toward coverage only through exact, prefix, substring, or qualifying fuzzy match, as defined in the ranking rules
- Empty query shows an instructional empty state with no selected result
- Search returns at most `20` results, with the first `8` visible without scrolling
- Each result shows action, shortcut, and app name
- Shortcut text from source data is normalized and rendered in a consistent macOS display format
- Shortcut-chord queries such as `cmd c` and `⌘c` are searchable
- Built-in data loads from the bundle
- User overrides can replace or add records through a local file
- User overrides replace full records by `id`, and duplicate IDs in a file resolve by last record wins
- Invalid user data does not crash the app
- If a user-file reload reads invalid JSON, the app keeps serving the previous valid index and records a diagnostics error
- If a user-file reload contains valid JSON with invalid records, the app skips only the invalid records and keeps valid ones
- If the panel is open during a data reload, the current query is preserved, results are recomputed against the new index, and selection is preserved by `id` when possible
- Pressing `Esc` dismisses the panel immediately and does not first clear the query while leaving the panel open
- Clicking outside the panel dismisses it
- If the panel resigns key, it dismisses
- When the panel has no results, Up and Down arrow keys do nothing and selection remains empty
- Query changes reset selection to the first result when results exist
- Arrow-key navigation clamps rather than wraps, and `Return` produces no side effects
- Dismissing the panel best-effort returns focus to the previously frontmost app when that app is still running and activatable
- Pinyin alias matching works through authored `tokens`, not runtime transliteration
- Automated tests cover normalization, scoring, merge behavior, deterministic ordering for the fixed fixture dataset, and file-watch reload behavior including deletion, invalid writes, and coalesced updates
- Performance targets are met for up to `5,000` records in the bundled plus user dataset
- MVP ships without in-app CRUD editing, cloud sync, or automatic shortcut extraction
