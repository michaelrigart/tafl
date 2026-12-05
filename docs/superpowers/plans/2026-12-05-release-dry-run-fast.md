# One Real Build in the Release Dry-Run Suite (Tafl Port) Implementation Plan

**Status:** In progress — PR #5

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Tafl's `scripts/tests/test-release-dry-run` does one real signed build instead of seven: scenarios c, d, d2 and i run on the fast build, behind a guard `xcodebuild` that fails any `--fast` scenario reaching a real build.

**Architecture:** A port, not a reimplementation. The change is Muninn's commit `8c48a0cc4cbee60e30f5369ace427ff601eb8601` to `scripts/tests/test-release-dry-run`, passed through the rename below and applied to Tafl's suite.

**Tech Stack:** bash 3.2, git, the suite's stub `gh` and `xcodebuild`; `scripts/release` (unchanged).

**Spec (canonical):** Muninn's `docs/superpowers/specs/2026-12-05-deletion-path-tests-design.md`, [on the forge](https://github.com/michaelrigart/muninn/blob/test/launch-recovery-probe/docs/superpowers/specs/2026-12-05-deletion-path-tests-design.md) (the same path on `main` once Muninn's [PR #9](https://github.com/michaelrigart/muninn/pull/9) merges), signed at `bde820fac287a5951ad72f35161f04742af6724e`. This is its increment I4 (section 5, "The ports"); section 4 holds the behaviour. This plan lists only Tafl's differences.

**Source (`M`):** `8c48a0cc4cbee60e30f5369ace427ff601eb8601` on Muninn's `test/launch-recovery-probe`. It changes only `scripts/tests/test-release-dry-run`. Every command below reads two shell variables the implementer sets first: `M`, that full SHA, and `MUNINN`, the path of a Muninn checkout that has it. `git -C "$MUNINN" cat-file -e "${M}^{commit}"` must succeed before any step runs.

## Tafl's differences

Recon diffed Tafl's suite against Muninn's at `M~1`, and Tafl's `scripts/release` against Muninn's at `M~1`, each after the rename.

- **`scripts/release`:** identical after the rename. The fast stub, the guard and the build step behave the same in both repositories.
- **The suite, where the port touches it** (the stubs, `new_scenario`, `run_release`, scenarios c, d, d2 and i): identical after the rename. Muninn's patch, renamed, applies with line offsets only (-9 before scenario c, -12 from it on). Its one app-specific line is a context line in d2 (`built="$clone/build/release/Muninn-$v.zip"`), which the rename turns into Tafl's.
- **The suite, elsewhere:** scenario a checks Tafl's zap and cask (exactly the window memory and the preferences, no `.config`, `quarantine` or `xattr`) instead of Muninn's `zap_is_settings_only` and its four cases, and its section check names Tafl's changelog entry. The port does not touch either; both stay in scenario a, the one real build.
- **No assertion moves** (spec decision 2): the four scenarios assert tags, pull requests, assets, checksums and the cask, as in Muninn; none reads the built app's signature.

## Global Constraints

- **May change:** `scripts/tests/test-release-dry-run` and this plan. `scripts/release`, CI, `CHANGELOG.md` and every other file stay as they are.
- **Rename:** `sed -e 's/muninn/tafl/g' -e 's/Muninn/Tafl/g'`.
- **Muninn is read-only:** read `M` with `git -C "$MUNINN" show "$M" -- <path>`; never edit, commit, check out or fetch in `$MUNINN`.
- **Port through a file:** `git show` writes to `$TMPDIR` first, and `sed` and `git apply` run only if it succeeded.
- **Commands:** the suite needs Xcode and the keychain signing identity (scenario a signs). Run it outside the agent sandbox, prefixed with `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer`; a failure inside the sandbox says nothing about the code or the identity. If the identity is not usable (spec decision 3), the full suite run becomes a check by hand in the PR with its exact command, and everything else finishes.
- **Bash 3.2** in the test script: no `mapfile`, associative arrays, `${x,,}` or `|&`.
- **No `CHANGELOG.md` entry:** nothing changes for users.
- **Public repository:** no personal details or machine-specific paths in any committed file. No agent attribution in commits.

## Review Focus

1. **A `--fast` scenario reaching a real build** is caught: the guard fails the case by name (Task 3, revert check).
2. **A scenario without `--fast` keeps the real `xcodebuild`:** `new_scenario` restores the base `PATH`, so scenario a still builds and signs for real, and a stub prefix on one call (`$fast_build`, `$failing_build`, `$failing_xcodebuild`) still wins over the guard (Task 3, the full run).
3. **Only scenario a builds:** the counting shim of Tasks 1 and 3 records seven real builds before and one after.

---

### Task 1: Baseline

**Depends on:** none. It runs before Task 2, on the start point's suite.

**Files:** none.

- [ ] **Step 1: Make a counting shim** (a measurement aid in `$TMPDIR`, never committed): a folder `$TMPDIR/xcb-count` holding an executable `xcodebuild` that appends its arguments as one line to `$TMPDIR/xcb-count.log` and then runs `exec /usr/bin/xcodebuild "$@"`. Empty the log.
- [ ] **Step 2: Run the suite** on the unchanged suite, outside the sandbox:
  `PATH="$TMPDIR/xcb-count:$PATH" DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer /usr/bin/time -p scripts/tests/test-release-dry-run`
  Expected: `<n> of <n> cases passed`, exit 0. Keep the result line and the `real` seconds.
- [ ] **Step 3: Count the real builds:** the log's lines other than `-version`. Expected: 7 (scenario a, c3 and its rerun, d and its resume, d2, i).

### Task 2: Port Muninn's change

**Depends on:** Task 1 (the baseline runs on the unchanged suite).

**Files:**
- Modify: `scripts/tests/test-release-dry-run` (stubs near line 264, `fast_build` near 288, `new_scenario` near 302, `run_release` near 437; scenarios c near 724, d near 761, d2 near 810, i near 1217)

**Interfaces:**
- Consumes: `$fast_build`, `new_scenario <name> [--fast]`, `run_release`, `fail`, `$STUB_DIR`, `$dir`.
- Produces: `$base_path`, `$fast_guard`.

- [ ] **Step 1: Apply the renamed patch.**
  `git -C "$MUNINN" show "$M" -- scripts/tests/test-release-dry-run >"$TMPDIR/port.diff"`, then, only if that succeeded, `sed -e 's/muninn/tafl/g' -e 's/Muninn/Tafl/g' "$TMPDIR/port.diff" >"$TMPDIR/port-tafl.diff"` and `git apply "$TMPDIR/port-tafl.diff"`. Expected: every hunk applies; `git diff --stat` shows `scripts/tests/test-release-dry-run` only, 35 insertions and 13 deletions.
- [ ] **Step 2: Check the port is exact.** Diff Muninn's suite at `M~1` against Tafl's at the start point, and Muninn's at `M` against Tafl's working copy, each after the rename, through files in `$TMPDIR` (process substitution fails inside the sandbox). Expected: the two diffs list the same lines (only the differences above), so the port added nothing and dropped nothing.
- [ ] **Step 3: Syntax.** `bash -n scripts/tests/test-release-dry-run`. Expected: exit 0.
- [ ] **Step 4: Commit** the script: "Run four release scenarios on the fast build behind a real-build guard".

### Task 3: Verify

**Depends on:** Task 2.

**Files:** none (Step 3 edits and restores the script without committing).

- [ ] **Step 1: Run the suite** with the counting shim, outside the sandbox, after emptying the log:
  `PATH="$TMPDIR/xcb-count:$PATH" DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer /usr/bin/time -p scripts/tests/test-release-dry-run`
  Expected: `<n> of <n> cases passed` with the same `<n>` as Task 1, exit 0; keep the `real` seconds for the PR.
- [ ] **Step 2: Count the real builds** as in Task 1 Step 3. Expected: 1 (scenario a).
- [ ] **Step 3: Revert check.** Drop the prefix `PATH="$fast_build:$PATH" ` from d's first `run_release` (`publish`, the call right after `git -C "$clone" push --quiet --force origin HEAD:main`), run the suite the same way, and see `FAIL publish: a --fast scenario reached a real build` and a non-zero exit. Restore with `git checkout -- scripts/tests/test-release-dry-run`; `git diff --exit-code` passes.
- [ ] **Step 4: Status.** Nothing else to commit in this task; the final pre-merge commit sets this plan's Status.
