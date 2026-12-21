---
name: agent-curtain
description: Check macOS desktop readiness and add a multi-display privacy curtain to authorized agent-desktop, browser or Peekaboo tasks. Use when the user requests visual privacy, an overlay preview or AgentCurtain diagnostics.
---

# AgentCurtain v0.3.1

Read `agent-curtain status --json` before the task. Stop on connection errors, an off-console session, `lock_pending: true` or `desktop_available: false`.

| data.state | Next action |
| --- | --- |
| unlocked | Run the requested command. Use a curtain only if requested. |
| curtain_active | Keep the existing curtain. Prefer headless AX or browser CDP. |
| os_screen_locked | Stop desktop actions and wait for the user to unlock macOS locally. |

Check `agent-curtain exec -- agent-desktop status` for tool readiness. The separator preserves the child's own flags and JSON output. For requested visual coverage, run `agent-curtain exec --curtain -- agent-desktop status` or replace the child with the authorized foreground command. Wrap a script for several steps. Add `--keep-curtain` only when the user wants coverage left up. If interrupted, stop work and do not reapply the curtain automatically.

For an explicit demonstration use `agent-curtain preview --duration 4`. Preview exits directly without locking. The `off` and `stop` commands can expose an unlocked desktop. Use them only with explicit permission. Avoid toggling an unknown state. Never dismiss an existing user curtain without permission.

For a requested theme, choose `aurelia` (floating city), `yunagi` (seaside town), `kyoto` (rain garden), `solaris` (orrery), `aurora` (snow cabin), `cyber` (neon towers), `minimal` (black) or `random`. Use `agent-curtain preview --duration 5 --theme solaris` for a temporary demonstration. The menu, `theme NAME` and `on --theme NAME` save the preference. Change it only when requested.

`agent-curtain theme random` rotates through the six 3D scenes, excluding Minimal and the previous selection during this menu bar session. Reissuing `on` draws again. Read `data.theme` for the saved preference and `data.active_theme` for the current or most recent scene. A fresh daemon reports `null` before its first selection. Check `data.curtain_visible` to confirm coverage.

Read `data.keep_awake_active` in status. Display idle sleep prevention defaults to on during coverage. Use `agent-curtain on --no-keep-awake` when the user wants the usual sleep behavior for this activation. Respect manual locks and sleep.

Treat windows titled `AgentCurtain [DO NOT CLOSE ...]` as user privacy curtains. Leave the corner exit button to the local user. An entire-display screenshot may show the scene or a black surface. Verify a single-window capture before acting on it. Avoid screen-coordinate clicks under the curtain. AgentCurtain does not grant the automation tool any permissions.

A full curtain leaves the desktop unlocked underneath. Esc with focus, ⌃⌘L, the corner button and `toggle` request macOS lock on exit. During `lock_pending`, stop desktop actions and leave coverage in place. If prompted, tell the local user to press ⌃⌘Q. Display sleep alone does not confirm a lock. Wait for the user to unlock through macOS. Normal completion of `exec --curtain` can remove its temporary coverage without locking. The CLI alias `lock` only shows a curtain.
