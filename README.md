# AgentCurtain

[![Latest Release](https://img.shields.io/github/v/release/Devilsparta/AgentCurtain?display_name=tag)](https://github.com/Devilsparta/AgentCurtain/releases/latest)

[简体中文](README.zh-CN.md) · **[📖 User Guide (5-Minute Quick Start)](docs/USER_GUIDE.md)** · [Download Latest](https://github.com/Devilsparta/AgentCurtain/releases/latest) · macOS 14+ · Apple Silicon · MIT

AgentCurtain is an independent, open-source privacy curtain for macOS AI computer-use agents. Press **⌃⌘L** to cover your displays while tools work through Accessibility or browser APIs. Choose from six native Metal scenes, up to 120 fps, timed sleep prevention, native `⌘Tab` / `⌥⌘Esc` lockdown, focus protection and Lock-on-Exit.

https://github.com/user-attachments/assets/9a07ac83-cae5-44e8-a87f-ff73c0c93d20

> **Honest security boundary.** While the full curtain is active, it blocks shoulder surfing, stray clicks/drags, plain keyboard input, **⌘Q**, **⌘Tab** app/Space switching, **⌥⌘Esc** Force Quit bypasses and background focus theft—and local exit (**Esc**, **⌃⌘L**, or the corner button) triggers native macOS lock first with zero desktop flash. To keep Accessibility (AX), browser CDP, single-window capture and CLI/MCP agents running, the underlying macOS user session stays unlocked (whole-screen screenshot + global coordinate click modes see the curtain by design), so it does not defend against USB/HID hardware injection or physical tampering. **⌃⌘Q** triggers native macOS lock directly at any time. AgentCurtain never asks for credentials, changes authentication settings or installs a global keyboard hook.

**New here?** Follow the [installation guide](docs/USER_GUIDE.md#install), then choose **Preview for 4 seconds** in the menu bar. The preview returns you directly to your desktop.

## New in v0.5.1 · Dual independent HUDs

- **Top right · Blocking prompts.** The amber alert shows the number of pending prompts and how long the oldest has waited, with the timer in your language. While the curtain is active, AgentCurtain checks visible controls and reads limited local session data for Claude Code, Codex and Antigravity.
- **Top left · System notifications.** The blue bar keeps up to 50 recent notifications in memory and clears them when the curtain closes. AgentCurtain can count deliveries silenced by full-screen presentation mode and match them to visible Accessibility (AX) banners to avoid double counting. Detection is best effort. Full-screen input and presentation restrictions stay in place.

Both HUDs are read-only. Set each position and privacy level independently. The notification bar moves automatically if the two overlap. Choose counts only (`count`, the default), app names (`apps`) or sanitized text (`preview`). CLI status follows the same settings. Redaction can miss private details, so keep `count` on shared screens.

```bash
agent-curtain prompt-hud mode apps
agent-curtain notifications mode count
agent-curtain notifications position top-left
agent-curtain notifications --json
```

## New in v0.5.0 · Waiting prompts and closed-lid sessions

**Prompt Alerts (HUD)** shows the number of waiting prompts and the oldest wait in the top-right corner. Press Esc or ⌃⌘L to lock the Mac, then unlock to review. The overlay accepts no input. Choose Frosted Pill, Mono Ribbon or Warm Ambient. Detailed mode exposes the app and a sanitized summary to anyone nearby.

**Closed-Lid Protection** defaults to Off. With the app in `/Applications`, choose While Curtain Active or 1, 2 or 4 hours and authorize the optional helper through macOS. Each full activation starts a separate lease. Expiry, the battery guard and disconnection release only the helper's own setting. Expiry leaves the curtain up. Rendering pauses with the lid shut and no active external display. See the [user guide](docs/USER_GUIDE.md#alerts).

```bash
agent-curtain prompt-hud
agent-curtain prompt-hud style ambient
agent-curtain prompt-hud position top-center
agent-curtain power lid
agent-curtain status --json
```

## Themes in v0.5.0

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

**Homebrew** installs the app and both commands, `agent-curtain` and `curtain`.

```bash
brew install --cask devilsparta/tap/agent-curtain
```

**Manual installation (DMG)**

Quit any older menu bar instance before upgrading. Download `AgentCurtain-*-macos-arm64.dmg` from the [latest release](https://github.com/Devilsparta/AgentCurtain/releases/latest) and verify it against [SHA256SUMS.txt](https://github.com/Devilsparta/AgentCurtain/releases/latest/download/SHA256SUMS.txt). ZIP and tar.gz downloads have separate entries.

Official releases (v0.5.1+) are signed with Developer ID Application (`AK9547694P`) and notarized by Apple (with stapled tickets).

Copy `AgentCurtain.app` to Applications and open it. If macOS displays a warning, see [first-open troubleshooting](docs/USER_GUIDE.md#first-open). The menu bar icon offers a four-second preview, a shortcut switch, diagnostics and Quit.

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

The primary screen uses native SceneKit on Metal with 4× MSAA. Swift geometry, physically based materials, Core Graphics textures and HDR bloom supply the artwork without external assets. A transparent input surface keeps pointer events away from the camera. Secondary displays use a matching gradient. The gradient also covers the primary display while the model loads or if Metal is unavailable.

### Playback and power from the menu bar

Choose settings before showing the curtain. Changes from the menu or CLI are saved and take effect without uncovering the desktop or restarting the camera orbit. Omit the last argument to inspect the current settings.

| Menu | Command | What changes |
| --- | --- | --- |
| Motion speed | `agent-curtain speed [still\|slow\|normal\|brisk]` | 0×, 0.5×, 1× (default), 1.5× |
| Frame rate | `agent-curtain fps [auto\|120\|60\|30\|15\|static]` | Auto targets 60 fps or 30 in Low Power Mode. Static holds a single composition |
| Power & keep awake | `agent-curtain power [off\|curtain\|30m\|1h\|2h\|4h]` | Allow idle sleep, stay awake during coverage (default), or set a time limit |
| Low battery guard | `agent-curtain power guard [0\|10\|20\|30]` | Release on battery at or below the chosen percentage. Default 20%. Zero disables the guard |

**120 fps ProMotion** requests the highest preset. [SceneKit chooses the actual rate](https://developer.apple.com/documentation/scenekit/scnview/preferredframespersecond) according to display capabilities. A 60 Hz screen tops out at 60 fps. GPU load also matters. Still, Static and Reduce Motion pause continuous rendering. To resume, choose a moving speed and a non-static rate with Reduce Motion off.

During coverage, including previews, AgentCurtain requests temporary IOKit protection from both display and system idle sleep. The timer starts when coverage begins or you select a timed preset while covered. Expiry releases both requests and leaves the curtain up. The guard suspends them on low battery. Connecting power restores them if time remains. Dismissal, lock requests, sleep, session changes and quitting release them. `on --no-keep-awake` opts out for one activation. Idle assertions alone cannot prevent lid sleep. The optional closed-lid helper changes a system-wide power setting for the lease. Security policies and network interruptions can still stop a job.

Inspect `status --json` under `data` or `doctor --json` under `data.status`. Look for `motion_speed`, `frame_rate`, `display_max_hz`, `power_source`, `battery_percent` when available, `low_power_mode`, `keep_awake_active`, `keep_awake_remaining_minutes` and `keep_awake_reason` (including `expired` or `low_battery`). The menu hides system settings, diagnostics and Quit during full coverage.

Existing `~/.config/agent-curtain/config.json` files still work. With no `power_mode`, a legacy `keep_awake_while_active: false` selects Off. An explicit `power_mode` takes precedence. This example uses a one-hour timer. Restart the app after manual edits.

```json
{
  "enabled": true,
  "key": "P",
  "additional": "K",
  "theme": "random",
  "motion_speed": "slow",
  "frame_rate": "auto",
  "power_mode": "timed",
  "keep_awake_minutes": 60,
  "keep_awake_while_active": true,
  "low_battery_guard_percent": 20
}
```

Window titles and accessibility help identify the curtain as user-requested privacy protection. These descriptions are advisory. Other software may ignore them. Target the intended app directly and leave the corner exit button to the local user.

### Full curtain lockdown, watchdog & Lock-on-Exit in v0.5.0

| Action | Full curtain (`mode: privacy`) | Preview (`mode: preview`) |
| --- | --- | --- |
| Esc with focus, registered ⌃⌘L, menu toggle or CLI `toggle` | Clear presentation lockdown, request macOS lock and keep the windows in place until unlock or session return | Return to the desktop |
| Lower-right button on any display | **Lock Mac (Esc)** | **Exit preview (Esc)** |
| `⌘Tab`, Space gestures, `⌥⌘Esc` / `⇧⌥⌘Esc` | Disabled natively via `NSApp.presentationOptions` (zero global hooks, zero extra permissions) | Normal macOS behavior |
| Background app steals focus | Reclaimed automatically during standalone full curtain (paused during `exec --curtain`) | Normal macOS behavior |
| Countdown completes | No countdown | Return to the desktop |
| ⌃⌘Q | Native macOS lock (immediately clears presentation options and hides on unlock) | Native macOS lock |
| `off` or `stop` | Clear presentation lockdown and remove coverage without requesting a lock | End preview |

While a full curtain is active (not `preview`, not `lock_pending`, not `os_screen_locked`), AgentCurtain sets `NSApp.presentationOptions = [.hideDock, .hideMenuBar, .disableProcessSwitching, .disableForceQuit]` at the macOS WindowServer layer—with zero global keyboard hooks and zero extra permissions. During standalone full coverage (outside `exec --curtain`), if a background app unexpectedly steals activation or the primary curtain loses key status, AgentCurtain immediately reclaims focus so physical keystrokes never land in underlying apps. Presentation options reset to `[]` immediately on `lock_pending`, `os_screen_locked`, dismissal or exit.

Because `⌥⌘Esc` is disabled during full coverage, an independent background heartbeat watchdog thread monitors main-thread responsiveness every 1.5s using monotonic awake-only uptime (`CLOCK_UPTIME_RAW`, which pauses during system sleep so waking never triggers a false alarm). If the UI/Metal main thread stalls for more than 4.5s of awake uptime, the background thread invokes preloaded `SACLockScreenImmediate()` to lock macOS first (zero desktop exposure), waits 300 ms, and terminates the wedged process cleanly with `_exit(0)`.

The app releases both idle sleep assertions and clears presentation options before calling the private `SACLockScreenImmediate` entry point. It leaves ⌃⌘Q to macOS. A lock signal can arrive while the lock screen is still fading in, especially on high-refresh external displays. The full curtain stays behind the lock screen. Two seconds after the first lock or session deactivation signal, AgentCurtain stops continuous rendering and retains the opaque windows. Sleep freezes them immediately. Unlocking or returning to the session removes them without switching focus, even during those first two seconds.

If the private symbol is unavailable, the app requests display sleep with `pmset displaysleepnow`. [The password delay depends on your Mac settings](https://support.apple.com/guide/mac-help/mchlp2270/mac). Sleep alone cannot confirm a pending lock. If the request fails or macOS has not confirmed it after two seconds, the curtain stays up with a **Press ⌃⌘Q to lock Mac** prompt (with presentation options already cleared). The timeout only shows a hint.

While `lock_pending` is true, `desktop_available` is false. Stop desktop work even if `state` is still `curtain_active`. A local exit cancels supervised tasks. Their cleanup cannot uncover a pending lock. Use `off` or `stop` only when it is safe to reveal the desktop.

Blank clicks, drags and scrolling leave coverage in place. The focused curtain consumes ⌘Q, ⌘W, ⌘H and ⌘M locally. The full curtain omits Quit and Diagnostics from the menu to avoid revealing the desktop. Because the underlying macOS session remains unlocked so AX, CDP, single-window capture and CLI/MCP agents can run (whole-screen vision + global click modes see the curtain by design), AgentCurtain does not defend against USB/HID hardware injection, physical tampering or same-account processes explicitly calling `off`/`stop`.

## Work with AI agents

Use AgentCurtain with Claude Computer Use, Codex, Antigravity, OpenClaw, Doubao, WorkBuddy, Peekaboo, agent-desktop, Claude Code, Gemini CLI and browser automation tools. Compatibility depends on the interaction method. Whole-screen vision tools may see only the curtain. These examples use [agent-desktop](https://github.com/vercel-labs/agent-desktop).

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
| `prompt-hud [mode MODE\|style STYLE\|position POSITION]` | Inspect the prompt HUD or change its privacy mode, style or position |
| `notifications [mode MODE\|position POSITION]` | Inspect the system notification bar or change its privacy mode or position |
| `power lid [off\|curtain\|always\|1h\|2h\|4h]` | Check or set the closed-lid keep-awake policy |

With `exec --json`, child stdout is routed to stderr so stdout contains just the envelope. Check the child exit code even when `ok` is true.

```json
{"version":"0.5.1","ok":true,"command":"exec","data":{"exit_code":0,"curtain_visible":false,"curtain_locked":false}}
```

## Configuration and limits

To replace L with P, put `{"enabled":true,"key":"P"}` in `~/.config/agent-curtain/config.json` and restart the app. Optionally add `"additional":"K"`. Use distinct ASCII letters at ANSI positions. Modifiers are Control and Command. Q is reserved. Registration conflicts release the shortcut group and appear in diagnostics. No global preferences are edited.

One opaque AppKit window per display uses the system's [assistive technology high window level](https://developer.apple.com/documentation/appkit/nswindow/level-swift.property) and joins Spaces, including auxiliary full-screen windows. The app rebuilds on display changes. Lower-level application windows normally stay underneath. System UI, higher levels, Spaces transitions and display reconnection can interrupt coverage. A window level cannot guarantee continuous privacy or prevent capture.

The local socket at `~/.agent-curtain/run/daemon.sock` accepts bounded JSON messages from the same user ID. Same-user processes can dismiss the curtain. Child commands run in the CLI, never through the socket.

## Build and verify

Use Xcode with Swift 6. If standalone Command Line Tools cannot import Testing, select Xcode for the current shell only.

```bash
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
swift test -Xswiftc -warnings-as-errors
./scripts/build-all.sh
./scripts/smoke.sh
./scripts/package-release.sh 0.5.1
```

Tests use protocol doubles for windows, session state, permissions, shortcuts, configuration, power assertions, lock requests and child commands. Socket tests use a private temporary directory. Smoke checks use read-only commands. These checks do not exercise live windows, hotkeys or locking.

Run `./scripts/release.sh <version>` locally to sign with Developer ID, notarize with Apple, staple the tickets and publish the release. The GitHub Actions [release.yml](.github/workflows/release.yml) workflow is a manual fallback (`workflow_dispatch`) and does not run on tag pushes.
