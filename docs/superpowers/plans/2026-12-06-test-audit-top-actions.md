# Acting on the Test Audit Implementation Plan

**Status:** Implemented — [PR #6](https://github.com/michaelrigart/tafl/pull/6). Completed: do not run it again. Codex was out of usage at the plan checkpoint (xreview `xr-1796580027-9563b702`); `sp-architect` approved the plan in its place in round 2.

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** The starter-file write moves into TaflCore with tests of its refusals, a test pins the memory file's format to `WindowMemory.fileVersion`, CI starts the built app, and the dead and duplicated tests the audit named are cut.

**Architecture:** One increment. One small API (`StarterFile.create(at:table:)`) and one CI step; the rest is tests.

**Tech Stack:** Swift 6, Swift Testing, SwiftPM, GitHub Actions (bash).

**Spec:** `docs/superpowers/specs/2026-12-06-test-audit-top-actions-design.md`. Read its Mandate and Design before any task.

## Global Constraints

- **Commands.** Run every `swift test` outside the agent sandbox (SwiftPM's nested `sandbox-exec` fails inside it), prefixed with `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer`. A focused run is `swift test --package-path Packages/TaflCore --filter <SuiteOrTest>`; filter by a suite type or a test function's name (many files hold top-level `@Test` functions with no suite of the file's name), and check that the run reports a non-zero test count. Run `scripts/lint-tests` after any test edit. Never run the full suite; the controller does.
- **TaflCore** imports only Foundation, Synchronization and TOMLDecoder.
- **Tests wait only through TaflTestSupport** (`AGENTS.md`); `scripts/lint-tests` checks it.
- **Style.** Swift Testing (`import Testing`, `@Test`), names that read as a sentence, as in the neighbouring tests. No explanatory comments beyond what the file already does.
- **Revert checks.** Each task lists them: make the change, run the focused test, see it fail, restore exactly, see it pass. Report each with the failing output's key line. A revert-check edit outside the task's files is never left in place.
- **Files.** Touch only the task's files. Never `scripts/release`, `scripts/tests/test-release-dry-run`, `CHANGELOG.md`, `MemoryStore.swift` or `MemoryKeeper.swift` (except a revert check, restored).
- **Commits.** Implementers do not commit; the controller commits each task on its own, imperative mood, no agent attribution.
- **Public repository:** no machine-specific paths or personal details in any committed file.

## Review Focus

Task 1 touches a safety boundary (the guard on the user's config file) and gets a per-task review. The other tasks get the controller's check. No task's output is called by a later task.

## Execution order

Batch 1: Tasks 1 and 2 (disjoint files; Task 2 runs no Swift). Then Tasks 3, 4 and 5 one at a time: they share the TaflCore test target, so one task's half-written file would break another's build.

---

### Task 1: The starter-file write in TaflCore

**Depends on:** none.

**Files:**
- Modify: `Packages/TaflCore/Sources/TaflCore/Settings/StarterFile.swift`
- Modify: `Packages/TaflCore/Tests/TaflCoreTests/StarterFileTests.swift`
- Modify: `Tafl/Settings/SettingsActions.swift`

- [ ] **Step 1: Write the failing tests** in `StarterFileTests`, each in its own temporary directory (`FileManager.default.temporaryDirectory` plus a UUID; removed with `defer`), with `table: .usANSI`:
  - `createRefusesAnExistingFileAndLeavesItAsItWas`: write `existing` bytes to `config.toml`; `#expect(throws: (any Error).self)` from `StarterFile.create`; the file's bytes are still `existing`.
  - `createRefusesASymlinkToAFileAndLeavesBothAsTheyWere`: a file `dotfiles.toml` with known bytes and a symlink `config.toml` to it; `create` throws; `destinationOfSymbolicLink(atPath:)` of the link is unchanged and the target's bytes are unchanged.
  - `createRefusesADanglingSymlinkAndCreatesNothingAtItsDestination`: a symlink `config.toml` to `missing.toml` in the same, existing directory; `create` throws; the link's destination is unchanged and `missing.toml` does not exist (`fileExists(atPath:)` false).
  - `createMakesAMissingDirectoryAndWritesTheStarterText`: `create` at `<tmp>/a/b/config.toml`; the file exists and its text equals `StarterFile.text(table: .usANSI)`.
- [ ] **Step 2:** run `--filter StarterFileTests`; expect a compile failure (`create` does not exist).
- [ ] **Step 3: Implement** in `StarterFile`:

```swift
    /// Writes the starter file at `url`, creating its directory. `.withoutOverwriting` refuses
    /// anything already at `url`, a symbolic link included, dangling or not, at the moment of the
    /// write.
    public static func create(at url: URL, table: KeyboardLayoutTable) throws {
        try FileManager.default.createDirectory(
            at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(text(table: table).utf8).write(to: url, options: .withoutOverwriting)
    }
```

- [ ] **Step 4:** In `SettingsActions.createStarterFile`, replace the `createDirectory` and `write` calls with `try StarterFile.create(at: configURL, table: table())`. Keep the log lines, the error text and `onStarterFileCreated()`. Change its doc comment to: `/// Writes only where nothing exists: \`StarterFile.create\` refuses an existing file or link, even if one appeared since Settings last looked.`
- [ ] **Step 5:** run `--filter StarterFileTests`; all pass.
- [ ] **Step 6: Revert check.** Replace `.withoutOverwriting` with `[]` in `create`; the three refusal tests fail; restore.
- [ ] **Step 7:** `scripts/lint-tests` passes. The app target is built by the controller later; check by reading that `SettingsActions.swift` still compiles in your head (no unused `FileManager` call left, `table()` still used).

### Task 2: Start the built app in CI

**Depends on:** none.

**Files:**
- Modify: `.github/workflows/ci.yml`

- [ ] **Step 1:** After the "Verify the app" step, add:

```yaml
      - name: Start the built app
        timeout-minutes: 1
        run: |
          status=0
          build/dd.noindex/Build/Products/Release/Tafl.app/Contents/MacOS/Tafl -TaflCheckAccessibility || status=$?
          if [ "$status" -gt 1 ]; then echo "Tafl exited with status $status instead of starting"; exit 1; fi
```

- [ ] **Step 2: Check the script by hand.** In `$TMPDIR`, make three executable stand-ins: one `exit 0`, one `exit 1`, one `kill -ABRT $$`. Extract the step's `run` block from `ci.yml` (not a retyped copy), replace the binary path with each stand-in's path, and run it with `bash -e`. Expect exit statuses 0, 0 and 1, and the "instead of starting" line only for the third. Report the three statuses.
- [ ] **Step 3:** `mise exec -- actionlint .github/workflows/ci.yml` passes (the repository pins actionlint in `mise.toml`).

### Task 3: Pin the memory file's format to its version

**Depends on:** none.

**Files:**
- Modify: `Packages/TaflCore/Tests/TaflCoreTests/MemoryStoreTests.swift`
- Modify: `AGENTS.md` (the `fileVersion` rule under "Rules an agent gets wrong")

- [ ] **Step 1: Write the test** `theFileFormatIsPinnedToItsVersion` in `MemoryStoreTests`:
  - `#expect(WindowMemory.fileVersion == 1)`.
  - `Set(Action.allCases.map(\.rawValue))` and `Set(NamedPlacement.allCases.map(\.rawValue))` each equal a set literal of today's raw values, copied from `Action.swift` and `NamedPlacement.swift`.
  - Save a memory through `MemoryStore(fileURL: file).save(...)`, starting from `sampleMemory()`, then read the file's bytes back.
  - Decode the bytes with `JSONDecoder` into a private `JSONValue` enum (`object([String: JSONValue])`, `array([JSONValue])`, `string`, `number(Double)`, `bool`, `null`) whose `init(from:)` uses a single-value container and tries `Bool` before `Double`, then `String`, then `[JSONValue]`, then `[String: JSONValue]`, then `decodeNil`. (`JSONSerialization` with `as?` casts lets `1` pass as a bool.)
  - Walk it into a `Set<String>` of `"<path>: <type>"`, where a path joins keys with `.` and writes an array as `[]` (so `placed[].record.action: string`), every element of an array contributes (a union), and the root is `""`. Types: `object`, `array`, `string`, `number`, `bool`.
  - Every optional property of the Codable types `WindowMemory.swift` defines (`PlacedRecord`, `RestoreRecord`, `StoredFrame`, `RecordedFrame`) and the memory's own optional keys must appear in the set at least once. If one is missing, set it on the local copy of the memory in this test (never edit `sampleMemory()`).
  - Compare against a set literal of today's paths and types.
  - Declare the message once as `let message: Comment = "..."` (typed `Comment`: a `String` variable does not convert) and pass it to all four `#expect`s: `fileVersion`, both raw-value sets and the paths. The likeliest change is a new `Action` case, and its failure must carry the guidance too.
  - Message (one string): "The memory file's format changed. A new key must be decoded only if present, so older files still load; then update this list, with no bump. A new or renamed Action or NamedPlacement case, a removed or renamed key an older Tafl requires, or a changed type or encoding can't be decoded by an older Tafl: bump WindowMemory.fileVersion. A bump first needs MemoryStore to read or move aside the version before, because today it refuses it and Tafl then stops saving window memory."
- [ ] **Step 2:** Fill the expected literals by running the test once and copying what it reports, then read every line of the list against the Codable types in `WindowMemory.swift` and `Display`'s, so the list is checked, not only copied. Run `--filter MemoryStoreTests`; all pass.
- [ ] **Step 3: Revert checks**, each restored:
  - rename one `Action` raw value (e.g. `case leftHalf = "left-half-x"`, or the case's raw string): fails;
  - rename `savedAt`'s coding key in `WindowMemory`'s `CodingKeys` (`case savedAt = "savedDate"`): fails;
  - in `MemoryStore.save`, add `encoder.dateEncodingStrategy = .iso8601`: fails.
- [ ] **Step 4:** In `AGENTS.md`, replace the bullet that begins "A memory change an older reader can't decode" with:

```markdown
- A memory change an older reader can't decode (a new or renamed `Action` or `NamedPlacement`
  case, a removed or renamed key it requires, a changed type or encoding) must bump
  `WindowMemory.fileVersion`. A bump first needs `MemoryStore` to read or move aside the version
  before: today it refuses it, and Tafl then stops saving window memory. A new key is decoded only
  if present and needs no bump. `MemoryStoreTests.theFileFormatIsPinnedToItsVersion` fails on any
  change to the file's keys, their JSON types or the stored case names.
```

- [ ] **Step 5:** `scripts/lint-tests` passes.

### Task 4: One table for the carry rule

**Depends on:** none.

**Files:**
- Modify: `Packages/TaflCore/Tests/TaflCoreTests/DisplayTransferTests.swift`
- Modify: `Packages/TaflCore/Tests/TaflCoreTests/WindowMemoryTests.swift`
- Modify: `Packages/TaflCore/Tests/TaflCoreTests/DisplayChangeRulesTests.swift`

- [ ] **Step 1: Add the table** to `DisplayTransferTests`: a parameterised `@Test(arguments:)` of `DisplayTransfer.carried(frame, recordedDisplay:, recordedVisible:, to:)`, each case named so a failure says which row (match the parameterised style in `FrameWriterTests`). `B` is the fixture `displayB` (frame and visible frame `1000,0,2000,1550`), `A` is `displayA` (frame `0,0,1000,800`, visible `v`). Rows (frame; recorded display frame; recorded visible frame; display now → expected):
  1. unchanged: `1200,150,800,600`; B's; B's; `B` → `1200,150,800,600`
  2. the Dock appeared: `100,100,400,300`; A's; `v`; A with visible `100,25,900,775` → `100,100,400,300`
  3. the menu bar grew and the Dock moved: `1200,150,800,600`; B's; B's; B with visible `1000,60,1900,1490` → `1200,150,800,600`
  4. moved: `1500,100,400,300`; B's; B's; B with frame and visible `-2000,0,2000,1550` → `-1500,100,400,300`
  5. moved and lost some reserved space: as 4, visible `-2000,40,2000,1510` → `-1500,100,400,300`
  6. changed size: `1500,100,400,300`; B's; B's; frame and visible `1000,0,1000,775` → `1250,50,200,150`
  7. partly off an unchanged display: `2700,100,400,300`; B's; B's; `B` → `2700,100,400,300`
  8. partly off a moved display: `2900,100,400,300`; B's; B's; frame and visible `-5000,0,2000,1550` → `-3100,100,400,300`
  9. partly off a resized display: `2800,100,400,300`; B's; B's; frame and visible `1000,0,1000,775` → `1900,50,200,150`
  10. no recorded display frame, visible frame unchanged: `100,100,400,300`; nil; `v`; `A` → `100,100,400,300`
  11. no recorded display frame, the Dock appeared: `100,100,400,300`; nil; `v`; A with visible `100,25,900,775` → `190,100,360,300`
- [ ] **Step 2: Pin the quarter threshold.** Two of the copies deleted below are the only tests of a frame exactly a quarter on screen. Add to `aFrameWithLessThanAQuarterOnScreenIsPulledOn`: `#expect(DisplayTransfer.keptOnScreen(rect(900, 100, 400, 300), on: only, among: [only]) == rect(900, 100, 400, 300))` (100 of its 400 points on `v`). `--filter DisplayTransferTests` passes.
- [ ] **Step 3: Delete the copies**, and only these:
  - `WindowMemoryTests`: `restoreFollowsADisplayThatMoved`, `restoreAfterTheMenuBarGrewAndTheDockMovedIsExact`, `restoreFollowsADisplayThatMovedAndKeepsAFramePartlyOffScreen`, `restoreMappedOntoADisplayThatChangedResolutionKeepsAFramePartlyOffScreen`, `restoreFollowsADisplayThatMovedAndLostSomeReservedSpace`, `restoreFromARecordWithoutTheDisplayFrameGoesByTheVisibleFrame`, `restoreOnAnUnchangedDisplayIsExactEvenPartlyOffScreen`.
  - `DisplayChangeRulesTests`: `aRememberedFrameFollowsADisplayThatMovedAndStaysPartlyOffScreen`, `aRememberedFrameMappedForAChangedResolutionStaysPartlyOffScreen`.
  - Keep helpers still used (`movedB()`, `recorded(_:on:)`); delete a helper only if nothing uses it any more.
  - Before deleting each, confirm its asserted numbers are a row above; if one is not, add the row first (spec Decision 1).
- [ ] **Step 4:** `--filter "DisplayTransferTests|WindowMemoryTests|DisplayChangeRulesTests"` passes.
- [ ] **Step 5: Revert checks**, each restored:
  - in `DisplayTransfer.carried`, make the same-size branch return `frame` untranslated: the table fails (rows 4, 5, 8);
  - remove the `keptOnScreen` call in `WindowMemory.restoreTarget` (return `(frame, target)`): `restoreOfAFrameMostlyOffEveryDisplayIsKeptOnScreen` fails;
  - in `DisplayChangeRules`, use `frame` instead of `kept`: `aRememberedFrameMostlyOffTheDisplayIsKeptOnScreen` fails;
  - in `DisplayTransfer.keptOnScreen`, change `onScreen >= area * minimumOnScreen` to `>`: the quarter case fails (x becomes 600).
- [ ] **Step 6:** `scripts/lint-tests` passes.

### Task 5: The small cleanups

**Depends on:** none.

**Files:**
- Delete: `Packages/TaflCore/Tests/TaflCoreTests/SmokeTests.swift`, `Packages/TaflCore/Sources/TaflCore/TaflCore.swift`
- Modify: `Packages/TaflCore/Tests/TaflCoreTests/ConfigParserTests.swift`
- Modify: `Packages/TaflCore/Tests/TaflCoreTests/FakePlatformTests.swift`
- Create: `Packages/TaflCore/Tests/TaflCoreTests/FailureKindTests.swift`, `Packages/TaflCore/Tests/TaflCoreTests/TaflClockTests.swift`
- Modify: `Packages/TaflCore/Tests/TaflCoreTests/WindowEngineTests.swift`

- [ ] **Step 1:** `git rm` the two files. Confirm with `git grep -n "TaflCore\.bundleID\|enum TaflCore" -- Packages Tafl` that nothing else used them (the plans under `docs/` may still mention it; leave them).
- [ ] **Step 2:** In `badEscapeInList`, replace `#expect(failure.message == "Illegal escape character 'q'.")` with `#expect(!failure.message.contains("must be"))`, as `badEscape` does. Keep the line assertion.
- [ ] **Step 3:** Remove `failureMessages` from `FakePlatformTests` and create `FailureKindTests.swift`:

```swift
import Testing
@testable import TaflCore

struct FailureKindTests {
    @Test func categoriesAreDistinctAndCarryNoAppName() {
        let app = "Safari"
        let kinds: [FailureKind] = [
            .noWindow, .notResponding(app: app), .sizeRefused(app: app), .cannotMove, .fullscreen,
            .movedDuringPlacement, .noDisplayThatWay, .permissionMissing,
        ]
        let categories = kinds.map(\.category)
        #expect(categories.allSatisfy { !$0.isEmpty && !$0.contains(app) })
        #expect(Set(categories).count == kinds.count)
        #expect(Set(categories) == FailureKind.categories)
        #expect(FailureKind.notResponding(app: app).message.contains(app))
    }
}
```

  Revert check: make `notResponding`'s category `"not-responding-\(app)"` in `FailureKind.swift` (binding the associated value): the test fails; restore.
- [ ] **Step 4:** Move `systemClockMeasuresFromCreation` unchanged from `FakePlatformTests` to a new `TaflClockTests.swift` (with `import Testing` and `@testable import TaflCore`, as a top-level `@Test` as it was).
- [ ] **Step 5:** Merge the quit pair in `WindowEngineTests`: replace `aQuitAppIsForgotten` (where it is) with the body below and delete `aQuitAppIsForgottenByTheOwner`:

```swift
@Test(.timeLimit(.minutes(1))) func aQuitAppIsForgotten() async {
    let rig = await Rig(windows: [window(1, frame: start)])
    await rig.engine.start(config: config())
    await rig.engine.perform(.rightHalf)
    #expect(await rig.isTouched())
    #expect(await !rig.engine.memory.read().placed.isEmpty)
    await rig.emit(.appQuit(pid: 100))
    await rig.quiescent()
    let after = await rig.engine.memory.read()
    #expect(after.placed.isEmpty)
    #expect(after.lastKnown.isEmpty)
    #expect(await !rig.engine.owner.knows(handle))
    #expect(await !rig.isTouched())
}
```

- [ ] **Step 6:** Run `--filter "ConfigParserTests|FailureKindTests|aQuitAppIsForgotten|systemClockMeasuresFromCreation"`; all pass, with a non-zero count that includes `aQuitAppIsForgotten` and `systemClockMeasuresFromCreation`. `scripts/lint-tests` passes.

---

## Controller: before the final review

- [ ] Full suites: `swift test --package-path Packages/TaflCore` and `--package-path Packages/TaflPlatform27`; record passed/total.
- [ ] `scripts/lint-tests`, `scripts/tests/test-lint-tests`, the changelog unittest.
- [ ] `mise exec -- xcodegen generate`; Debug and Release builds, ad hoc (`CODE_SIGN_IDENTITY=- DEVELOPMENT_TEAM=`), into `build/dd.noindex`.
- [ ] `scripts/verify-app` on the Release app; `scripts/tests/test-verify-app <Release> <Debug>`.
- [ ] The CI step's script against the real Release binary: status 0 or 1.
- [ ] `change-facts main...test/audit-top-actions`; compare with the spec's size.

## Controller: after the pull request opens

- [ ] CI is green on the pull request (done-when 7), and the "Start the built app" step on the `xcode-27` runner exited 0 or 1 (spec Decision 3 if not).
