# Acting on the test audit — design

**Date:** 2026-12-06
**Status:** In progress
**Sign-off:** pending
**Size:** about 40 lines of non-test code: `StarterFile.create` (about 15) in
`Packages/TaflCore/Sources/TaflCore/Settings/StarterFile.swift`, its call in
`Tafl/Settings/SettingsActions.swift` (about 5), one CI step (about 8), and `TaflCore.swift`
deleted (3). The rest is tests, about 250 lines added and 350 removed.

## Mandate

- **Goal.** Close the three test gaps that a test audit of 2026-11-28 found where Tafl meets the
  outside world: the guard that keeps Tafl from overwriting the user's config file, the rule that
  ties the memory file's format to `WindowMemory.fileVersion`, and a launch check in CI. Cut the
  dead, duplicated and wording-pinned tests the audit named. Nothing changes for a user.
- **Done when.**
  1. The starter-file write lives in TaflCore as `StarterFile.create(at:table:)`, and Settings
     calls it. Its tests show that it refuses an existing file (left byte-identical), an existing
     symlink and a dangling symlink (each link left as it was), and that it creates a missing
     directory. With `.withoutOverwriting` removed, the refusal tests fail.
  2. One test pins the encoded `Action` and `NamedPlacement` raw values and the memory file's key
     names against `WindowMemory.fileVersion == 1`. If they change, it fails with a message that
     says when to bump `fileVersion`.
  3. CI runs the built Release `Tafl -TaflCheckAccessibility` right after "Verify the app" and
     passes only on exit status 0 or 1. The step's script, run on a stand-in that ends on a
     signal, fails.
  4. `SmokeTests.bundleIdentifier` and the unused `TaflCore.bundleID` are deleted.
  5. `DisplayTransferTests` has one table test of `DisplayTransfer.carried`. The 13 copies of its
     numbers in `WindowMemoryTests` (`restore*`) and `DisplayChangeRulesTests`
     (`aRememberedFrame*`) are cut to at most two wiring tests in each file. The engine's
     end-to-end tests stay.
  6. The small cleanups are made: `ConfigParserTests.badEscapeInList` no longer pins
     TOMLDecoder's text; `FakePlatformTests.failureMessages` becomes a `FailureKind` test of
     distinct categories that keeps one row with the app name; the two pairs of engine tests that
     run one scenario are each merged into one; the `SystemClock` test leaves `FakePlatformTests`.
  7. Both package suites, `scripts/lint-tests`, the script tests and the Debug and Release builds
     pass, and CI is green on the pull request.
- **May touch.** This repository only: `Packages/TaflCore` (`Sources/TaflCore/Settings/StarterFile.swift`,
  `Sources/TaflCore/TaflCore.swift`, and tests under `Tests/TaflCoreTests`),
  `Tafl/Settings/SettingsActions.swift`, `.github/workflows/ci.yml`, `AGENTS.md` (the
  `fileVersion` rule), and records under `docs/superpowers/`. Not `scripts/release`,
  `scripts/tests/test-release-dry-run` (an open pull request changes it), `CHANGELOG.md` or any
  other repository.
- **Increments.** One.
- **Dependencies.** None.
- **Pre-authorised actions.** None.
- **Decisions I expect to make without you.**
  1. Which carry cases stay as wiring tests: in each file the exact case on an unchanged display
     and one mapped case, beside the tests that are not copies (a missing display, the step aside
     for a window macOS restored). A number asserted in a copy that has no row in the `carried`
     table gets one before the copy goes.
  2. Where a test that moves or merges lands: a merged engine test keeps every assertion of both
     and takes the wider test's name; the `FailureKind` and `SystemClock` tests get files named
     after their source files.
  3. If the launch check on the runner reports anything but 0 or 1, I find out why and fix the
     cause; I don't widen the accepted statuses.
  4. If a later macOS makes `.withoutOverwriting` follow a dangling symlink, the dangling-link test
     fails, and `StarterFile.create` writes through `open(2)` with `O_CREAT | O_EXCL` instead.
  5. Codex is out of usage until 2026-12-10. At the plan checkpoint `sp-architect` reviews in its
     place; the pull request opens marked `[no Codex review]`, and the pre-merge review is retried
     hourly for up to 24 hours.

## Decisions made without you

1. **The spec review.** Codex's spec review (xreview `xr-1796520004-0cda0e8b`) ended unavailable:
   Codex is out of usage. `sp-architect` reviewed the spec in its place, cold. To reverse: rerun
   the spec review with Codex after 2026-12-10 and act on its findings as a spec change.

## Background

The audit read `main` at `e1757b6`, which is still `main` today. Its findings this change acts on:

- **The config file.** Tafl promises never to write the user's `~/.config/tafl/config.toml`,
  which may be a symlink, apart from a starter file when none exists. The only write is in the app
  target (`SettingsActions.createStarterFile`), which has no test target. Dropping
  `.withoutOverwriting`, or an atomic write, which replaces a symlink with a regular file, would
  pass CI and overwrite the user's file.
- **The memory format.** `MemoryStore` refuses a file of another `fileVersion` and moves aside a
  same-version file it can't decode. A new or renamed `Action` or `NamedPlacement` case, stored in
  a placed record, makes an older Tafl move the file aside and lose every remembered frame. The
  rule to bump `fileVersion` is written in `AGENTS.md` and checked nowhere.
- **The launch.** CI builds and verifies the app but never runs it.
- **Dead and duplicated tests.** `SmokeTests.bundleIdentifier` compares the literal that
  `TaflCore.bundleID` defines, and nothing reads that constant (the app has its own; the shipped
  identifier is checked by `scripts/verify-app` and its test). `DisplayTransfer.carried` has no
  test of its own, and its numbers are asserted twice, in `WindowMemoryTests` and
  `DisplayChangeRulesTests`. `badEscapeInList` pins TOMLDecoder's wording; `failureMessages`
  copies every message and category literally and sits in `FakePlatformTests`, which it does not
  test; two pairs of engine tests run the same scenario.

Left alone on purpose: a shared contract test for the fake and the real platform (the audit defers
it to the next contract change), the release dry-run's speed (an open pull request), and the tests
the audit judged worth keeping (the gated engine race tests, the dead-key constant pin).

## Design

### The starter file

`StarterFile.create(at url: URL, table: KeyboardLayoutTable) throws` creates `url`'s directory
with its intermediates and writes `StarterFile.text(table:)` to `url` with `.withoutOverwriting`,
which refuses anything already at the path, a link included, at the moment of the write. On
macOS 27 it refuses a dangling symlink too and leaves its destination uncreated (checked with a
probe script on 2026-12-06).
`SettingsActions.createStarterFile` calls it and keeps its log lines, its error text and its
callback. TaflCore stays on Foundation.

Tests in `StarterFileTests`, each in its own temporary directory:

- an existing file: `create` throws, and the file's bytes are unchanged;
- a symlink to an existing file: `create` throws, the link still points where it did, and its
  target's bytes are unchanged;
- a dangling symlink: `create` throws, the link is unchanged, and its destination still does not
  exist;
- a missing directory: `create` makes it and writes exactly `StarterFile.text(table:)`.

### The memory format

One test pins, beside `WindowMemory.fileVersion == 1`: the raw values of `Action.allCases`, the
raw values of `NamedPlacement.allCases`, and the set of key paths in the JSON of a memory with
every optional field set. Its failure message: a change an older Tafl can't decode (a new or
renamed case, a renamed or newly required key) bumps `fileVersion`, then the list is updated; a
new optional key only updates the list. `AGENTS.md`'s rule names the test.

### The launch check

A CI step, "Start the built app", after "Verify the app":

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
- `DisplayTransferTests` gains a table test of `carried` with these rows: an unchanged display, a
  Dock or menu-bar change, a move, a move with less reserved space, a change of size, a frame
  partly off the screen, and a record without the display frame. The copies in the two other
  files are then cut as Decision 1 says.
- `badEscapeInList` asserts the line and `!failure.message.contains("must be")`, as `badEscape`
  does.
- `failureMessages` becomes `FailureKindTests`: every case's category is non-empty, the
  categories are distinct and equal `FailureKind.categories`, and `notResponding`'s message
  carries the app name.
- `aQuitAppIsForgotten` and `aQuitAppIsForgottenByTheOwner` become one test that asserts memory
  and the owner. `aNewWindowWithADestroyedWindowsIDStartsFresh` and
  `aDestroyedWindowIsForgottenAndANewWindowWithItsIDIsPlacedAtCreation` become one test that
  reuses the ID through an action and through creation.
- `systemClockMeasuresFromCreation` moves unchanged to `TaflClockTests`.

## Testing

- Focused: `StarterFileTests`, the memory-format test, `DisplayTransferTests`, `WindowMemoryTests`,
  `DisplayChangeRulesTests`, `ConfigParserTests`, `FailureKindTests`, `WindowEngineTests`.
- Revert checks: removing `.withoutOverwriting` fails the refusal tests; renaming an `Action` raw
  value fails the memory-format test; breaking a branch of `carried` fails its table; the CI
  script fails on the SIGABRT stand-in.
- Before the pull request: both package suites, `scripts/lint-tests` and `scripts/tests/test-lint-tests`,
  the changelog unittest, Debug and Release builds, `scripts/verify-app` and the launch check on
  the Release build, and `scripts/tests/test-verify-app`.
- No `CHANGELOG.md` entry: nothing changes for users.
