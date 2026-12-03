# Tmux Agent Watch

> **This repository is archived.** Development continues in
> [taw-go](https://github.com/sjdhome/taw-go), a Go command-line version with
> a terminal dashboard and scriptable output, for macOS and Linux. Please use
> that repository for the latest version and future updates.

A native macOS app that watches your existing tmux server and shows every
pane running an AI coding agent (Claude Code, Codex, Gemini CLI, pi, and ~20
others) as a flat list — one row per agent process, carrying its tmux
location (session › window — pane title) — with a traffic-light state
indicator:

- 🔴 **blocked**: the agent is waiting for human input (permission prompt,
  question)
- 🟢 **working**: the agent is actively doing something
- ⚪ **idle**: finished, prompt visible

This is a Swift/SwiftUI port of the
[tmux-agent-watch](../tmux-agent-watch) TUI with the same functionality,
styled to follow the
[macOS Human Interface Guidelines](https://developer.apple.com/design/human-interface-guidelines):
system semantic colors (automatic Dark Mode), a standard selectable list
with alternating row backgrounds, `ContentUnavailableView` empty states, and
a window subtitle carrying the blocked/working/idle counts.

The toolbar's sort menu offers two orders (`PaneSorting.swift`): by state —
blocked, then idle, then working, ties broken by longer time in the current
state, then by name — or by name alone; the choice persists across launches.

**Double-clicking a row — or pressing Return on the selection — jumps to
the pane** (`PaneJump.swift`; also in the row's context menu as "Show in
Terminal"): if a tmux client attached to the
pane's session is hosted by a GUI terminal on this machine (Ghostty, Kitty,
Terminal.app, iTerm2, … — found by walking the client process's ancestry to
the nearest Dock-visible app, so SSH or headless clients never match), the
session is switched to the pane's window and the pane is made active
(`select-window` + `select-pane`), and the exact terminal window hosting
that client is raised and focused. When no GUI client is attached, the
double-click just beeps.

Window-precise focus needs the **Accessibility permission** (the system
prompts on the first jump; grant Tmux Agent Watch under Privacy & Security →
Accessibility). Among multiple terminal windows, the hosting one is
identified by writing an OSC 2 set-title escape carrying a one-shot token
directly to the client's tty — only the window rendering that tty picks it
up — and the previous title is restored right after. The token is matched
as a title suffix, not by equality (changed 2026-11-30): Ghostty's default
`bell-features = title` prepends "🔔 " to a surface that rang the bell until
it regains focus, which made jumps to panes that had just asked for
attention fall back to app-only activation. That decoration is stripped
from the restored title, since the terminal re-adds it itself. Without the
permission, or if the terminal ignores OSC 2, the app is activated without
raising a specific window. Terminals that put several sessions in tabs of
one window get the right window, not the right tab.

The UI is localized to Simplified Chinese via String Catalogs
(`TmuxAgentWatch/Localizable.xcstrings`, plus
`TmuxAgentWatch/InfoPlist.xcstrings` for the app's display name — "Tmux
Agent Watch" / "Tmux Agent 监视器"); durations use the system's localized
formatting in every language.

Next to the state, each row shows how long the pane has been in it,
rendered with the system's localized duration formatting (`45s`, `1h 5m` in
English), measured from the moment this app observed the state change.
The scanner waits 2 seconds **after** each completed scan; this is not a fixed
2-second deadline. Established panes update on the next observation, with up to
one extra confirming observation for Working→Idle. New panes retain the existing
startup grace: the first two observations display idle. Apart from the
double-click jump's `select-window` +
`select-pane`, the app only reads from tmux (`list-panes`, `capture-pane`,
`list-clients`) — it never writes to panes, sends input to agents, or
touches their configs.

## Requirements

- macOS with Xcode 26+
- tmux (looked up in `/opt/homebrew/bin`, `/usr/local/bin`, `/usr/bin`, then
  `PATH`)

## Build and run

Open `TmuxAgentWatch.xcodeproj` in Xcode and run, or:

```sh
xcodebuild -project TmuxAgentWatch.xcodeproj -scheme TmuxAgentWatch build
xcodebuild -project TmuxAgentWatch.xcodeproj -scheme TmuxAgentWatch \
  -destination 'platform=macOS' test -only-testing:TmuxAgentWatchTests
```

The app target has App Sandbox **disabled**: it must spawn the `tmux` binary
and inspect other processes of the same user via `libproc`, neither of which
a sandboxed app can do.

The shared test scheme sets `TAW_DISABLE_SCANNING=1`: the hosted unit-test app
does not scan the user's tmux server. Transport unit tests use synthetic results.
The real tmux integration test is opt-in because it creates a temporary server;
obtain permission before running it:

```sh
TEST_RUNNER_TAW_RUN_ISOLATED_TMUX_TESTS=1 xcodebuild \
  -project TmuxAgentWatch.xcodeproj -scheme TmuxAgentWatch \
  -destination 'platform=macOS' test -only-testing:TmuxAgentWatchTests
```

This uses a unique socket under `/tmp`, an empty tmux configuration, and synthetic
pane content. It cleans up its own server on success and failure; fixture panes
also expire after 30 seconds if the test host is interrupted. It never targets
the user's socket. `TEST_RUNNER_` is required for forwarding the opt-in variable
through xcodebuild; a build setting of the same name does not enable the test.
The existing UI jump test still depends on real agent panes and is not part of
these commands; running it requires separate permission for live tmux access.

### Install Release in Applications

Added on **2026-09-21 (Asia/Shanghai)** to install the optimized build without
running it under Xcode's debugger:

```sh
./scripts/install-release.sh
open "/Applications/Tmux Agent Watch.app"
```

Run the script as your normal user, from any working directory. First quit all
copies of Tmux Agent Watch, including the Xcode run; the script refuses to install
while one is running. It does not stop processes, launch the app, or access tmux.
The `open` command above is a separate, optional step after successful installation.

The script builds Release in
`~/Library/Developer/Xcode/DerivedData/TmuxAgentWatch-ReleaseInstaller`, preserves
the project's automatic signing settings, and verifies the built and staged
bundles before replacing `/Applications/Tmux Agent Watch.app`. It honors
`DEVELOPER_DIR`, otherwise uses the selected full Xcode or falls back to
`/Applications/Xcode.app/Contents/Developer` without changing `xcode-select`.
A usable signing identity for the project's team must already be configured;
this is a local installation, not a notarized distribution workflow.

Replacing an existing installation requires confirmation. Only installation
commands request sudo when `/Applications` is not writable. The previous app is
moved aside as `previous.app` inside a unique hidden
`/Applications/.TmuxAgentWatch-install.*` directory while the new one is placed.
If placement fails, the script attempts to restore it; if the run fails with both
copies present, the old one is kept and its path is printed. After a successful
installation the old app is deleted, so rolling back means rebuilding an earlier
commit.

Since 2026-11-30 the script no longer keeps a backup after success, so that no
second launchable copy accumulates under `/Applications` on each install. The
Release build product in DerivedData is left in place; the Spotlight app list
shows it as a duplicate "Tmux Agent Watch" entry even with `~/Library/Developer`
excluded from Spotlight indexing. Unregistering it from Launch Services does not
help: the Spotlight process re-registers it within seconds (observed on macOS
27.2.1). Where Spotlight keeps that path is not yet known.

App settings are not deleted; macOS may ask you to reauthorize Accessibility after a signing
change.

Script validation: Bash syntax, ShellCheck, help/argument handling, and the
missing-Xcode preflight are checked without installing or launching the app.
Actual replacement, rollback, and the backup removal added on
2026-11-30 have not been exercised against `/Applications`.

### Build warning cleanup

On **2026-09-10 (Asia/Shanghai)**, the Pi blocker rule ID was moved into
`Scanner` as a private static constant so it shares the scanner's
`nonisolated` context rather than inheriting the project's default
`MainActor` isolation. `Info.plist` was also excluded from synchronized
folder target membership: `INFOPLIST_FILE` still supplies the processed
bundle metadata, without copying the source plist as an ordinary resource.
Neither change alters detection behavior or requires a settings migration.

Validation: the documented unit-test command passed (126 tests, 243 runs
including parameterized cases, no failures), and a fresh Release build
succeeded. The actor-isolation and resource-copy warnings are resolved.
The harmless AppIntents metadata-extraction warning remains intentionally:
the app does not use AppIntents, so no unused framework dependency was added.

## How it works

The pipeline is a faithful port of the Rust implementation (see its README
for the full design rationale):

1. **Process identification** (`Detect/ProcessInspector.swift`,
   `Detect/AgentIdentifier.swift`) — from each pane's `#{pane_pid}`, the
   foreground process group of the pane's terminal is resolved via
   `proc_pidinfo`/`proc_listpids`, unwrapping runtime wrappers (`node`,
   `python`, shells) and nested-PTY wrapper shells to find the agent process.
2. **Native Pi observations** (`Detect/PiAskUser.swift`,
   `Detect/PiPermissions.swift`, `Detect/PiWorking.swift`) — the active
   `ask_user` UI takes precedence: **working** while Ask AI requests or streams
   an explanation, **blocked** while waiting for user action. Next comes Jev
   permissions approval as **blocked**; otherwise a built-in spinner in the
   current editor border or the standalone compaction loader immediately above
   it means **working**. Pi falls back to **idle**, never to the legacy
   full-screen literal rule.
3. **Screen detection** (`Detect/DetectionEngine.swift`) — for other agent panes,
   `capture-pane -p` plus `#{pane_title}` are
   matched against per-agent rule manifests (regions, AND/OR/NOT gates,
   priority winner selection) bundled as `Resources/manifests.json`.
   For Claude, an idle result is then rechecked by
   `Detect/ClaudeBackgroundAgents.swift` (see below).
4. **Debounce** (`Detect/StateStore.swift`) — Working→Idle needs two
   consecutive confirming polls unless the screen shows explicit idle
   chrome; new panes display idle for their first two observations; agent-owned
   viewer screens keep the previous state. After startup grace, transitions
   into/out of Blocked are never delayed.

One deliberate addition over the TUI: the tmux subprocess environment is
forced to a UTF-8 `LC_CTYPE` when the app inherits none (GUI apps launch
without one), because tmux otherwise sanitizes tabs and non-ASCII format
output to `_`, breaking field parsing and pane titles
(`TmuxClient.swift`).

### Bounded batch polling

Changed on **2026-09-21 (Asia/Shanghai)** after profiling showed substantial CPU
charged to short-lived tmux children rather than the app's main process. The
scanner formerly launched one discovery command plus one capture per agent pane.
For N distinct agent panes, the normal path now launches
`1 + ceil(N / 32)` children per scan (one child when N is zero). Only capture
startup is amortized: tmux still reads every requested visible screen, and process
identification still runs each scan. No detection rules or settings are migrated.

- `TmuxClient.swift` batches `capture-pane -p` commands using **short-lived**
  `tmux -N -C` invocations. It never runs `attach-session`, creates a session,
  changes pane size/focus, or installs hooks. Unlike a resident attached control
  client, it preserves detached-session lifecycle semantics. The protocol's
  `%begin`/`%end`/`%error` blocks are parsed in `ControlModeOutput.swift`; see the
  [tmux control-mode documentation](https://github.com/tmux/tmux/wiki/Control-Mode).
- A missing pane aborts tmux's remaining command sequence. Completed results
  are retained; only the unexecuted suffix is retried. Retries must consume a
  target, so even a batch of vanished panes cannot loop forever. Vanished panes
  retain the old drop-for-this-cycle behavior. Malformed/unsupported framing
  switches that scanner instance to individual captures and logs one content-free
  warning. This compatibility path costs the original per-pane startup overhead;
  remove it only after establishing and testing a supported tmux baseline.
- `SubprocessRunner.swift` drains both pipes concurrently with nonblocking read
  sources. Each direct child has a 5-second deadline and an 8 MiB combined stdout/
  stderr limit. Cancellation, timeout, or overflow terminates the child, escalates
  to SIGKILL after 250 ms if necessary, and waits for reaping. The runner owns only
  its direct child, not arbitrary descendant processes. Execution failures surface
  as a scan error, not a fabricated idle screen; they do not trigger batch fallback.
- `WatchModel.swift` cancels an in-flight scan when stopped, waits for its cleanup
  before restarting, and rejects old-generation results. Equal snapshots are not
  republished. `ContentView.swift` limits one-second clock updates to elapsed-time
  labels instead of rebuilding and sorting the entire list.
- `ProcessInspector.swift` derives argv and the effective process name from one
  kernel buffer read, preserving partial argv[0] handling. No cross-scan identity
  cache is used: foreground jobs, runtime titles, and reused PIDs remain fresh.

The boundaries remain small: the scanner composes process identification,
transport, detection, and the existing state store; only transport execution and
identification have injection seams for tests. User-initiated pane jumps keep
separate, infrequent commands and the existing behavior.

Validation: the opt-in unit/integration command passed (180 tests, 391 runs
including parameterized cases, no failures or skips), and the Release build
succeeded. The pre-existing AppIntents metadata-extraction warning remains.

Coverage and limitations: unit tests cover framing, bounded launch counts,
failed-target recovery, compatibility fallback, concurrent pipe draining, output
limits, cancellation/reaping, restart isolation, unchanged-snapshot publication,
and shared argument parsing. The opt-in integration test compares batch and
individual screens on a real isolated server, checks attached/detached hooks,
client count, dimensions and active panes, and exercises transport through the
scanner and debounce to a UI snapshot. Agent identification is synthetic in that
test; it does not validate a live agent UI. Real-workload Release CPU and power
comparison remains follow-up, not a measured improvement claim. Compare the app,
its short-lived children **and the tmux server** under the same workload, with
separate authorization for live pane access and power sampling; do not suspend an
Xcode-debugged app to measure it.

## Regenerating the app icon

The icon (a tmux split-pane terminal with the app's three state dots and
the green status bar) is drawn programmatically; to re-render all sizes
into the asset catalog after tweaking `scripts/generate-app-icon.swift`:

```sh
xcrun swift scripts/generate-app-icon.swift   # from the project root
```

Sizes at or below 64 px use a simplified composition (dots and status bar
only) so the icon still reads at Dock-menu sizes.

## Refreshing detection manifests

The manifests are converted straight from a sibling checkout of
[herdr](https://github.com/ogulcancelik/herdr) (Apache-2.0; see NOTICE).
Use `src/detect/manifests`, the built-in rules paired with the source engine;
`distribution/agent-detection` is a separate publication set and may lag behind.
Verify the checkout revision before regenerating; conversion does not fetch upstream:

```sh
python3 scripts/convert-manifests.py            # reads ../herdr/src/detect/manifests
python3 scripts/convert-manifests.py <src-dir>  # custom manifest dir
```

To convert a pinned revision without moving the sibling checkout's working
tree, export it first and pass the exported directory:

```sh
git -C ../herdr fetch origin
git -C ../herdr archive <commit> src/detect/manifests | tar -x -C <tmp-dir>
python3 scripts/convert-manifests.py <tmp-dir>/src/detect/manifests
```

Re-run the unit tests afterwards; they gate manifest count, agent-label
mapping, and region coverage. If a manifest starts using a region this
engine does not implement, port it in `Detect/DetectionEngine.swift`
(mirroring herdr's `src/detect/manifest.rs`) and extend
`regionIsSupported`. New agents also need a case in `Detect/Agent.swift`
and any identification quirks ported into `Detect/AgentIdentifier.swift`
from herdr's `src/detect/mod.rs`.

### Upstream sync baseline

Synced on **2026-11-19 (Asia/Shanghai)** to Herdr
[`ee5bfb5041bb3e4a49d591c72308aae3c81ecdde`](https://github.com/ogulcancelik/herdr/commit/ee5bfb5041bb3e4a49d591c72308aae3c81ecdde),
from `916fcf8d`. Its detection sources match the last detection change,
`43b36b68`. All 22 bundled manifests and the detection engine
(`src/detect/manifest.rs`) are unchanged upstream; only process identification
(`src/detect/mod.rs`) changed.

- Hermes recognizes the newer expanded installer bootstrap (`43b36b68`, #5518,
  refs #5068). When the line after `import os, re, sys` starts with `import `,
  `AgentIdentifier.hermesInstallerAgentName` still requires the captured
  environment-cleanup prefix and a valid installation root (non-empty, free of
  quotes, backslashes, and line breaks), then matches an
  `import hermes_bootstrap` line (top-level or 4-space indented) plus the
  trailing `hermes_cli.main` entry block so recovery-helper edits do not break
  identification. The short #4910 bootstrap keeps exact matching, and
  `--run-module`, `--print-runtime-command`, and non-`-I -c` invocations remain
  rejected.

Upstream's other 18 commits since `916fcf8d` are out of scope: Herdr macOS
server lifecycle (`b431a063`), pane resize/appearance/shutdown handling
(`143bf5fd`, `e97c344a`, `6b526626`, `3f5032c9`, `ff5881ef`), remote `tcsh`
startup (`65da135f`), Wayland clipboard timeouts (`de8503c1`), Windows
SSH/POSIX scripts (`77a176eb`, `ccc7521a`), `opencode`/`kilo` XDG integration
installation (`2713feb5`), and release/test/CI/doc updates. The `950d012c`
suspended-agent retention and the local Pi and Claude shims remain unchanged.

No settings migration is needed. The manifest engine remains version 3;
bundled manifests, polling, debounce, and Pi/Claude shim precedence are
unchanged.

Validation: the documented Xcode unit-test command passed on Xcode 27.2 with
`CODE_SIGN_IDENTITY=-` (the local Apple Development signing certificate was
invalid/expired at validation time): 229 tests, 228 passed and the opt-in
isolated-tmux test skipped, 555 runs including parameterized cases. The
`ee5bfb50` section of `AgentIdentifierTests.swift` covers the expanded #5068
Hermes launcher and its negative cases.

#### Previous sync (916fcf8d)

Synced on **2026-10-15 (Asia/Shanghai)** to Herdr
[`916fcf8de029c6cac965b50f3cdb9687cd7d1537`](https://github.com/ogulcancelik/herdr/commit/916fcf8de029c6cac965b50f3cdb9687cd7d1537),
from `4dc23bb1`. Its detection sources match the last detection change,
`9c38bbc6`. Only two bundled manifests changed; the engine, identification
(`src/detect/mod.rs`), and the other 20 manifests are unchanged upstream.

- Claude recognizes blocked forms in named sessions (`9c38bbc6`, #4573). A
  session name draws a divider below the form footer, so
  `live_blocked_form`, which reads after the last horizontal rule, missed
  them. The new `live_blocked_form_named_session` rule requires the complete
  footer (confirm, or select plus a navigation hint, then cancel; wrapping
  between words is allowed), only blank rows before the divider, and after it
  at most a counted task panel with marked rows and an optional
  `… +N pending` row. Any other newer output makes the form historical.
- Codex recognizes the shared update picker of Codex 0.159+ (`6d697e1e`,
  #4811): an `Update available ·` heading at line start plus an
  `enter continue · esc skip` footer at the bottom. The legacy dialog is kept
  as the first alternative of the same `startup_update` rule; a passive update
  notice has no picker footer and stays unmatched.

Upstream's other changes since `4dc23bb1` are out of scope: shell-detection
text reuse (`cce57bc3`, `fe935882`) is a Herdr pane-runtime optimization,
macOS restart session saving (`642134ac`) is Herdr session management, and
the rest concern remote connections, input handling, and Windows. The
`950d012c` suspended-agent retention noted below remains unported.

No settings migration is needed. The manifest engine remains version 3;
polling, debounce, and Pi precedence are unchanged.

Validation: the documented Xcode unit-test command passed on Xcode 27.0:
218 tests, 217 passed and the opt-in isolated-tmux test skipped, 531 runs
including parameterized cases. The `916fcf8d` sections of
`UpstreamDetectionTests.swift` cover both rules and their negative cases.
Upstream's new tests exercise synthetic manifests rather than real screens,
so the Claude and Codex screens here are synthetic, written from the
manifest rules and comments, and are not validated against live agent UIs.
The converter needs Python 3.11+ (`tomllib`); where `python3` is older, run
it through `uv run --no-project --python '>=3.11' python`.

#### Earlier sync (4dc23bb1)

Synced on **2026-10-08 (Asia/Shanghai)** to Herdr
[`4dc23bb15d4a2fd2c093abfb509f903c3015bf56`](https://github.com/ogulcancelik/herdr/commit/4dc23bb15d4a2fd2c093abfb509f903c3015bf56),
from `d59d0603`. Its detection sources match the last detection change,
`950d012c`. Recognition changes:

- Kiro reads live controls instead of transcript text: the bottom-row prompt
  is idle; complete tool approval menus (every option of the variant must be
  visible, since `line_regex` lists require all patterns), the edit-request
  dialog, crew approval, and question panels are blocked; the live footer and
  a spinner `kiro:` title are working. Idle outranks working, so the prompt
  rule only reads the bottom four rows.
- agy recognizes its permission, question, and trust dialogs from the footer
  hint rows, and mid-turn work from a braille spinner row or the
  `esc to cancel` footer under the prompt border. The slash menu stays idle.
- **Behavior change:** Grok and agy no longer report working for background
  commands, monitors, subagents, or tasks left running at the prompt, matching
  Claude. Grok's `background_work_chip_working` and
  `background_status_working` rules were removed upstream.
- Codex accepts remapped, unbound, or hidden interrupt hints (`(4s)`,
  `(4s • ctrl+c to interrupt)`), rejects a failed reconnect's frozen timer,
  treats the `@` mention completion popup as a live blocker, and recognizes
  the new Folder access trust dialog. Upstream's interim Codex `unknown`
  fallback (`9c96f7dd`) was reverted in `07e3840b`; this engine always used
  the known-agent idle fallback, so no engine change was needed.
- Hermes is identified when launched by its installer bootstrap,
  `python -I -c <bootstrap> [args…]`. Only the captured bootstrap text
  matches, with one installation root used consistently and free of quotes,
  backslashes, and line breaks; `--run-module` and `--print-runtime-command`
  helpers are rejected. A changed bootstrap falls back to ordinary
  identification.
- omp is identified from `node_modules/@oh-my-pi/pi-coding-agent/dist/cli.js`.
- Pi's manifest gained a standalone `⠋ Working` line. It stays bundled but
  unevaluated: the full-screen `Working...` literal remains, and the native
  shim below still covers more layouts.

Also ported from before the previous baseline: the
`node_modules/mastracode/dist/cli` package path. Cursor's bundled-node
launcher is **not** ported: upstream matches only `node.exe` (`9d7b6c24`), so
it does not apply on macOS.

Not ported: `950d012c` keeps Herdr sessions for agents suspended (Ctrl-Z) or
backgrounded. Here such a pane's foreground job is the shell, so its row
disappears until the agent returns to the foreground. Porting it requires
process-state inspection and a decision on how to show suspended agents.
Agent resume commands, hook handoff, removal of the unused
`should_skip_state_update` helper, and Windows-only changes are out of scope.

No settings migration is needed. The manifest engine remains version 3;
polling, debounce, and Pi precedence are unchanged. Kiro's
`osc_progress_working` never matches because tmux exposes no OSC 9;4 progress;
its title and screen rules carry detection.

Validation: the documented Xcode unit-test command passed on Xcode 27.0
(macOS 27.0.1): 213 tests, 212 passed and the opt-in isolated-tmux test
skipped, 511 runs including parameterized cases. The `4dc23bb1` sections of
`UpstreamDetectionTests.swift` and `AgentIdentifierTests.swift` cover these
changes and their negative cases. Upstream ships no Kiro, agy, or new Codex
screen tests, so those screens are synthetic, written from the manifest rules
and comments, and are not validated against live agent UIs. The Hermes cases
reuse upstream's redacted #4910 process capture.

#### Earlier sync (d59d0603)

Synced on **2026-09-20 (Asia/Shanghai)** to Herdr
[`d59d0603d53bb88c5320ea508a4fb9858b61af68`](https://github.com/ogulcancelik/herdr/commit/d59d0603d53bb88c5320ea508a4fb9858b61af68),
from `4b5e9bda`, to incorporate upstream recognition fixes:

- 24 recognized agents, 22 bundled manifests: adds Letta Code (`letta`,
  `letta-code`, the `@letta-ai/letta-code` package entrypoint). Only the
  interactive TUI counts: headless flags (`--prompt`, `--output-format`, …),
  subcommands, and positional prompts are rejected, with `--backend` skipped
  before that check. Its manifest prefers the pane title and status chrome
  over transcript spinners, and reports ambiguous screens as unknown (shown
  as idle).
- Codex `screen_working_fallback` now reads the new
  `before_current_prompt_marker` region, everything above the current composer,
  rather than the bottom three lines. It accepts dynamic activity labels,
  hidden bullets, and queued-input blocks below the status, and rejects status
  text followed by a response, interruption, or `─ Worked for … ─` marker. Weak
  blockers are also ignored when a composer sparkle (`›⠁` …) replaces the
  space after `›`.
- Grok no longer treats any non-idle title as working: the title needs a
  braille spinner, since title items are configurable. Visible spinner rows,
  `esc:cancel` / `ctrl+c:cancel` hints, and the 1.0.34 `N commands still
  running` status row outrank the idle title. (The status row rule was
  removed in `4dc23bb1`.)
- Cline recognizes inline tool approvals and questions, the active-turn
  spinner, and the idle composer. Its `.cline` native binary and
  `node …/cline` launchers are identified; the latter uses the same script
  argument unwrapping as Qwen, which Letta also needs.
- Claude's active-turn spinner accepts `✳` (U+2733).
- Kimi is identified from `@moonshot-ai/kimi-code/dist/main.mjs`.
- Pi gained an upstream `working_border` rule. It is bundled for source parity
  but still not evaluated: it covers only the exact `Working` label, and the
  manifest keeps the full-screen `Working...` literal that the native shim
  below exists to avoid.

No settings migration is needed. The manifest engine remains version 3, and
polling, debounce, and Pi precedence are unchanged. tmux exposes no OSC 9;4
progress, so Grok and Letta `osc_progress` rules never match here; their title
and screen rules carry detection. The Codex pattern is a multiline regex that
Rust runs in linear time and ICU by backtracking; the manifest's `contains`
pre-filter runs first, and every test case exercising it (up to six screens
each) finished within 10 ms.

Not part of this sync, and still unported from before the previous baseline:
the `node_modules/mastracode/dist/cli` package path and Cursor's bundled-node
launcher (both resolved in the `4dc23bb1` sync). Windows-only launcher handling
(`cmd`, PowerShell) is out of scope.

Validation: the documented Xcode unit-test command passed on Xcode 27.0
(macOS 26.6.2): 147 tests, 331 runs including parameterized cases, no failures.
The `d59d0603` sections of `UpstreamDetectionTests.swift` and
`AgentIdentifierTests.swift` port upstream's Codex, Grok, Cline, Kimi, and
Letta identification cases. Upstream ships no Letta or Cline screen tests, so
those screens are synthetic, written from the manifest rules, and are not
validated against live agent UIs.

#### Earlier sync (4b5e9bda)

Synced on **2026-09-07 (Asia/Shanghai)** to Herdr
[`4b5e9bda239a0b6903889062d756424578e94691`](https://github.com/ogulcancelik/herdr/commit/4b5e9bda239a0b6903889062d756424578e94691),
from `6e8b138d`, to incorporate upstream recognition fixes:

- 23 recognized agents, 21 bundled manifests: adds Muse aliases and versioned
  launchers, live state/approval controls, and state-preserving menu overlays.
- Agent labels accept path-qualified executables. Pi recognizes both
  `dist/cli.js` and `dist/bundle/cli.js` under its package, rejecting similarly
  named non-entrypoint files and nested paths.
- Claude recognizes MCP elicitation and Bash approvals at every cursor position.
  A background shell alone no longer implies working; live foreground work,
  background agents, and background MCP tasks still do.
- Codex recognizes the startup update chooser. Weak blocker phrases are ignored
  while a current composer is visible, including wrapped prompt text and quoted
  transcript text. The `whole_recent_without_current_prompt_marker` region
  returns **empty content**, not just content minus the prompt line; a subsequent
  response block makes that prompt historical and restores whole-screen matching.
- Copilot recognizes its waiting-for-background-agents status line.

No settings migration is needed. The manifest engine remains version 3;
macOS process inspection, the 2-second polling/debounce policy, and the local
Pi `ask_user` blocker precedence are unchanged. Only the newly referenced
Codex region was added; the region coverage test remains the gate for future
manifest changes, not a claim that every unused upstream region is implemented.

Validation: the documented Xcode unit-test command passed on Xcode 26.6
(macOS 26.6.2): 102 tests, 155 runs including parameterized cases, no failures.
`UpstreamDetectionTests.swift` covers new screen behavior and negative cases;
`AgentIdentifierTests.swift` covers launcher paths and false positives.
Existing actor-isolation and Info.plist build warnings remain outside this sync.
If `xcode-select` points at Command Line Tools, prefix the build/test commands
with `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer` rather than
changing the system-wide selection. At that baseline, hosted tests could briefly
run the app's normal tmux scan; the current shared scheme disables that scan as
described above. These tests do not validate live agent UI versions.

### Native Pi Ask dialog compatibility

Expanded on **2026-09-23 (Asia/Shanghai)** after a live Ask dialog was reported
as idle: the extension inserted `n note` into the choice help lines, invalidating
the old prefixes. The source references are `../pi-agent-extensions/src/ask-user.ts`
(`helpText()` and `render()`) and `src/ask-user/clarification-view.ts` in that
repository (`buildHelpText()` and `render()`).

`PiAskUser.detect` now returns a complete observation rather than a blocker
boolean. It recognizes both legacy and current choice controls, Other and note
editors, text questions, and answer review. Validation errors and unavailable-AI
messages retain the enclosing dialog's blocked state. Ask AI input, completed
answers (including scrolling), and request errors also produce **blocked** with
`pi_ask_user_waiting`. Only the clarification footer containing
`Esc cancel and return` produces **working**, with
`pi_ask_user_clarification_working`; `Esc back to options` means the user must act.
This deliberately reflects the active explanation request, not merely the fact
that the outer tool still awaits a final answer. Response text and `Thinking…`
are not status signals: even a completed empty answer can render that label.

Only the last left-aligned border candidate is considered, and it must be a
plain `─` border at least eight columns wide, immediately below a recognized
help prefix. A newer editor or dialog supersedes historical Ask text, including
when transitioning between Ask and Jev approval. Titles may be clipped or custom;
trailing padding, scroll-position suffixes, nested indented editor borders, and
tall task widgets below the dialog are supported. Truncation is supported only
**after** the distinctive help prefix. Missing/truncated prefixes or borders,
widgets adding later left-aligned borders, and exact imitations of dialog chrome
remain limitations of screen-only detection. An unrecognized Ask screen makes
no Ask observation and follows the normal Pi fallback; it is not proof of idle.

The scanner checks Ask observations before approval and ordinary Pi activity.
Polling, startup grace, other agents, and generated manifests are unchanged;
after startup grace, working explanations switch back to blocked on the next
observation without extra debounce. No settings migration, hooks, or extension
changes are needed. Keep these prefixes aligned with the referenced renderers;
replace this native rule only when upstream covers the same states and negative
cases without matching arbitrary transcript text.

Validation: a sanitized fixture of the reported layout failed before the fix.
The standard unit-test command then passed: 193 tests, 456 runs including
parameterized cases, zero failures; the opt-in isolated-tmux test was skipped.
Release build succeeded; the existing AppIntents metadata warning remains.
`PiAskUserTests.swift` covers the source-defined subviews, suffix truncation,
validation/error states, precedence, historical/quoted text, and round trips
through the scanner and state store. The initial Ask layout was inspected live;
Ask AI and other subviews use synthetic fixtures, not live interactive validation.

### Native Pi editor-status compatibility

Added on **2026-09-09 (Asia/Shanghai)** after a live pane showed
`── ⠧ Working ──…`, which the unchanged Herdr Pi rule (`Working...`) misses.
The reference is Pi
[`6160683a`](https://github.com/earendil-works/pi/commit/6160683a4a8012f0d1cd30c145df18b4ca6f5176):
`packages/coding-agent/src/modes/interactive/components/custom-editor.ts`,
`status-indicator.ts` in the same directory, and
`packages/tui/src/components/loader.ts`.

`PiWorking` recognizes the default spinner frames in the last pair of
left-aligned editor-like borders, with an input row between them. It supports
truncated labels, narrow spinner-only borders, and full scroll-count labels.
Compaction, branch summaries, and retries share this active-status structure
and also count as working. Matching is not limited to the bottom few lines:
below-editor task widgets may be tall. Plain `Working` text, indented quotes,
and historical status above a newer idle editor do not trigger this addition.
Pi support is explicitly limited to structural status evidence: the initial
legacy fallback also matched `Working...` in ordinary transcript, draft, and
widget text. Pi returns idle when neither its native blocker nor a supported
active status is visible. Its bundled Herdr manifest is retained unchanged
for source parity but is **not evaluated by the scanner**. Old standalone
`Working...` rows remain unsupported. `ask_user` still wins, and the polling
and debounce policies are unchanged. No settings migration is needed.

A screenshot-reported standalone compaction layout was added on the same date
as a narrow exception, not a return to full-screen text matching. The last
non-empty line before the current plain editor must be exactly a default
spinner followed by `Compacting context... (esc to cancel)` or the `escape`
variant, with the loader's one-space left padding. Only blank rows may separate
it from the editor. The result is `pi_compaction_status`; border-embedded
activity remains `pi_status_border`. The remote Codex notification alone does
not count as activity. Wrapped/truncated loaders or widgets inserted between
the loader and editor are not covered.

This is a screen heuristic, not Pi runtime integration: arbitrary custom
spinner frames/editors, one-column panes, truncated bottom scroll labels,
and widgets adding their own left-aligned borders below the editor are not
covered. An exact imitation of editor chrome in output can still be ambiguous.
Keep the shim outside generated manifests so regeneration cannot erase it;
recheck it when Pi changes the referenced renderers. Re-enable upstream Pi
rules and remove the shim only when they cover the active-status and negative
transcript/draft/widget cases through this engine; do not restore the old
full-screen literal fallback.

Validation: the new tests reproduced the idle fallback before the fix; the
standard Xcode unit-test command then passed on Xcode 26.6/macOS 26.6.2:
126 tests, 243 runs including parameterized cases, no failures.
`PiWorkingTests.swift` and `PiCompactionTests.swift` use synthetic chrome only
and cover all default spinner frames, narrow/scrolling layouts, tall widgets,
standalone compaction with both cancel hints, rejection of transcript/draft/
widget text and legacy literals, blocker precedence, and return-to-idle
behavior. Existing actor-isolation, Info.plist, and AppIntents metadata
warnings remain unchanged.

### Native Jev permissions approval compatibility

Added on **2026-09-20 (Asia/Shanghai)** because Pi's Jev approval dialog was
not covered by the existing `ask_user` blocker. The reference is
`ApprovalDialog` in `../pi-agent-extensions/src/jev-permissions.ts`.
`PiPermissions` recognizes the complete Allow / optional Expand or Collapse
built-in preview / Deny controls with one selected arrow, followed by the
`↑↓ navigate  enter select  esc deny` help, blank spacer, and left-aligned
bottom border. Both normal and DANGER approvals produce
`pi_permissions_waiting`; color and the tool's name do not affect detection.

The title may be offscreen; the complete options and footer must remain
visible. Word-boundary wrapping and trailing padding are supported, but
truncated controls, words split across rows, borders narrower than eight
columns, and later widgets adding left-aligned borders are not. Only the
last left-aligned border is considered, so a newer editor supersedes old
approval text. Exact imitation of the controls and border remains ambiguous:
this is a screen heuristic, not a runtime permission signal.

Active `ask_user` observations retain first priority (including Ask AI activity
as described above), followed by Jev approval, then Pi editor activity and idle
fallback. Historical dialogs superseded by a newer border do not participate.
Automatic checks and denial notifications alone are not blockers. Polling,
startup grace, and debounce are unchanged; no settings migration or extension
changes are needed. The non-TUI selector is not
covered. Keep this rule outside generated manifests and recheck it when
`ApprovalDialog` changes; replace it only when upstream detection covers the
same active and negative cases.

Validation: the documented Xcode unit-test command passed on Xcode 27.0 /
macOS 26.6.2: 160 tests, 365 runs including parameterized cases, no failures.
`PiPermissionsTests.swift` adds 34 synthetic-screen runs covering selections,
preview toggles, wrapping, false positives, precedence, and transitions.
No live Jev approval UI was validated. The existing AppIntents metadata
warning remains.

### Native Claude background-agent compatibility

Added on **2026-10-19 (Asia/Shanghai)** after a wide Claude Code pane waiting
on three background subagents read as idle. Herdr's
`background_agents_working` rule (unchanged as of `916fcf8d`) checks only the
last non-empty line above the prompt box, and in that layout the line was a
right-aligned `128552 tokens` counter, not `✻ Waiting for 3 background agents
to finish`; the prompt box rule then won.

`ClaudeBackgroundAgents` runs only when the Claude manifest result is idle, so
manifest blockers, working rules, and viewer states keep precedence. Above the
prompt box, it skips trailing right-aligned token counters (at least two
leading spaces) and requires the last remaining line to be Herdr's waiting
line with a non-zero count. The result is `claude_background_agents_waiting`.
Zero counts, left-aligned or other text after the waiting line, quoted prompt
text, and screens without a prompt box stay unmatched. The subagent list
below the prompt box is not used as a signal: its finished-row shape was not
observed. Remove this shim when Herdr's rule tolerates the counter.

Validation: `ClaudeBackgroundAgentsTests.swift` uses synthetic chrome modeled
on the reported layout; the standard unit-test command passed on Xcode 27.1.

## Rejected features

Inherited from the TUI's scope:

- **Hook-based state reporting** — requires installing hook scripts into
  each agent's config; out of scope.
- **Sending input to agents / pane content control** — the double-click
  jump's `select-window` + `select-pane` is the only tmux write verb;
  nothing else may mutate tmux state.
- **Selecting the exact terminal *tab*** — the jump raises the hosting
  window via Accessibility; picking a tab inside it would need per-terminal
  scripting APIs.
