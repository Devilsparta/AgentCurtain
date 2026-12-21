# AgentCurtain

[简体中文](README.zh-CN.md) · **[📖 User Guide (5-Minute Quick Start)](docs/USER_GUIDE.md)** · [Download v0.3.1](https://github.com/Devilsparta/AgentCurtain/releases/tag/v0.3.1) · macOS 14+ · Apple Silicon · MIT

A multi-display privacy curtain for macOS computer-use agents. Press **⌃⌘L** to cover the displays while [agent-desktop](https://github.com/vercel-labs/agent-desktop) works with an app's accessibility tree. Ordinary clicks on the curtain stay in the window and leave it open.

> **Your Mac stays unlocked behind the curtain.** Local exit from a full curtain requests macOS lock. Previews and explicit CLI removal can reveal the desktop. Press **⌃⌘Q** to lock macOS before leaving the computer unattended. AgentCurtain never asks for credentials, changes authentication settings or installs a global input filter.

**New here?** Follow the [installation guide](docs/USER_GUIDE.md#install), then choose **Preview for 4 seconds** in the menu bar. The preview returns you directly to your desktop.

## Themes in v0.3.1

<table>
  <tr>
    <td width="33%" align="center"><a href="docs/assets/aurelia.jpg"><img src="docs/assets/aurelia.jpg" alt="Glass towers and a train above the clouds, framed by gold and blue rings"></a><br><strong>Aurelia</strong></td>
    <td width="33%" align="center"><a href="docs/assets/yunagi.jpg"><img src="docs/assets/yunagi.jpg" alt="A red and white lighthouse beside a hillside town at sunset"></a><br><strong>Yunagi</strong></td>
    <td width="33%" align="center"><a href="docs/assets/kyoto.jpg"><img src="docs/assets/kyoto.jpg" alt="A vermilion bridge, maples and a lantern-lit tea house in moonlight"></a><br><strong>Kyoto</strong></td>
  </tr>
  <tr>
    <td width="33%" align="center"><a href="docs/assets/solaris.jpg"><img src="docs/assets/solaris.jpg" alt="Graduated brass rings around a golden sun and a ringed planet"></a><br><strong>Solaris</strong></td>
    <td width="33%" align="center"><a href="docs/assets/aurora.jpg"><img src="docs/assets/aurora.jpg" alt="Green northern lights over snowy peaks, a frozen lake and a lit cabin"></a><br><strong>Aurora</strong></td>
    <td width="33%" align="center"><a href="docs/assets/cyber.jpg"><img src="docs/assets/cyber.jpg" alt="Cyan and magenta neon over high-rises and twin elevated roads in the rain"></a><br><strong>Cyber</strong></td>
  </tr>
</table>

Choose **Curtain theme** in the menu bar. Start with **Aurelia** (the default), try **Random** for a different scene each time, or pick **Minimal** for black screens without animation. Click any image for the 1280 × 720 render.

## Install and try

Download the DMG, ZIP or tar.gz and compare its SHA-256 hash with the matching entry in `SHA256SUMS.txt`. Copy `AgentCurtain.app` to Applications and open it. The menu bar icon offers a four-second preview, a shortcut switch, diagnostics and Quit. The published builds are ad-hoc signed and have not been notarized. If macOS blocks the app, [check the download and read the warning](docs/USER_GUIDE.md#first-open).

The package includes `bin/agent-curtain` and its symlink `bin/curtain`. Keep the app beside `bin` when using the portable layout. If you copied only the app, use the embedded CLI.

```bash
export PATH="/Applications/AgentCurtain.app/Contents/MacOS:$PATH"
agent-curtain status --json
agent-curtain doctor --json
agent-curtain preview --duration 4
```

### Choose a theme from the command line

```bash
agent-curtain theme
agent-curtain preview --duration 5 --theme solaris
agent-curtain on --theme kyoto --no-keep-awake
agent-curtain off
agent-curtain theme random
agent-curtain on
agent-curtain off
```

`theme NAME`, the menu selection and `on --theme NAME` save the choice. A preview override lasts only until the demo ends. To upgrade, quit any older menu bar instance before opening the new app. Existing shortcut settings carry over.

Run `agent-curtain theme random` to rotate scenes. Opening with **⌃⌘L**, issuing `on` or starting a random preview draws again. Checking status, reconnecting a display or joining an existing task keeps the current scene.

In `status --json`, `data.theme` is the saved choice. `data.active_theme` identifies the selected scene and retains the last result after dismissal. It is `null` until the first activation after the menu bar app starts. Check `data.curtain_visible` for visibility.

The primary screen uses native SceneKit on Metal with 4× MSAA. Swift geometry, physically based materials, Core Graphics textures and HDR bloom supply the artwork without external assets. A transparent input surface keeps pointer events away from the camera. Secondary displays use a matching gradient. The gradient also covers the primary display while the model loads or if Metal is unavailable. The renderer targets 60 fps, or 30 in Low Power Mode. Reduce Motion selects a still composition.

### Display power

**Keep display awake while active** defaults to on, including during previews and in Minimal. Use the menu switch for a lasting change, or `on --no-keep-awake` for a single activation. The app requests an [idle display sleep assertion](https://developer.apple.com/documentation/iokit/kiopmassertiontypepreventuseridledisplaysleep) only while covered. This can increase battery use. Manual locking, lid sleep and security policies still apply. The app releases its own assertion on dismissal, lock, sleep, session switch or exit.

Use `agent-curtain status --json` to see `data.theme`, the effective preference `data.keep_awake_while_active` and whether this app actually holds an assertion in `data.keep_awake_active`. If the request fails, coverage remains visible and `doctor` reports the issue.

For example, put the following in `~/.config/agent-curtain/config.json` to use Yunagi without preventing idle display sleep. Restart after editing the file directly.

```json
{"enabled":true,"key":"L","theme":"yunagi","keep_awake_while_active":false}
```

Window titles and accessibility help identify the curtain as user-requested privacy protection. These descriptions are advisory. Other software may ignore them. Target the intended app directly and leave the corner exit button to the local user.

### Lock on exit in v0.3.1

| Action | Full curtain (`mode: privacy`) | Preview (`mode: preview`) |
| --- | --- | --- |
| Esc with focus, registered ⌃⌘L, menu toggle or CLI `toggle` | Request macOS lock and keep covering the displays until confirmation | Return to the desktop |
| Lower-right button on any display | **Lock Mac (Esc)** | **Exit preview (Esc)** |
| Countdown completes | No countdown | Return to the desktop |
| ⌃⌘Q | Native macOS lock | Native macOS lock |
| `off` or `stop` | Remove coverage without requesting a lock | End preview |

The app first releases its idle display assertion, then calls the private `SACLockScreenImmediate` entry point. A successful call alone never removes coverage. The app waits for a lock notification, a locked session reading or session deactivation. Unlock through macOS as usual. The app never intercepts ⌃⌘Q.

If the private symbol is unavailable, the app requests display sleep with `pmset displaysleepnow`. [The password delay depends on your Mac settings](https://support.apple.com/guide/mac-help/mchlp2270/mac). Sleep alone cannot confirm a pending lock. If the request fails or macOS has not confirmed it after two seconds, the curtain stays up with a **Press ⌃⌘Q to lock Mac** prompt. The timeout only shows a hint.

While `lock_pending` is true, `desktop_available` is false. Stop desktop work even if `state` is still `curtain_active`. A local exit cancels supervised tasks. Their cleanup cannot uncover a pending lock. Use `off` or `stop` only when it is safe to reveal the desktop.

Blank clicks, drags and scrolling leave coverage in place. The focused curtain consumes ⌘Q, ⌘W, ⌘H and ⌘M locally. Other apps retain their own shortcuts when focused. The full curtain omits Quit and Diagnostics from the menu to avoid revealing the desktop. Crashes, forced termination and other processes under the same account can still expose it.

## Pair with agent-desktop

```bash
agent-curtain exec -- agent-desktop status
agent-curtain exec --curtain -- agent-desktop status
agent-curtain exec --curtain --keep-curtain -- agent-desktop status
agent-curtain off
```

For a multi-step job wrap a foreground script in a single `exec --curtain`. The command starts after the app reports visible windows. The CLI checks the session and curtain approximately every 200 ms. If coverage is dismissed or the session becomes unavailable, it requests termination of the direct child. Detached descendants may continue. It never reopens a dismissed curtain on its own.

Concurrent wrappers share coverage. On normal completion the last wrapper removes its temporary curtain without locking, preserving an existing manual curtain. `--keep-curtain` implies `--curtain` and retains coverage after the command returns, including a nonzero exit. A killed CLI may leave a curtain up. Use any exit above.

The same CLI works from Antigravity, Claude Code, Codex or Gemini CLI. Install the [optional skill](skills/agent-curtain/SKILL.md) with `npx skills add Devilsparta/AgentCurtain --skill agent-curtain`. Each tool needs its own permissions.

| Tool or interaction | What to expect under the curtain |
| --- | --- |
| agent-desktop headless AX | Accessibility actions may work without moving a pointer. App support and permissions still matter. |
| Browser CDP / Playwright | Page-level automation usually works independently of desktop window order. |
| Single-window capture, including some [Peekaboo](https://github.com/openclaw/Peekaboo) modes | May show the selected app. Verify the capture backend, target window and permissions. |
| Whole-display screenshot or vision agent | May see only the curtain. Avoid blind clicks. |
| Screen-coordinate clicks or typing | Pointer events land on the curtain. Keyboard events follow focus. |

## Three states

Read `data.state` from `status --json`. A preview counts as active.

| State | curtain_visible | os_screen_locked | Agent behavior |
| --- | --- | --- | --- |
| `unlocked` | false | false | Run authorized commands |
| `curtain_active` | true | false | Prefer AX or CDP |
| `os_screen_locked` | false | true | Stop desktop work. Ask the user to unlock locally |

If `session` is `off_console`, there is no local desktop state. `desktop_available` is false and execution is refused. Check `connection_error` before relying on app status. The session flag and distributed lock notification are undocumented macOS behavior, so readings are advisory.

## CLI

Place `--json` before the child separator. Every command supports an envelope containing version, command, ok and either data or error.

| Command | Behavior |
| --- | --- |
| `start` / `stop` | Launch the menu bar app or close its windows and quit |
| `theme [NAME]` | Inspect or save the theme |
| `on [--theme NAME] [--no-keep-awake]` / `off` / `toggle` | Show, explicitly remove or toggle coverage. Toggling a full curtain requests macOS lock. `lock` is a visual alias for `on` |
| `preview [--duration 4] [--theme NAME]` | Start a 1–60 second demo. An existing privacy curtain is preserved |
| `status` / `doctor` | Read-only state or checks and next steps. No permission prompts |
| `hotkey status` / `enable` / `restore` | Inspect, enable or release the app's own shortcuts |
| `exec [--curtain] [--keep-curtain] -- COMMAND ...` | Check the session before running a command. Plain passthrough replaces the process and checks only on entry |

With `exec --json`, child stdout is routed to stderr so stdout contains just the envelope. Check the child exit code even when `ok` is true.

```json
{"version":"0.3.1","ok":true,"command":"exec","data":{"exit_code":0,"curtain_visible":false,"curtain_locked":false}}
```

## Configuration and limits

To replace L with P, put `{"enabled":true,"key":"P"}` in `~/.config/agent-curtain/config.json` and restart the app. Optionally add `"additional":"K"`. Use distinct ASCII letters at ANSI positions. Modifiers are Control and Command. Q is reserved. Registration conflicts release the shortcut group and appear in diagnostics. No global preferences are edited.

One opaque AppKit window per display uses the system's [assistive technology high window level](https://developer.apple.com/documentation/appkit/nswindow/level-swift.property) and joins Spaces, including auxiliary full-screen windows. The app rebuilds on display changes. Lower-level application windows normally stay underneath. System UI, higher levels, Spaces transitions and display reconnection can interrupt coverage. A window level cannot guarantee continuous privacy or prevent capture.

The local socket at `~/.agent-curtain/run/daemon.sock` accepts bounded JSON messages from the same user ID. Same-user processes can dismiss the curtain. Child commands run in the CLI, never through the socket.

## Build and verify

Use Xcode with Swift 6. If standalone Command Line Tools cannot import Testing, select Xcode for the current shell only.

```bash
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
swift test
./scripts/build-all.sh
./scripts/smoke.sh
./scripts/package-release.sh 0.3.1
```

Tests use protocol doubles for windows, session state, permissions, shortcuts, configuration, power assertions, lock requests and child commands. Socket tests use a private temporary directory. Smoke checks run only help, status and doctor. These checks do not exercise live windows, hotkeys or locking.

Set `APPLE_SIGNING_IDENTITY` for both scripts to use a Developer ID identity. Notarization is separate. The macOS 15 workflows test pushes and pull requests, then publish tagged releases with three packages and SHA-256 checksums.
