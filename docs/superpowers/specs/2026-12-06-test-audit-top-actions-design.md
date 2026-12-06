# Acting on the test audit — design

**Date:** 2026-12-06
**Status:** Implemented — [PR #6](https://github.com/michaelrigart/tafl/pull/6)
**Sign-off:** Michael, 2026-12-06: "looks good, I follow your recommendations" (the `MemoryStore` bump path stays out of scope)
**Size:** about 40 lines of non-test code: `StarterFile.create` (about 15) in
`Packages/TaflCore/Sources/TaflCore/Settings/StarterFile.swift`, its call in
`Tafl/Settings/SettingsActions.swift` (about 5), one CI step (about 10), and `TaflCore.swift`
deleted (3). The rest is tests, about 250 lines added and 300 removed.

## Mandate

- **Goal.** Close the three test gaps that a test audit of 2026-11-28 found where Tafl meets the
  outside world: the guard that keeps Tafl from overwriting the user's config file, the rule that
  ties the memory file's format to `WindowMemory.fileVersion`, and a launch check in CI. Cut the
  dead, duplicated and wording-pinned tests the audit named. Nothing changes for a user.
- **Done when.**
  1. The starter-file write lives in TaflCore as `StarterFile.create(at:table:)`, and Settings
     calls it. Its tests show that it refuses an existing file (left byte-identical), a symlink
     to an existing file and a dangling symlink whose destination's directory exists (each link
     left as it was, the dangling one's destination still absent), and that it creates a missing
     directory. With `.withoutOverwriting` removed, each refusal test fails.
  2. One test pins, against `WindowMemory.fileVersion == 1`, the raw values of `Action` and
     `NamedPlacement` and every key path of the memory file with its JSON type, written through
     `MemoryStore.save`. If any of them changes, it fails with a message that says what the change
     needs. `AGENTS.md`'s `fileVersion` rule says the same and names the test.
  3. CI runs the built Release `Tafl -TaflCheckAccessibility` right after "Verify the app", with a
     one-minute timeout, and passes only on exit status 0 or 1. The step's script fails on a
     stand-in that ends on SIGABRT and passes on stand-ins that exit 0 and 1.
  4. `SmokeTests.bundleIdentifier` and the unused `TaflCore.bundleID` are deleted.
  5. `DisplayTransferTests` has one table test of `DisplayTransfer.carried`, and the nine copies
     of its cases named under "Dead and duplicated tests" are deleted; the tests named there as
     kept stay.
  6. The small cleanups are made: `ConfigParserTests.badEscapeInList` no longer pins
     TOMLDecoder's text; `FakePlatformTests.failureMessages` becomes `FailureKindTests`, which
     checks the categories are distinct and carry no app name; `aQuitAppIsForgotten` and
     `aQuitAppIsForgottenByTheOwner` are one test; the `SystemClock` test leaves
     `FakePlatformTests`.
  7. Both package suites, `scripts/lint-tests`, `scripts/tests/test-lint-tests`, the changelog
     unittest and `scripts/tests/test-verify-app` pass, the Debug and Release builds succeed, and
     CI is green on the pull request. `scripts/tests/test-release-dry-run` is not run: this change
     does not touch the release, and an open pull request is changing that test.
- **May touch.** This repository only: `Packages/TaflCore` (`Sources/TaflCore/Settings/StarterFile.swift`,
  `Sources/TaflCore/TaflCore.swift`, and tests under `Tests/TaflCoreTests`),
  `Tafl/Settings/SettingsActions.swift`, `.github/workflows/ci.yml`, `AGENTS.md` (the
  `fileVersion` rule), and records under `docs/superpowers/`. Not `scripts/release`,
  `scripts/tests/test-release-dry-run`, `CHANGELOG.md`, `MemoryStore` or `MemoryKeeper`, or any
  other repository.
- **Increments.** One.
- **Dependencies.** None.
- **Pre-authorised actions.** None.
- **Decisions I expect to make without you.**
  1. If a number asserted in a deleted copy has no row in the `carried` table, it gets one before
     the copy goes.
  2. The merged quit test keeps every assertion of both and is named `aQuitAppIsForgotten`; the
     `FailureKind` and `SystemClock` tests go in files named after their source files.
  3. If the launch check on the runner reports anything but 0 or 1, I find out why and fix the
     cause; I don't widen the accepted statuses or the timeout.
  4. If a later macOS makes `.withoutOverwriting` follow a dangling symlink, the dangling-link test
     fails, and `StarterFile.create` writes through `open(2)` with `O_CREAT | O_EXCL` instead.
  5. If Codex is still out of usage at the plan or pre-merge checkpoint, I take the cross-review
     route for an outage: `sp-architect` stands in, and the pull request opens marked
     `[no Codex review]` with the pre-merge review retried.

## Decisions made without you

1. **The spec review.** Codex's spec review (xreview `xr-1796520004-0cda0e8b`) ended unavailable:
   Codex is out of usage. `sp-architect` reviewed the spec in its place, cold, and approved it in
   round 2 after its round-1 findings were fixed. To reverse: rerun the spec review with Codex
   after 2026-12-10 and act on its findings as a spec change.
2. **The plan review.** Codex's plan review (xreview `xr-1796580027-9563b702`) also ended
   unavailable. `sp-architect` reviews the plan in its place, cold, and execution starts once it
   approves. To reverse: rerun the plan review with Codex after 2026-12-10.

## Background

The audit read `main` at `e1757b6`, which is still `main` today. Its findings this change acts on:

- **The config file.** Tafl promises never to write the user's `~/.config/tafl/config.toml`,
  which may be a symlink, apart from a starter file when none exists. The only write is in the app
  target (`SettingsActions.createStarterFile`), which has no test target. Dropping
  `.withoutOverwriting` would pass CI and overwrite the user's file.
- **The memory format.** `MemoryStore` refuses a file of another `fileVersion` and moves aside a
  same-version file it can't decode. A new or renamed `Action` or `NamedPlacement` case, stored in
  a placed record, makes an older Tafl move the file aside and lose every remembered frame. The
  rule to bump `fileVersion` is written in `AGENTS.md` and checked nowhere.
- **The launch.** CI builds and verifies the app but never runs it.
- **Dead and duplicated tests.** `SmokeTests.bundleIdentifier` compares the literal that
  `TaflCore.bundleID` defines, and nothing reads that constant (the app has its own; the shipped
  identifier is checked by `scripts/verify-app` and its test). `DisplayTransfer.carried` has no
  test of its own, and its cases are asserted again in `WindowMemoryTests` and
  `DisplayChangeRulesTests`. `badEscapeInList` pins TOMLDecoder's wording; `failureMessages`
  copies every message and category literally and sits in `FakePlatformTests`, which it does not
  test; two engine tests run the same quit scenario and check different stores.

Left alone on purpose:

- a shared contract test for the fake and the real platform (the audit defers it to the next
  contract change);
- the release dry-run's speed (an open pull request);
- the tests the audit judged worth keeping (the gated engine race tests, the dead-key constant
  pin);
- the second engine pair the audit named (`aNewWindowWithADestroyedWindowsIDStartsFresh` and
  `aDestroyedWindowIsForgottenAndANewWindowWithItsIDIsPlacedAtCreation`): they run two different
  scenarios (an action without a layout; a layout, a failed read and placement at creation), so a
  merged test would only hide which path broke;
- what a `fileVersion` bump costs today: `MemoryStore.load` refuses every other version, older
  ones included, and `MemoryKeeper` then stops saving, so after a bump an upgraded Tafl would keep
  no window memory until the user deleted the file. The memory-format test and `AGENTS.md` say so;
  making `MemoryStore` read or move aside the version before is its own change.

## Design

### The starter file

`StarterFile.create(at url: URL, table: KeyboardLayoutTable) throws` creates `url`'s directory
with its intermediates and writes `StarterFile.text(table:)` to `url` with `.withoutOverwriting`,
which refuses anything already at the path, a link included, at the moment of the write. On
macOS 27 it refuses a dangling symlink too and leaves its destination uncreated (checked with a
probe script on 2026-12-06). `SettingsActions.createStarterFile` calls it and keeps its log lines,
its error text and its callback. TaflCore stays on Foundation.

Tests in `StarterFileTests`, each in its own temporary directory:

- an existing file: `create` throws, and the file's bytes are unchanged;
- a symlink to an existing file: `create` throws, the link still points where it did, and its
  target's bytes are unchanged;
- a dangling symlink to a missing file in an existing directory: `create` throws, the link is
  unchanged, and its destination still does not exist. (A destination whose directory is missing
  would make a plain write fail too, so the test would pass without the guard.)
- a missing directory: `create` makes it and writes exactly `StarterFile.text(table:)`.

### The memory format

One test in `MemoryStoreTests` saves, through `MemoryStore.save` in a temporary directory, a
memory in which every collection has an entry and every optional field is set, with stable window
handles. It pins, beside `WindowMemory.fileVersion == 1`:

- the raw values of `Action.allCases` and of `NamedPlacement.allCases`;
- every key path in the saved JSON, with arrays collapsed to one element, each with its JSON type
  (object, array, string, number or bool). The file is read into a small JSON value type that
  decodes a bool before a number, because `JSONSerialization`'s `as?` casts let `1` pass as a bool
  and `true` as a number.

Its failure message says what the change needs:

- A new key is decoded only if present (as `displayFrame`, `recorded` and `savedAt` are), so files
  written before it still load; it needs no bump, only the list.
- A new or renamed case, a removed or renamed key that an older Tafl requires, or a changed type
  or encoding is a change an older Tafl can't decode, and the rule says to bump `fileVersion`. A bump first needs
  `MemoryStore` to read or move aside the version before: today it refuses it, and Tafl then stops
  saving window memory.

`AGENTS.md`'s rule is rewritten to say the same and to name the test.

### The launch check

A CI step, "Start the built app", after "Verify the app", with `timeout-minutes: 1`:

```sh
status=0
build/dd.noindex/Build/Products/Release/Tafl.app/Contents/MacOS/Tafl -TaflCheckAccessibility || status=$?
if [ "$status" -gt 1 ]; then echo "Tafl exited with status $status instead of starting"; exit 1; fi
```

`-TaflCheckAccessibility` exits 0 or 1 before NSApplication starts. The check therefore catches a
binary that does not load (a dyld or linking failure) or crashes before `main` runs its first line.
It does not catch a crash in the app delegate or `CompositionRoot`; a full launch on the runner
would show the onboarding window and need a timed kill. The step's script is checked by hand
against stand-ins that exit 0, exit 1 and end on SIGABRT.

### Dead and duplicated tests

- `SmokeTests.swift` and `TaflCore.swift` are deleted.
- `DisplayTransferTests` gains a table test of `carried` with these rows: an unchanged display,
  the Dock appearing, the menu bar growing with the Dock moving, a move, a move with less reserved
  space, a change of size, a frame partly off an unchanged display, a frame partly off a moved
  display, a frame partly off a resized display, and a record without the display frame (exact on
  an unchanged visible frame, mapped after a Dock change).
- Then these copies are deleted:
  - in `WindowMemoryTests`: `restoreFollowsADisplayThatMoved`,
    `restoreAfterTheMenuBarGrewAndTheDockMovedIsExact`,
    `restoreFollowsADisplayThatMovedAndKeepsAFramePartlyOffScreen`,
    `restoreMappedOntoADisplayThatChangedResolutionKeepsAFramePartlyOffScreen`,
    `restoreFollowsADisplayThatMovedAndLostSomeReservedSpace`,
    `restoreFromARecordWithoutTheDisplayFrameGoesByTheVisibleFrame` and
    `restoreOnAnUnchangedDisplayIsExactEvenPartlyOffScreen`;
  - in `DisplayChangeRulesTests`: `aRememberedFrameFollowsADisplayThatMovedAndStaysPartlyOffScreen`
    and `aRememberedFrameMappedForAChangedResolutionStaysPartlyOffScreen`.
- These stay, as wiring tests and tests of their own rules:
  - in `WindowMemoryTests`: `restoreStaysOnItsDisplayWhenConnected` (the home display wins),
    `restoreAfterTheDockAppearedOnItsDisplayIsExact` (the recorded display frame reaches
    `carried`), `restoreFollowsADisplayThatChangedResolution` (the mapped case),
    `restoreOfAFrameMostlyOffEveryDisplayIsKeptOnScreen` (the pull is applied),
    `restoreMapsAMissingDisplay`, `restoreMappedOntoTheCurrentDisplayKeepsAFramePartlyOffScreen`
    and `restoreFromAFileFollowsAnArrangementThatChangedSinceTheSave`;
  - in `DisplayChangeRulesTests`: `aRememberedFrameIsExactAfterTheDockChangedOnItsDisplay`,
    `aRememberedFrameIsMappedWhenItsDisplayChangedResolution`,
    `aRememberedFrameMostlyOffTheDisplayIsKeptOnScreen` (the pull is applied), `rememberedSetup`
    and `rememberedSetupStepsAsideForAWindowMacOSRestored`;
  - the engine's end-to-end tests.
- `badEscapeInList` asserts the line and `!failure.message.contains("must be")`, as `badEscape`
  does.
- `failureMessages` becomes `FailureKindTests`. It builds every case, with `notResponding` and
  `sizeRefused` given an app name, and checks that each category is non-empty and contains no app
  name, that the categories are distinct and equal `FailureKind.categories`, and that
  `notResponding`'s message carries the app name.
- `aQuitAppIsForgotten` and `aQuitAppIsForgottenByTheOwner` become one test that asserts memory
  and the owner.
- `systemClockMeasuresFromCreation` moves unchanged to `TaflClockTests`.

## Testing

- Focused: `StarterFileTests`, `MemoryStoreTests`, `DisplayTransferTests`, `WindowMemoryTests`,
  `DisplayChangeRulesTests`, `ConfigParserTests`, `FailureKindTests`, `TaflClockTests`,
  `WindowEngineTests`.
- Revert checks: removing `.withoutOverwriting` fails each refusal test; renaming an `Action` raw
  value, renaming a key and switching the date encoding to `.iso8601` each fail the memory-format test; breaking
  a branch of `carried` fails its table; removing either `keptOnScreen` call fails its kept pull
  test; a category that includes the app name fails `FailureKindTests`; the CI script fails on the
  SIGABRT stand-in.
- Before the pull request: everything done-when 7 names, plus `scripts/verify-app` and the launch
  check on the Release build.
- No `CHANGELOG.md` entry: nothing changes for users.
