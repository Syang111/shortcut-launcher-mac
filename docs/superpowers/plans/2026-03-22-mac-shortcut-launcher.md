# Mac Shortcut Launcher Implementation Plan

> **For agentic workers:** REQUIRED: Use superpowers:subagent-driven-development (if subagents available) or superpowers:executing-plans to implement this plan. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Build a native macOS launcher that opens with `Option + Space`, searches a bundled plus user-overridden shortcut catalog with fuzzy ranking, and renders a Spotlight-style read-only result list.

**Architecture:** Generate a deterministic Xcode project with XcodeGen, keep the app accessory-style with a menu bar fallback, and split the runtime into small units: repository, search engine, panel/window controller, and SwiftUI feature views. Drive the core search and merge behavior with XCTest first, then wire the macOS shell around those tested units.

**Tech Stack:** Swift 5.10, SwiftUI, AppKit, Carbon `RegisterEventHotKey`, XCTest, XcodeGen, bundled JSON resources

---

## File Structure

### App And Project Files

- Create: `/Users/shiyang/code/shortcut-launcher-mac/.gitignore`
- Create: `/Users/shiyang/code/shortcut-launcher-mac/README.md`
- Create: `/Users/shiyang/code/shortcut-launcher-mac/project.yml`
- Create: `/Users/shiyang/code/shortcut-launcher-mac/ShortcutLauncher/ShortcutLauncherApp.swift`
- Create: `/Users/shiyang/code/shortcut-launcher-mac/ShortcutLauncher/App/AppDelegate.swift`
- Create: `/Users/shiyang/code/shortcut-launcher-mac/ShortcutLauncher/App/AppEnvironment.swift`
- Create: `/Users/shiyang/code/shortcut-launcher-mac/ShortcutLauncher/App/MenuBarController.swift`
- Create: `/Users/shiyang/code/shortcut-launcher-mac/ShortcutLauncher/App/SearchPanelController.swift`
- Create: `/Users/shiyang/code/shortcut-launcher-mac/ShortcutLauncher/App/HotkeyManager.swift`

### Data And Search Core

- Create: `/Users/shiyang/code/shortcut-launcher-mac/ShortcutLauncher/Model/ShortcutRecord.swift`
- Create: `/Users/shiyang/code/shortcut-launcher-mac/ShortcutLauncher/Model/ShortcutSource.swift`
- Create: `/Users/shiyang/code/shortcut-launcher-mac/ShortcutLauncher/Model/ShortcutKeyChord.swift`
- Create: `/Users/shiyang/code/shortcut-launcher-mac/ShortcutLauncher/Data/RepositoryError.swift`
- Create: `/Users/shiyang/code/shortcut-launcher-mac/ShortcutLauncher/Data/DiagnosticEntry.swift`
- Create: `/Users/shiyang/code/shortcut-launcher-mac/ShortcutLauncher/Data/DiagnosticsStore.swift`
- Create: `/Users/shiyang/code/shortcut-launcher-mac/ShortcutLauncher/Data/ShortcutRepository.swift`
- Create: `/Users/shiyang/code/shortcut-launcher-mac/ShortcutLauncher/Data/UserOverrideWatcher.swift`
- Create: `/Users/shiyang/code/shortcut-launcher-mac/ShortcutLauncher/Search/QueryNormalizer.swift`
- Create: `/Users/shiyang/code/shortcut-launcher-mac/ShortcutLauncher/Search/ShortcutAliasBuilder.swift`
- Create: `/Users/shiyang/code/shortcut-launcher-mac/ShortcutLauncher/Search/SearchScorer.swift`
- Create: `/Users/shiyang/code/shortcut-launcher-mac/ShortcutLauncher/Search/SearchIndex.swift`
- Create: `/Users/shiyang/code/shortcut-launcher-mac/ShortcutLauncher/Search/SearchFixtures.swift`

### Features And UI

- Create: `/Users/shiyang/code/shortcut-launcher-mac/ShortcutLauncher/Features/Search/SearchViewModel.swift`
- Create: `/Users/shiyang/code/shortcut-launcher-mac/ShortcutLauncher/Features/Search/SearchView.swift`
- Create: `/Users/shiyang/code/shortcut-launcher-mac/ShortcutLauncher/Features/Search/SearchResultRowView.swift`
- Create: `/Users/shiyang/code/shortcut-launcher-mac/ShortcutLauncher/Features/Search/EmptyStateView.swift`
- Create: `/Users/shiyang/code/shortcut-launcher-mac/ShortcutLauncher/Features/Diagnostics/DiagnosticsView.swift`

### Resources

- Create: `/Users/shiyang/code/shortcut-launcher-mac/ShortcutLauncher/Resources/shortcuts.builtin.json`
- Create: `/Users/shiyang/code/shortcut-launcher-mac/ShortcutLauncher/Resources/Assets.xcassets/Contents.json`
- Create: `/Users/shiyang/code/shortcut-launcher-mac/ShortcutLauncher/Resources/Assets.xcassets/AppIcon.appiconset/Contents.json`

### Tests

- Create: `/Users/shiyang/code/shortcut-launcher-mac/ShortcutLauncherTests/QueryNormalizerTests.swift`
- Create: `/Users/shiyang/code/shortcut-launcher-mac/ShortcutLauncherTests/ShortcutKeyChordTests.swift`
- Create: `/Users/shiyang/code/shortcut-launcher-mac/ShortcutLauncherTests/ShortcutRepositoryTests.swift`
- Create: `/Users/shiyang/code/shortcut-launcher-mac/ShortcutLauncherTests/SearchScorerTests.swift`
- Create: `/Users/shiyang/code/shortcut-launcher-mac/ShortcutLauncherTests/SearchIndexTests.swift`
- Create: `/Users/shiyang/code/shortcut-launcher-mac/ShortcutLauncherTests/SearchViewModelTests.swift`

## Chunk 1: Project Skeleton, Data Model, Search Engine

Chunk 1 ends after Task 5.

### Task 1: Bootstrap The Project

**Files:**
- Create: `/Users/shiyang/code/shortcut-launcher-mac/.gitignore`
- Create: `/Users/shiyang/code/shortcut-launcher-mac/README.md`
- Create: `/Users/shiyang/code/shortcut-launcher-mac/project.yml`
- Create: `/Users/shiyang/code/shortcut-launcher-mac/ShortcutLauncher/ShortcutLauncherApp.swift`
- Create: `/Users/shiyang/code/shortcut-launcher-mac/ShortcutLauncher/App/AppDelegate.swift`
- Create: `/Users/shiyang/code/shortcut-launcher-mac/ShortcutLauncher/App/AppEnvironment.swift`

- [ ] **Step 1: Initialize git and ignore Xcode build output**

```bash
cd /Users/shiyang/code/shortcut-launcher-mac
git init
```

Expected: `.git/` exists in `/Users/shiyang/code/shortcut-launcher-mac`

- [ ] **Step 2: Write `.gitignore` and README**

```gitignore
.DS_Store
DerivedData/
build/
*.xcworkspace
xcuserdata/
```

```markdown
# ShortcutLauncher

Native macOS shortcut lookup app.
```

- [ ] **Step 3: Define the XcodeGen project**

```yaml
name: ShortcutLauncher
options:
  bundleIdPrefix: com.shiyang
targets:
  ShortcutLauncher:
    type: application
    platform: macOS
    deploymentTarget: "14.0"
    sources:
      - ShortcutLauncher
    resources:
      - ShortcutLauncher/Resources
    settings:
      base:
        PRODUCT_BUNDLE_IDENTIFIER: com.shiyang.shortcut-launcher
        GENERATE_INFOPLIST_FILE: YES
        INFOPLIST_KEY_LSUIElement: YES
  ShortcutLauncherTests:
    type: bundle.unit-test
    platform: macOS
    sources:
      - ShortcutLauncherTests
    dependencies:
      - target: ShortcutLauncher
```

- [ ] **Step 4: Generate the Xcode project**

Run: `cd /Users/shiyang/code/shortcut-launcher-mac && (command -v xcodegen || brew install xcodegen) && xcodegen generate`

Expected: `xcodegen` is available on `PATH`, then output includes `Generated project at /Users/shiyang/code/shortcut-launcher-mac/ShortcutLauncher.xcodeproj`

- [ ] **Step 5: Add the minimal app entrypoint**

```swift
import SwiftUI

@main
struct ShortcutLauncherApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        Settings { EmptyView() }
    }
}
```

```swift
import AppKit

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
    }
}
```

```swift
@MainActor
final class AppEnvironment: ObservableObject {
    let diagnosticsStore = DiagnosticsStore()
}
```

- [ ] **Step 6: Build the empty app target**

Run: `cd /Users/shiyang/code/shortcut-launcher-mac && xcodebuild -project ShortcutLauncher.xcodeproj -scheme ShortcutLauncher -configuration Debug -destination 'platform=macOS' build`

Expected: `** BUILD SUCCEEDED **`

- [ ] **Step 7: Commit the scaffold**

```bash
cd /Users/shiyang/code/shortcut-launcher-mac
git add .gitignore README.md project.yml ShortcutLauncher ShortcutLauncher.xcodeproj
git commit -m "chore: bootstrap mac app project"
```

### Task 2: Model Shortcut Records And Key Chords

**Files:**
- Create: `/Users/shiyang/code/shortcut-launcher-mac/ShortcutLauncher/Model/ShortcutRecord.swift`
- Create: `/Users/shiyang/code/shortcut-launcher-mac/ShortcutLauncher/Model/ShortcutSource.swift`
- Create: `/Users/shiyang/code/shortcut-launcher-mac/ShortcutLauncher/Model/ShortcutKeyChord.swift`
- Test: `/Users/shiyang/code/shortcut-launcher-mac/ShortcutLauncherTests/ShortcutKeyChordTests.swift`

- [ ] **Step 1: Write failing tests for chord parsing and glyph rendering**

```swift
func test_parses_modifier_synonyms() throws {
    let chord = try ShortcutKeyChord.parse("shift + cmd + 4")
    XCTAssertEqual(chord.displayString, "⇧⌘4")
}

func test_accepts_escape_and_option_synonyms() throws {
    let chord = try ShortcutKeyChord.parse("opt+esc")
    XCTAssertEqual(chord.displayString, "⌥⎋")
}

func test_accepts_control_and_return_synonyms() throws {
    let chord = try ShortcutKeyChord.parse("ctrl+enter")
    XCTAssertEqual(chord.displayString, "⌃↩")
}

func test_parses_punctuation_key_names() throws {
    let chord = try ShortcutKeyChord.parse("Command+Comma")
    XCTAssertEqual(chord.displayString, "⌘,")
}

func test_rejects_unknown_terminal_key() {
    XCTAssertThrowsError(try ShortcutKeyChord.parse("Command+Banana"))
}
```

- [ ] **Step 2: Run the tests to verify failure**

Run: `cd /Users/shiyang/code/shortcut-launcher-mac && xcodebuild test -project ShortcutLauncher.xcodeproj -scheme ShortcutLauncher -destination 'platform=macOS' -only-testing:ShortcutLauncherTests/ShortcutKeyChordTests`

Expected: test target fails because `ShortcutKeyChord` does not exist

- [ ] **Step 3: Implement the model types**

```swift
enum ShortcutSource: String {
    case builtin
    case user
}

struct ShortcutRecordDTO: Codable {
    let id: String
    let app: String
    let bundleID: String?
    let action: String
    let shortcut: String
    let tokens: [String]?
    let category: String?
}

struct ShortcutRecord: Equatable, Identifiable {
    let id: String
    let app: String
    let bundleID: String?
    let action: String
    let shortcut: String
    let tokens: [String]?
    let category: String?
    var source: ShortcutSource
}
```

```swift
enum Modifier: CaseIterable {
    case control
    case option
    case shift
    case command
    var glyph: String { /* ⌃ ⌥ ⇧ ⌘ */ }
}

struct ShortcutKeyChord: Equatable {
    let modifiers: [Modifier]
    let key: String
    var displayString: String { modifiers.map(\.glyph).joined() + keyGlyph }
    static func parse(_ raw: String) throws -> ShortcutKeyChord {
        /*
         accept case-insensitive synonyms:
         command/cmd/⌘, option/opt/alt/⌥, shift/⇧, control/ctrl/ctl/⌃
         accept terminal-key synonyms esc->Escape, enter->Return, del->Delete
         ignore surrounding whitespace around '+'
         require exactly one terminal key and zero or more modifiers
         normalize modifier order to Control, Option, Shift, Command
         support letters, digits, arrows, function keys, Space, Tab, Escape, Delete,
         ForwardDelete, Return, and punctuation keys from the spec
         map punctuation keys like Comma->"," and LeftBracket->"["
         */
    }
}
```

- [ ] **Step 4: Re-run the tests**

Run: `cd /Users/shiyang/code/shortcut-launcher-mac && xcodebuild test -project ShortcutLauncher.xcodeproj -scheme ShortcutLauncher -destination 'platform=macOS' -only-testing:ShortcutLauncherTests/ShortcutKeyChordTests`

Expected: `** TEST SUCCEEDED **`

- [ ] **Step 5: Commit**

```bash
cd /Users/shiyang/code/shortcut-launcher-mac
git add ShortcutLauncher/Model ShortcutLauncherTests/ShortcutKeyChordTests.swift
git commit -m "feat: add shortcut record and chord parsing"
```

### Task 3: Normalize Queries And Build Search Aliases

**Files:**
- Create: `/Users/shiyang/code/shortcut-launcher-mac/ShortcutLauncher/Search/QueryNormalizer.swift`
- Create: `/Users/shiyang/code/shortcut-launcher-mac/ShortcutLauncher/Search/ShortcutAliasBuilder.swift`
- Test: `/Users/shiyang/code/shortcut-launcher-mac/ShortcutLauncherTests/QueryNormalizerTests.swift`

- [ ] **Step 1: Write failing normalization tests**

```swift
func test_normalizes_full_width_and_punctuation() {
    XCTAssertEqual(QueryNormalizer.normalize("Ｃｍｄ+C"), "cmd c")
}

func test_normalizes_glyph_chord_query() {
    XCTAssertEqual(QueryNormalizer.normalize("⌘c"), "command c")
}

func test_builds_shortcut_aliases() throws {
    let record = ShortcutRecord(
        id: "finder.copy",
        app: "Finder",
        bundleID: "com.apple.finder",
        action: "Copy",
        shortcut: "Command+C",
        tokens: ["copy item"],
        category: nil,
        source: .builtin
    )

    let aliases = try ShortcutAliasBuilder.aliases(for: record)
    XCTAssertTrue(aliases.contains("command c"))
    XCTAssertTrue(aliases.contains("cmd c"))
    XCTAssertTrue(aliases.contains("⌘c"))
    XCTAssertTrue(aliases.contains("command+c"))
}
```

- [ ] **Step 2: Run the tests to confirm failure**

Run: `cd /Users/shiyang/code/shortcut-launcher-mac && xcodebuild test -project ShortcutLauncher.xcodeproj -scheme ShortcutLauncher -destination 'platform=macOS' -only-testing:ShortcutLauncherTests/QueryNormalizerTests`

Expected: FAIL because `QueryNormalizer` is undefined

- [ ] **Step 3: Implement normalization and alias generation**

```swift
enum QueryNormalizer {
    static func normalize(_ raw: String) -> String {
        /*
         apply Unicode NFKC
         lowercase Latin letters
         collapse repeated whitespace to one space and trim edges
         convert full-width ASCII letters and digits to half-width
         convert _, -, /, +, and repeated punctuation into whitespace
         preserve Hanzi characters
         convert modifier glyphs to words for search queries
         do not perform runtime Hanzi-to-pinyin transliteration
         */
    }
}

enum ShortcutAliasBuilder {
    static func aliases(for record: ShortcutRecord) throws -> [String] {
        /*
         normalize action, app, and optional tokens with the same normalizer
         parse record.shortcut through ShortcutKeyChord
         emit searchable shortcut aliases including:
         - command c
         - cmd c
         - ⌘c
         - command+c
         - normalized glyph-word variants
         include phrase aliases for multi-word tokens like "screen capture"
         */
    }
}
```

- [ ] **Step 4: Re-run the normalization tests**

Run: `cd /Users/shiyang/code/shortcut-launcher-mac && xcodebuild test -project ShortcutLauncher.xcodeproj -scheme ShortcutLauncher -destination 'platform=macOS' -only-testing:ShortcutLauncherTests/QueryNormalizerTests`

Expected: `** TEST SUCCEEDED **`

- [ ] **Step 5: Commit**

```bash
cd /Users/shiyang/code/shortcut-launcher-mac
git add ShortcutLauncher/Search ShortcutLauncherTests/QueryNormalizerTests.swift
git commit -m "feat: normalize search queries and shortcut aliases"
```

### Task 4: Load Built-In Data, Merge User Overrides, And Record Diagnostics

**Files:**
- Create: `/Users/shiyang/code/shortcut-launcher-mac/ShortcutLauncher/Data/RepositoryError.swift`
- Create: `/Users/shiyang/code/shortcut-launcher-mac/ShortcutLauncher/Data/DiagnosticEntry.swift`
- Create: `/Users/shiyang/code/shortcut-launcher-mac/ShortcutLauncher/Data/DiagnosticsStore.swift`
- Create: `/Users/shiyang/code/shortcut-launcher-mac/ShortcutLauncher/Data/ShortcutRepository.swift`
- Create: `/Users/shiyang/code/shortcut-launcher-mac/ShortcutLauncher/Resources/shortcuts.builtin.json`
- Test: `/Users/shiyang/code/shortcut-launcher-mac/ShortcutLauncherTests/ShortcutRepositoryTests.swift`

- [ ] **Step 1: Write failing repository tests**

```swift
func test_user_record_replaces_builtin_by_id() async throws {
    let repository = makeRepository(builtin: builtinJSON, user: userJSON)
    let records = try await repository.load()
    XCTAssertEqual(records.first(where: { $0.id == "finder.copy" })?.shortcut, "Command+Shift+C")
}

func test_invalid_user_json_keeps_previous_valid_index() async throws {
    let repository = makeRepository(builtin: builtinJSON, user: validUserJSON)
    _ = try await repository.load()
    repository.swapUserData(invalidJSON)

    let records = try await repository.reloadKeepingLastValid()

    XCTAssertEqual(records.count, 1)
    XCTAssertEqual(records.first?.id, "finder.copy")
}

func test_duplicate_ids_last_wins_and_logs() async throws {
    let repository = makeRepository(builtin: duplicateBuiltinJSON, user: nil)
    let records = try await repository.load()
    XCTAssertEqual(records.first(where: { $0.id == "finder.copy" })?.shortcut, "Command+Shift+C")
    XCTAssertTrue(repository.diagnosticsContain("duplicate id"))
}

func test_canonical_user_override_path_is_fixed() async throws {
    let repository = makeRepository(builtin: builtinJSON, user: nil)
    XCTAssertEqual(
        await repository.userOverrideURL().path,
        NSString(string: "~/Library/Application Support/com.shiyang.shortcut-launcher/shortcuts.user.json").expandingTildeInPath
    )
}

func test_valid_json_with_invalid_records_skips_only_bad_records_and_logs() async throws {
    let repository = makeRepository(builtin: builtinJSON, user: mixedValidityUserJSON)
    let records = try await repository.load()
    XCTAssertEqual(records.count, 2)
    XCTAssertTrue(repository.diagnosticsContain("invalid record"))
}
```

- [ ] **Step 2: Run the repository tests to verify failure**

Run: `cd /Users/shiyang/code/shortcut-launcher-mac && xcodebuild test -project ShortcutLauncher.xcodeproj -scheme ShortcutLauncher -destination 'platform=macOS' -only-testing:ShortcutLauncherTests/ShortcutRepositoryTests`

Expected: FAIL because repository types do not exist

- [ ] **Step 3: Implement repository and diagnostics**

```swift
enum RepositoryError: Error {
    case missingBuiltinResource
    case invalidJSON(String)
    case invalidRecord(String)
}

enum DiagnosticLevel: String {
    case info
    case warning
    case error
}

struct DiagnosticEntry: Identifiable, Equatable {
    let id: UUID
    let level: DiagnosticLevel
    let message: String
    let sourcePath: String?
    let recordIndex: Int?
}
```

```swift
@MainActor
final class DiagnosticsStore: ObservableObject {
    @Published private(set) var entries: [DiagnosticEntry] = []
    func record(_ entry: DiagnosticEntry) { entries.append(entry) }
    func contains(_ snippet: String) -> Bool { entries.contains { $0.message.contains(snippet) } }
}
```

```swift
protocol ShortcutResourceLoading {
    func builtinData() throws -> Data
    func userOverrideData() throws -> Data?
}

actor ShortcutRepository {
    func userOverrideURL() -> URL { /* ~/Library/Application Support/com.shiyang.shortcut-launcher/shortcuts.user.json */ }
    func load() async throws -> [ShortcutRecord] {
        /*
         resolve builtin bundle resource and the canonical user override path
         decode builtin JSON, then optional user JSON
         on invalid user JSON during reload: keep serving previous valid index and log one diagnostics error
         within each source file, resolve duplicate ids by last record wins
         validate required fields, optional tokens/category, and shortcut parsing
         if JSON is valid but individual records are invalid, skip only those records and log each skipped record
         merge builtin and user records by id with full-record user replacement
         attach source metadata in memory, never require source in JSON
         record diagnostics for duplicate ids, invalid records, and load timestamps
         */
    }
    func reloadKeepingLastValid() async throws -> [ShortcutRecord] { /* return last successful records when current user JSON is invalid */ }
}
```

- [ ] **Step 4: Add a small but real bundled dataset**

```json
[
  {
    "id": "finder.copy",
    "app": "Finder",
    "bundleID": "com.apple.finder",
    "action": "Copy",
    "shortcut": "Command+C",
    "tokens": ["copy item", "cmd c"]
  }
]
```

- [ ] **Step 5: Re-run the repository tests**

Run: `cd /Users/shiyang/code/shortcut-launcher-mac && xcodebuild test -project ShortcutLauncher.xcodeproj -scheme ShortcutLauncher -destination 'platform=macOS' -only-testing:ShortcutLauncherTests/ShortcutRepositoryTests`

Expected: `** TEST SUCCEEDED **`

- [ ] **Step 6: Commit**

```bash
cd /Users/shiyang/code/shortcut-launcher-mac
git add ShortcutLauncher/Data ShortcutLauncher/Resources/shortcuts.builtin.json ShortcutLauncherTests/ShortcutRepositoryTests.swift
git commit -m "feat: load bundled shortcuts and merge user overrides"
```

### Task 5: Implement Deterministic Search Scoring And Indexing

**Files:**
- Create: `/Users/shiyang/code/shortcut-launcher-mac/ShortcutLauncher/Search/SearchScorer.swift`
- Create: `/Users/shiyang/code/shortcut-launcher-mac/ShortcutLauncher/Search/SearchIndex.swift`
- Create: `/Users/shiyang/code/shortcut-launcher-mac/ShortcutLauncher/Search/SearchFixtures.swift`
- Test: `/Users/shiyang/code/shortcut-launcher-mac/ShortcutLauncherTests/SearchScorerTests.swift`
- Test: `/Users/shiyang/code/shortcut-launcher-mac/ShortcutLauncherTests/SearchIndexTests.swift`

- [ ] **Step 1: Write failing fixture-based ranking tests**

```swift
func test_fixture_query_safari_close_tab_prefers_safari() throws {
    let index = SearchFixtures.makeIndex()
    XCTAssertEqual(index.search("safari close tab").first?.id, "safari.close.tab")
}

func test_fixture_query_copy_prefers_exact_action_match() throws {
    let index = SearchFixtures.makeIndex()
    XCTAssertEqual(index.search("copy").first?.id, "finder.copy")
}

func test_fixture_query_jie_tu_prefers_screenshot_record() throws {
    let index = SearchFixtures.makeIndex()
    XCTAssertEqual(index.search("jie tu").first?.id, "macos.screenshot.area")
}

func test_fixture_query_screen_capture_prefers_phrase_alias() throws {
    let index = SearchFixtures.makeIndex()
    XCTAssertEqual(index.search("screen capture").first?.id, "macos.screenshot.area")
}

func test_fixture_query_shortcut_chord_matches_copy() throws {
    let index = SearchFixtures.makeIndex()
    XCTAssertEqual(index.search("⌘c").first?.id, "finder.copy")
}

func test_empty_query_returns_zero_results() throws {
    let index = SearchFixtures.makeIndex()
    XCTAssertTrue(index.search("").isEmpty)
}

func test_result_set_is_capped_at_twenty() throws {
    let index = SearchFixtures.makeLargeIndex()
    XCTAssertEqual(index.search("copy").count, 20)
}
```

- [ ] **Step 2: Run the scorer/index tests to verify failure**

Run: `cd /Users/shiyang/code/shortcut-launcher-mac && xcodebuild test -project ShortcutLauncher.xcodeproj -scheme ShortcutLauncher -destination 'platform=macOS' -only-testing:ShortcutLauncherTests/SearchScorerTests -only-testing:ShortcutLauncherTests/SearchIndexTests`

Expected: FAIL because `SearchIndex` and `SearchScorer` do not exist

- [ ] **Step 3: Implement the scorer**

```swift
struct SearchScore {
    let coverageCount: Int
    let totalScore: Double
    let actionSubtotal: Double
    let exactPrefixCount: Int
}

struct IndexedShortcut {
    let record: ShortcutRecord
    let actionTokens: [String]
    let appTokens: [String]
    let tokenAliases: [String]
    let shortcutAliases: [String]
    let phraseCandidates: [String]
}

struct SearchScorer {
    func score(query: String, document: IndexedShortcut) -> SearchScore {
        /*
         coverage count first
         field multipliers: action 1.00, shortcut 0.85, tokens 0.70, app 0.45
         base classes: exact 100, prefix 70, substring 45, fuzzy 25-gapPenalty with min 5
         fuzzy eligibility only when query token length >= 2 and final base score >= 15
         gapPenalty is capped at 20
         phrase candidates from action and authored multi-word tokens only participate in full-query phrase matching
         record eligibility requires at least one qualifying token match
         boosts: action phrase +20, token phrase +15, same-field-all-tokens +10, exact app+action +15
         tie-breakers: action subtotal, exact/prefix count, action length, app en_US_POSIX, action en_US_POSIX, id utf8
         */
    }
}
```

- [ ] **Step 4: Implement the in-memory index**

```swift
struct SearchIndex {
    let documents: [IndexedShortcut]
    func search(_ query: String, limit: Int = 20) -> [ShortcutRecord] {
        /*
         normalize query with QueryNormalizer
         return [] immediately for empty normalized query
         tokenize on whitespace
         score each IndexedShortcut with SearchScorer
         drop ineligible records with zero qualifying coverage
         sort by coverageCount desc, totalScore desc, actionSubtotal desc,
         exactPrefixCount desc, action length asc, app en_US_POSIX asc,
         action en_US_POSIX asc, id utf8 asc
         return at most limit records
         */
    }
}
```

- [ ] **Step 4a: Build the fixed integration fixture exactly from the spec**

```swift
enum SearchFixtures {
    static func records() -> [ShortcutRecord] {
        [
            ShortcutRecord(id: "finder.copy", app: "Finder", bundleID: "com.apple.finder", action: "Copy", shortcut: "Command+C", tokens: ["duplicate selection", "copy item"], category: nil, source: .builtin),
            ShortcutRecord(id: "notes.copy.link", app: "Notes", bundleID: "com.apple.notes", action: "Copy Link", shortcut: "Shift+Command+L", tokens: ["copy", "share link"], category: nil, source: .builtin),
            ShortcutRecord(id: "safari.close.tab", app: "Safari", bundleID: "com.apple.safari", action: "Close Tab", shortcut: "Command+W", tokens: ["close current tab"], category: nil, source: .builtin),
            ShortcutRecord(id: "chrome.close.tab", app: "Google Chrome", bundleID: "com.google.chrome", action: "Close Tab", shortcut: "Command+W", tokens: ["close current tab"], category: nil, source: .builtin),
            ShortcutRecord(id: "macos.screenshot.area", app: "macOS", bundleID: nil, action: "Capture Selected Area", shortcut: "Shift+Command+4", tokens: ["screenshot", "screen capture", "jie tu", "截图", "区域截图"], category: nil, source: .builtin),
            ShortcutRecord(id: "screen.studio.start.recording", app: "Screen Studio", bundleID: "com.screenstudio.app", action: "Start Recording", shortcut: "Control+Option+R", tokens: ["screen recorder", "record"], category: nil, source: .builtin)
        ]
    }
}
```

- [ ] **Step 5: Re-run the scorer/index tests**

Run: `cd /Users/shiyang/code/shortcut-launcher-mac && xcodebuild test -project ShortcutLauncher.xcodeproj -scheme ShortcutLauncher -destination 'platform=macOS' -only-testing:ShortcutLauncherTests/SearchScorerTests -only-testing:ShortcutLauncherTests/SearchIndexTests`

Expected: `** TEST SUCCEEDED **`

- [ ] **Step 6: Commit**

```bash
cd /Users/shiyang/code/shortcut-launcher-mac
git add ShortcutLauncher/Search ShortcutLauncherTests/SearchScorerTests.swift ShortcutLauncherTests/SearchIndexTests.swift
git commit -m "feat: implement deterministic shortcut search"
```

## Chunk 2: UI Shell, Hotkey Flow, Reloads, Diagnostics

Chunk 2 ends after Task 9.

### Task 6: Build Search State And SwiftUI Result Views

**Files:**
- Create: `/Users/shiyang/code/shortcut-launcher-mac/ShortcutLauncher/Features/Search/SearchViewModel.swift`
- Create: `/Users/shiyang/code/shortcut-launcher-mac/ShortcutLauncher/Features/Search/SearchView.swift`
- Create: `/Users/shiyang/code/shortcut-launcher-mac/ShortcutLauncher/Features/Search/SearchResultRowView.swift`
- Create: `/Users/shiyang/code/shortcut-launcher-mac/ShortcutLauncher/Features/Search/EmptyStateView.swift`
- Test: `/Users/shiyang/code/shortcut-launcher-mac/ShortcutLauncherTests/SearchViewModelTests.swift`

- [ ] **Step 1: Write failing view-model tests for selection and dismiss state**

```swift
func test_empty_query_has_no_selection() {
    let viewModel = SearchViewModel(index: .fixture)
    viewModel.updateQuery("")
    XCTAssertNil(viewModel.selectedID)
}

func test_arrow_keys_do_nothing_without_results() {
    let viewModel = SearchViewModel(index: .fixture)
    viewModel.updateQuery("zzz")
    viewModel.moveSelectionDown()
    XCTAssertNil(viewModel.selectedID)
}

func test_first_result_is_selected_for_non_empty_query() {
    let viewModel = SearchViewModel(index: .fixture)
    viewModel.updateQuery("copy")
    XCTAssertEqual(viewModel.selectedID, "finder.copy")
}

func test_selection_clamps_and_does_not_wrap() {
    let viewModel = SearchViewModel(index: .fixture)
    viewModel.updateQuery("copy")
    viewModel.moveSelectionUp()
    XCTAssertEqual(viewModel.selectedID, "finder.copy")
}

func test_return_is_a_no_op() {
    let viewModel = SearchViewModel(index: .fixture)
    viewModel.updateQuery("copy")
    let before = viewModel.selectedID
    viewModel.handleReturn()
    XCTAssertEqual(viewModel.selectedID, before)
}

func test_reload_falls_back_to_first_result_when_selected_id_disappears() async {
    let viewModel = SearchViewModel(index: .fixture)
    viewModel.updateQuery("copy")
    await viewModel.applyReload(newIndex: .fixtureWithoutFinderCopy)
    XCTAssertEqual(viewModel.selectedID, "notes.copy.link")
}
```

- [ ] **Step 2: Run the view-model tests to confirm failure**

Run: `cd /Users/shiyang/code/shortcut-launcher-mac && xcodebuild test -project ShortcutLauncher.xcodeproj -scheme ShortcutLauncher -only-testing:ShortcutLauncherTests/SearchViewModelTests`

Expected: FAIL because `SearchViewModel` does not exist

- [ ] **Step 3: Implement the view model and views**

```swift
@MainActor
final class SearchViewModel: ObservableObject {
    @Published var query = ""
    @Published private(set) var results: [ShortcutRecord] = []
    @Published private(set) var selectedID: String?
    func updateQuery(_ query: String) { /* recompute results, first-result selection when non-empty */ }
    func moveSelectionDown() { /* clamp, no-op with no results */ }
    func moveSelectionUp() { /* clamp, no-op with no results */ }
    func handleReturn() { /* intentionally no-op */ }
    func resetForDismiss() { /* clear query and selection */ }
    func applyReload(newIndex: SearchIndex) {
        /* preserve query, rerun search, preserve selected id when possible,
           otherwise select the first result if any */
    }
}
```

```swift
struct SearchView: View {
    @ObservedObject var viewModel: SearchViewModel
    @FocusState private var queryFocused: Bool
    var body: some View {
        /*
         use @FocusState for the text field and bind to a focus request published by the panel controller
         empty-state view for empty query
         render result rows in a ScrollView/List constrained to 8-row height
         selected row may show aliases
         route arrow keys with .onMoveCommand while the text field remains first responder
         route Return to viewModel.handleReturn()
         route Escape to a dismiss closure from SearchPanelController
         */
    }
}
```

- [ ] **Step 4: Re-run the view-model tests**

Run: `cd /Users/shiyang/code/shortcut-launcher-mac && xcodebuild test -project ShortcutLauncher.xcodeproj -scheme ShortcutLauncher -destination 'platform=macOS' -only-testing:ShortcutLauncherTests/SearchViewModelTests`

Expected: `** TEST SUCCEEDED **`

- [ ] **Step 5: Commit**

```bash
cd /Users/shiyang/code/shortcut-launcher-mac
git add ShortcutLauncher/Features/Search ShortcutLauncherTests/SearchViewModelTests.swift
git commit -m "feat: add search view model and result list UI"
```

### Task 7: Wire The Menu Bar, Panel, Focus, And Hotkey Toggle

**Files:**
- Create: `/Users/shiyang/code/shortcut-launcher-mac/ShortcutLauncher/App/MenuBarController.swift`
- Create: `/Users/shiyang/code/shortcut-launcher-mac/ShortcutLauncher/App/SearchPanelController.swift`
- Create: `/Users/shiyang/code/shortcut-launcher-mac/ShortcutLauncher/App/HotkeyManager.swift`
- Modify: `/Users/shiyang/code/shortcut-launcher-mac/ShortcutLauncher/App/AppDelegate.swift`
- Modify: `/Users/shiyang/code/shortcut-launcher-mac/ShortcutLauncher/ShortcutLauncherApp.swift`

- [ ] **Step 1: Add a menu bar shell and fallback commands**

```swift
final class MenuBarController: NSObject {
    func makeStatusItem(open: @escaping () -> Void, diagnostics: @escaping () -> Void) {
        /*
         create NSStatusItem
         menu entries exactly: Open Search, Diagnostics, Quit
         keep status item alive for the app lifetime
         */
    }
}
```

- [ ] **Step 2: Add the panel controller**

```swift
final class SearchPanelController: NSObject, NSWindowDelegate {
    func toggle() { /* hidden->show, visible->hide */ }
    func show() {
        /*
         call viewModel.resetForDismiss() before presenting so each open starts fresh
         if frontmost app is fullscreen, open in that fullscreen Space
         otherwise choose the display containing the mouse pointer
         fall back to main display when mouse location is unavailable
         center NSPanel in visible frame
         make it key, focus the query field, and avoid Space switching
         */
    }
    func hide() { /* close panel, call viewModel.resetForDismiss(), then restorePreviousFrontmostApp() */ }
    func handleEscape() { hide() }
    func capturePreviousFrontmostApp() { /* remember NSRunningApplication.current frontmost app before activation */ }
    func restorePreviousFrontmostApp() { /* best-effort activate previous app on dismiss */ }
    func windowDidResignKey(_ notification: Notification) { hide() }
}
```

Panel configuration checklist:

- `NSPanel` with nonactivating style disabled so it can become key
- `isFloatingPanel = true`
- `level = .statusBar`
- `collectionBehavior` includes `.canJoinAllSpaces`, `.fullScreenAuxiliary`, `.transient`
- `hidesOnDeactivate = false` because dismissal is explicit on resign-key
- window delegate handles `windowDidResignKey`
- hide path calls `restorePreviousFrontmostApp()`

- [ ] **Step 3: Add the Carbon hotkey manager**

```swift
final class HotkeyManager {
    func registerToggle(handler: @escaping () -> Void) throws {
        /*
         register Option+Space via RegisterEventHotKey
         record diagnostics for registration failed, registered but never triggered,
         and trigger received but panel activation failed
         if registration fails on first launch, trigger a foreground NSAlert and leave menu-bar Open Search usable
         mirror the same error state in the Diagnostics menu flow
         */
    }
}
```

- [ ] **Step 4: Build and manually verify show/hide flow**

Run: `cd /Users/shiyang/code/shortcut-launcher-mac && xcodebuild -project ShortcutLauncher.xcodeproj -scheme ShortcutLauncher -configuration Debug -destination 'platform=macOS' build`

Expected: `** BUILD SUCCEEDED **`

- [ ] **Step 5: Commit**

```bash
cd /Users/shiyang/code/shortcut-launcher-mac
git add ShortcutLauncher/App ShortcutLauncher/ShortcutLauncherApp.swift
git commit -m "feat: add menu bar shell and global search panel"
```

### Task 8: Add Reload Watching And Diagnostics UI

**Files:**
- Create: `/Users/shiyang/code/shortcut-launcher-mac/ShortcutLauncher/Data/UserOverrideWatcher.swift`
- Create: `/Users/shiyang/code/shortcut-launcher-mac/ShortcutLauncher/Features/Diagnostics/DiagnosticsView.swift`
- Modify: `/Users/shiyang/code/shortcut-launcher-mac/ShortcutLauncher/Data/ShortcutRepository.swift`
- Modify: `/Users/shiyang/code/shortcut-launcher-mac/ShortcutLauncher/Features/Search/SearchViewModel.swift`

- [ ] **Step 1: Write a failing reload-preservation test**

```swift
func test_reload_preserves_query_and_selected_id_when_still_present() async throws {
    let viewModel = SearchViewModel(index: .fixture)
    viewModel.updateQuery("copy")
    let selected = viewModel.selectedID
    await viewModel.applyReload(newIndex: .fixture)
    XCTAssertEqual(viewModel.selectedID, selected)
}

func test_reload_with_invalid_json_keeps_previous_results() async throws {
    let coordinator = ReloadCoordinator.fixture
    let before = try await coordinator.currentResults("copy")
    try await coordinator.applyInvalidUserJSON()
    let after = try await coordinator.currentResults("copy")
    XCTAssertEqual(after, before)
}

func test_delete_user_file_reverts_to_builtin_records() async throws {
    let coordinator = ReloadCoordinator.fixture
    try await coordinator.deleteUserFile()
    XCTAssertTrue(try await coordinator.currentResults("copy").contains(where: { $0.id == "finder.copy" }))
}
```

- [ ] **Step 2: Run the reload-preservation test to verify failure**

Run: `cd /Users/shiyang/code/shortcut-launcher-mac && xcodebuild test -project ShortcutLauncher.xcodeproj -scheme ShortcutLauncher -only-testing:ShortcutLauncherTests/SearchViewModelTests/test_reload_preserves_query_and_selected_id_when_still_present`

Expected: FAIL because reload behavior is not implemented

- [ ] **Step 3: Implement file watching and diagnostics presentation**

```swift
final class UserOverrideWatcher {
    func start(url: URL, onChange: @escaping () -> Void) {
        /*
         watch the parent directory for write/rename/delete
         debounce events by 300ms
         coalesce overlapping reload requests
         */
    }
}

actor ReloadCoordinator {
    func applyInvalidUserJSON() async throws { /* watcher-triggered reload keeps previous valid index */ }
    func deleteUserFile() async throws { /* watcher-triggered reload falls back to builtin-only */ }
}
```

```swift
struct DiagnosticsView: View {
    @ObservedObject var store: DiagnosticsStore
    var body: some View {
        /*
         show hotkey registration state
         last trigger timestamp
         last panel activation failure
         resolved user file path
         last load timestamp
         loaded/skipped record counts
         parse and validation errors with source file and index
         */
    }
}
```

- [ ] **Step 4: Re-run the targeted test and full suite**

Run: `cd /Users/shiyang/code/shortcut-launcher-mac && xcodebuild test -project ShortcutLauncher.xcodeproj -scheme ShortcutLauncher -destination 'platform=macOS'`

Expected: `** TEST SUCCEEDED **`

- [ ] **Step 5: Commit**

```bash
cd /Users/shiyang/code/shortcut-launcher-mac
git add ShortcutLauncher/Data/UserOverrideWatcher.swift ShortcutLauncher/Features/Diagnostics ShortcutLauncher/Features/Search/SearchViewModel.swift ShortcutLauncher/Data/ShortcutRepository.swift ShortcutLauncherTests/SearchViewModelTests.swift
git commit -m "feat: add diagnostics and live override reloads"
```

### Task 9: Final Manual Verification And Developer Docs

**Files:**
- Modify: `/Users/shiyang/code/shortcut-launcher-mac/README.md`

- [ ] **Step 1: Document local setup and user override path**

```markdown
## Development

- Generate the project with `xcodegen generate`
- Build with `xcodebuild -project ShortcutLauncher.xcodeproj -scheme ShortcutLauncher build`
- User overrides live at `~/Library/Application Support/com.shiyang.shortcut-launcher/shortcuts.user.json`
```

- [ ] **Step 2: Run the full automated suite**

Run: `cd /Users/shiyang/code/shortcut-launcher-mac && xcodebuild test -project ShortcutLauncher.xcodeproj -scheme ShortcutLauncher -destination 'platform=macOS'`

Expected: `** TEST SUCCEEDED **`

- [ ] **Step 3: Run the MVP manual checklist**

Run these checks:
- Launch the app and confirm the menu bar item appears
- Press `Option + Space` to show and hide the panel
- Type `copy`, `⌘c`, `jie tu`, and `safari close tab`
- Confirm `Esc`, click-outside, and resign-key all dismiss the panel
- Edit the user override file and confirm query and selection survive a valid reload
- Save invalid JSON and confirm the previous valid index keeps serving results
- Measure hotkey-to-panel-visible p95 under 150ms across 100 invocations
- Measure query-to-visible-results p95 under 50ms across 100 query updates on a 5,000-record dataset
- Put another app in fullscreen on a different display than the mouse pointer and confirm the panel opens in that fullscreen Space

Expected: every spec acceptance item is covered without crashes

- [ ] **Step 4: Commit**

```bash
cd /Users/shiyang/code/shortcut-launcher-mac
git add README.md
git commit -m "docs: add development and verification guide"
```
