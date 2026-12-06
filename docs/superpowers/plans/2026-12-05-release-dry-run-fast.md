# One Real Build in the Release Dry-Run Suite (Tafl Port) Implementation Plan

**Status:** Implemented — [PR #5](https://github.com/michaelrigart/tafl/pull/5). Completed: do not run it again.

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Tafl's `scripts/tests/test-release-dry-run` does one real signed build instead of seven: scenarios c, d, d2 and i run on the fast build, behind a guard `xcodebuild` that fails any `--fast` scenario reaching a real build.

**Architecture:** A port, not a reimplementation. The change is Muninn's commit `152f59e776ba5126df9f33731ab69705fefd1c91` to `scripts/tests/test-release-dry-run`, passed through the rename below and applied to Tafl's suite.

**Tech Stack:** bash 3.2, git, the suite's stub `gh` and `xcodebuild`; `scripts/release` (unchanged).

**Spec (canonical):** Muninn's `docs/superpowers/specs/2026-12-05-deletion-path-tests-design.md`, [on Muninn's `main`](https://github.com/michaelrigart/muninn/blob/main/docs/superpowers/specs/2026-12-05-deletion-path-tests-design.md) once Muninn's [PR #9](https://github.com/michaelrigart/muninn/pull/9) merges, [as signed](https://github.com/michaelrigart/muninn/blob/bde820fac287a5951ad72f35161f04742af6724e/docs/superpowers/specs/2026-12-05-deletion-path-tests-design.md) at `bde820fac287a5951ad72f35161f04742af6724e`. This is its increment I4 (section 5, "The ports"); section 4 holds the behaviour. This plan lists only Tafl's differences.

**Source (`M`):** `152f59e776ba5126df9f33731ab69705fefd1c91` on Muninn's `test/launch-recovery-probe` (PR #9), "Run four release scenarios on the fast build behind a real-build guard". It changes only `scripts/tests/test-release-dry-run`. It carries the same patch as `8c48a0cc4cbee60e30f5369ace427ff601eb8601`, which a reworded commit message earlier on that branch replaced. Every command below reads two shell variables the implementer sets first: `M`, that full SHA, and `MUNINN`, the path of a Muninn checkout that has it. `git -C "$MUNINN" cat-file -e "${M}^{commit}"` must succeed before any step runs.

## Tafl's differences

Recon diffed Tafl's suite against Muninn's at `M~1`, and Tafl's `scripts/release` against Muninn's at `M~1`, each after the rename.

- **`scripts/release`:** identical after the rename. The fast stub, the guard and the build step behave the same in both repositories.
- **The suite, where the port touches it** (the stubs, `new_scenario`, `run_release`, scenarios c, d, d2 and i): identical after the rename. Muninn's patch, renamed, applies with line offsets only (-9 before scenario c, -12 from it on). Its one app-specific line is a context line in d2 (`built="$clone/build/release/Muninn-$v.zip"`), which the rename turns into Tafl's.
- **The suite, elsewhere:** scenario a checks Tafl's zap and cask (exactly the window memory and the preferences, no `.config`, `quarantine` or `xattr`) instead of Muninn's `zap_is_settings_only` helper and its four cases, and its section check names Tafl's changelog entry. The port does not touch either; both stay in scenario a, the one real build.
- **No assertion moves** (spec decision 2): the four scenarios assert tags, pull requests, assets, checksums and the cask, as in Muninn; none reads the built app's signature.

## Global Constraints

- **May change:** `scripts/tests/test-release-dry-run` and this plan. `scripts/release`, CI, `CHANGELOG.md` and every other file stay as they are.
- **Rename:** `sed -e 's/muninn/tafl/g' -e 's/Muninn/Tafl/g'`.
- **Muninn is read-only:** read `M` with `git -C "$MUNINN" show "$M" -- <path>`; never edit, commit, check out or fetch in `$MUNINN`.
- **Port through a file:** `git show` writes to `$TMPDIR` first, and `sed` and `git apply` run only if it succeeded.
- **Commands:** the suite needs Xcode and a code-signing identity for the team: `scripts/release` checks for one (`has_team_identity`) in every scenario that gets past its first checks, and scenario a signs with it. Run the suite outside the agent sandbox, from the checkout's root, prefixed with `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer`; a failure inside the sandbox says nothing about the code or the identity.
- **Measurement files** live in the checkout's ignored `build/` folder (`build/xcb-count/` and `build/xcb-count.log`), by absolute path: the agent sandbox and an unsandboxed shell can name different `$TMPDIR` folders, and `new_scenario` copies only tracked and not-ignored files into its scenario clones, never `build/`.
- **An unusable identity** (spec decision 3) is read from the suite itself: Task 1's run refuses with `no valid code-signing identity for team`, or stops in scenario a on a signing error (a failed build leaves no zip, and `set -e` ends the suite at scenario a's `zipinfo` with no summary line). Then no other scenario has run, so no count and no revert check means anything: Task 2 still runs and is committed, and Task 1 and Task 3 Steps 1 to 3 go into the PR's check by hand, each with its exact command and expected result.
- **Bash 3.2** in the test script: no `mapfile`, associative arrays, `${x,,}` or `|&`.
- **No `CHANGELOG.md` entry:** nothing changes for users.
- **Public repository:** no personal details or machine-specific paths in any committed file. No agent attribution in commits.

## Review Focus

1. **A `--fast` scenario reaching a real build** is caught: the guard fails the case by name (Task 3, revert check).
2. **A call's own stub prefix wins over the guard:** `$fast_build` in the four moved scenarios and `$failing_build` in `afterpush` run after a `--fast` `new_scenario` (Task 3, the full run).
3. **A scenario without `--fast` gets the base `PATH` back:** the restore runs in every scenario without `--fast` that follows a `--fast` one (`checks` after `dry-scope`, `xcode` after `branch-exists`, the `land-*` and `untagged-*` scenarios), but each of them stops before the build or puts its own failing stub first, so no result depends on it. It is Muninn's line verbatim, and Task 2 Step 2's exactness check is its check here.
4. **Only scenario a builds:** the counting shim of Tasks 1 and 3 records seven real builds before and one after.

---

### Task 1: Baseline

**Depends on:** none. It runs before Task 2, on the start point's suite.

**Files:** none committed (`build/` is ignored).

- [x] **Step 1: Make a counting shim:** `build/xcb-count/xcodebuild`, executable, that appends its arguments as one line to the checkout's `build/xcb-count.log` (by absolute path) and then runs `exec /usr/bin/xcodebuild "$@"`. Empty the log.
- [x] **Step 2: Run the suite** on the unchanged suite, outside the sandbox, from the checkout's root:
  `PATH="$PWD/build/xcb-count:$PATH" DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer /usr/bin/time -p scripts/tests/test-release-dry-run`
  Expected: `<n> of <n> cases passed`, exit 0. Keep the result line and the `real` seconds.
- [x] **Step 3: Count the real builds:** the log's lines other than `-version`. Expected: 7 (scenario a, c3 and its rerun, d and its resume, d2, i).

### Task 2: Port Muninn's change

**Depends on:** Task 1 (the baseline runs on the unchanged suite).

**Files:**
- Modify: `scripts/tests/test-release-dry-run` (at the start point: `export PATH="$bin:$PATH"` at line 266, `fast_build` at 289, `new_scenario` at 306, `run_release` at 417; scenarios c at 704, d at 746, d2 at 790, i at 1197)

**Interfaces:**
- Consumes: `$fast_build`, `new_scenario <name> [--fast]`, `run_release`, `fail`, `$STUB_DIR`, `$dir`.
- Produces: `$base_path`, `$fast_guard`.

- [x] **Step 1: Apply the renamed patch.**
  `git -C "$MUNINN" show "$M" -- scripts/tests/test-release-dry-run >"$TMPDIR/port.diff"`, then, only if that succeeded, `sed -e 's/muninn/tafl/g' -e 's/Muninn/Tafl/g' "$TMPDIR/port.diff" >"$TMPDIR/port-tafl.diff"` and `git apply "$TMPDIR/port-tafl.diff"`. Expected: every hunk applies; `git diff --stat` shows `scripts/tests/test-release-dry-run` only, 35 insertions and 13 deletions.
- [x] **Step 2: Check the port is exact.** Diff Muninn's suite at `M~1` against Tafl's at the start point, and Muninn's at `M` against Tafl's working copy, each after the rename, through files in `$TMPDIR` (process substitution fails inside the sandbox). Expected: ignoring the hunk headers' line numbers, the two diffs list the same lines (only the differences above), so the port added nothing and dropped nothing.
- [x] **Step 3: Syntax.** `/bin/bash -n scripts/tests/test-release-dry-run`. Expected: exit 0.
- [x] **Step 4: Commit** the script: "Run four release scenarios on the fast build behind a real-build guard".

### Task 3: Verify

**Depends on:** Task 2.

**Files:** none (Step 3 edits and restores the script without committing).

- [x] **Step 1: Run the suite** with the counting shim, outside the sandbox, from the checkout's root, after emptying the log:
  `PATH="$PWD/build/xcb-count:$PATH" DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer /usr/bin/time -p scripts/tests/test-release-dry-run`
  Expected: `<n> of <n> cases passed` with the same `<n>` as Task 1, exit 0; keep the `real` seconds for the PR.
- [x] **Step 2: Count the real builds** as in Task 1 Step 3. Expected: 1 (scenario a).
- [x] **Step 3: Revert check.** Drop the prefix `PATH="$fast_build:$PATH" ` from d's first `run_release` (`publish`: the call right after `new_scenario publish --fast` and its two git lines) and run the suite the same way. Expected: `FAIL publish: a --fast scenario reached a real build` and a non-zero exit. No summary line follows: with no build, no tag is pushed, and `set -e` stops the suite at d's tag lookup. Restore with `git checkout -- scripts/tests/test-release-dry-run`; `git diff --exit-code` passes.
- [x] **Step 4: Status.** Nothing else to commit in this task; the final pre-merge commit sets this plan's Status.

## Results (2026-12-06)

| Run | Result | `real` seconds | Real builds |
|---|---|---|---|
| Task 1, the start point's suite | `476 of 476 cases passed`, exit 0 | 434.16 | 7 |
| Task 3 Step 1, the ported suite | `476 of 476 cases passed`, exit 0 | 291.99 | 1 |
| Task 3 Step 3, the revert check | `FAIL publish: a --fast scenario reached a real build`, exit 128, no summary line | — | — |

Task 2: the renamed patch applied in full (35 insertions, 13 deletions, only lines that gain `--fast`, the prefix or the comment's new wording removed); the before and after diffs against Muninn list the same 30 lines; `bash -n` passes. The signing identity was usable, so no step went to the check by hand.

## Decisions made without you

1. **Who reviewed this plan.** The cross-model plan review was unavailable on 2026-12-06, so an independent model review stood in and reviewed this plan cold. It asked for changes in two rounds and approved the third. Reverse by running the cross-model plan review once it is available.
