# AgentCurtain

[简体中文](README.zh-CN.md) · macOS 14+ · Apple Silicon · MIT

A menu bar app and command-line companion for [agent-desktop](https://github.com/vercel-labs/agent-desktop) and [Peekaboo](https://github.com/openclaw/Peekaboo). Press **⌃⌥⌘L** to cover your displays with black windows. Press it again, click a window, or press Esc while the curtain has focus to dismiss it.

> **Anyone can dismiss a curtain.** Your session remains unlocked. Use **⌃⌘Q** to secure the Mac before leaving it unattended. AgentCurtain leaves this system shortcut alone and never requests a password.

## Install

Verify your archive against the matching line in `SHA256SUMS.txt`. Copy `AgentCurtain.app` to Applications or keep it beside the extracted `bin` directory. Open the app to get the menu bar icon. The default packages are ad-hoc signed. If macOS blocks a download, build from source or obtain a trusted notarized build.

For the standalone CLI, add the extracted `bin` directory to PATH. It contains `agent-curtain` and the short alias `curtain`. An additional copy of the CLI lives inside the app. After copying the app to Applications you can use it with:

```bash
export PATH="/Applications/AgentCurtain.app/Contents/MacOS:$PATH"
agent-curtain status --json
agent-curtain doctor --json
```

## With agent-desktop

Check the session before running a desktop task. Start with a short preview when you want to see the overlay.

```bash
agent-curtain preview --duration 4
agent-curtain exec -- agent-desktop status
agent-curtain exec --lock-after --reason "Review complete" -- agent-desktop status
agent-curtain hide
```

The CLI checks the console session before running the tool. On a locked or off-console desktop it returns an error. The default path replaces the CLI process and preserves the tool's streams, arguments and exit status. With `--lock-after`, the CLI waits for the tool, then shows a visual curtain even on nonzero exit. A failed curtain request reports an error including the child exit code.

Use the same wrapper with `peekaboo` or a shell tool in Antigravity, Claude Code, Codex or Gemini CLI. Install [the optional skill](skills/agent-curtain/SKILL.md) from a checkout with `npx skills add . --skill agent-curtain` or from GitHub with `npx skills add Devilsparta/AgentCurtain --skill agent-curtain`.

### What remains visible

Every display gets a black window with an exit hint. An optional reason appears on the primary display, so keep it brief and non-sensitive. Menus, system UI and higher-level windows can remain visible. Display changes trigger a refresh. If coverage fails the app dismisses the windows and reports the error.

AgentCurtain uses ordinary AppKit windows. It does not intercept global input, change the Apple menu, prevent screenshots or monitor keystrokes. Desktop tools need their own permissions. A curtain can change focus and appear in screenshots. Window-based accessibility operations may still work, but no continuous remote access is guaranteed. The app never suppresses sleep or system locking.

## Commands

All commands accept `--json` before the child separator.

| Command | Behavior |
| --- | --- |
| `start` or `daemon` | Launch the menu bar app on demand and return when ready |
| `stop` | Dismiss the curtain, release app shortcuts and quit |
| `show [--reason TEXT]` or `lock [--reason TEXT]` | Show a dismissible curtain, launching the app if needed |
| `hide` | Dismiss the curtain without quitting |
| `preview [--duration 4]` | Start a 1–60 second countdown, returning immediately. Does not replace an existing privacy curtain |
| `status` | Report session, app, shortcuts, accessibility preflight and visual state |
| `doctor` | Check readiness without prompting for permissions or launching the app |
| `hotkey status` | Show configured and registered app shortcuts |
| `hotkey enable` or `hotkey restore` | Enable the app shortcuts or release and disable them |
| `exec [--lock-after] [--reason TEXT] -- COMMAND ...` | Run a command on the unlocked console, optionally showing the curtain afterward |

`curtain_visible` describes app windows. `curtain_locked` and `hotkey_hijacked` are always false. `os_screen_locked` reflects the sampled macOS session flag. Check `session` for `off_console`. Session detection depends on undocumented WindowServer behavior and is advisory.

With `exec --json` the child's stdout goes to stderr. Only the wrapper envelope goes to stdout. A completed command may have a nonzero exit code.

```json
{"version":"0.1.0","ok":true,"command":"exec","data":{"exit_code":0,"curtain_locked":false}}
```

## Shortcuts and IPC

The app registers **Control + Option + Command + L** while running. To add a second shortcut with the same modifiers, put this in `~/.config/agent-curtain/config.json` and restart the app.

```json
{"enabled":true,"additional":"P"}
```

Use one ASCII letter other than L or Q. Keys use ANSI positions. A registration conflict rolls back the group and appears in diagnostics. `hotkey restore` preserves the optional letter and disables registration. No global preferences are edited.

The menu app accepts line-delimited JSON requests at `~/.agent-curtain/run/daemon.sock`. Connections require the same user ID. Same-user processes can show or dismiss the curtain. IPC accepts a fixed set of actions and never runs child commands. The CLI launches those locally.

## Build and verify

Use a Swift 6 toolchain with Xcode installed. If standalone Command Line Tools cannot import Testing, set `DEVELOPER_DIR` for your shell.

```bash
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
swift test
./scripts/build-all.sh
./scripts/smoke.sh
./scripts/package-release.sh 0.1.0
```

Tests use protocol doubles for sessions, permissions, windows, shortcut registration, config and command execution. Socket tests use a private temporary directory. Smoke checks run only help, status, doctor and hotkey status.

Set `APPLE_SIGNING_IDENTITY` for both scripts to sign with a Developer ID identity. Otherwise builds use ad-hoc signatures. Notarization is separate. Packaging creates a DMG, tar.gz, ZIP and checksums under `dist/release`. CI tests pushes and pull requests on macOS 15. Release builds matching version tags or a manually selected tagged commit.
