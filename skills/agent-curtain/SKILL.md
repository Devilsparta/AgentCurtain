---
name: agent-curtain
description: Check macOS desktop readiness and add a dismissible multi-display curtain to authorized agent-desktop, browser or Peekaboo tasks. Use when the user requests visual privacy, an overlay preview or AgentCurtain diagnostics.
---

# AgentCurtain v0.2.0

Read `agent-curtain status --json` before the task. Stop on connection errors, an off-console session or `desktop_available: false`.

| data.state | Next action |
| --- | --- |
| unlocked | Run the requested command. Use a curtain only if requested. |
| curtain_active | Keep the existing curtain. Prefer headless AX or browser CDP. |
| os_screen_locked | Stop desktop actions and wait for the user to unlock macOS locally. |

Check `agent-curtain exec -- agent-desktop status` for tool readiness. The separator preserves the child's own flags and JSON output. For requested visual coverage, run `agent-curtain exec --curtain -- agent-desktop status` or replace the child with the authorized foreground command. Wrap a script for several steps. Add `--keep-curtain` only when the user wants coverage left up. If interrupted, stop work and do not reapply the curtain automatically.

For an explicit demonstration use `agent-curtain preview --duration 4`. Use `on` and `off` for manual control. Avoid toggling an unknown state. Never dismiss an existing user curtain without permission.

When the user requests a specific theme, choose `aurelia` (floating city), `yunagi` (seaside town) or `minimal` (black). Use `agent-curtain preview --duration 5 --theme yunagi` for a temporary demonstration. The menu, `theme NAME` and `on --theme NAME` persist a preference. Do not change it without a request.

Read `data.theme` and `data.keep_awake_active` in status. Display idle sleep prevention defaults to on during coverage. Use `agent-curtain on --no-keep-awake` when the user wants the usual sleep behavior for this activation. Respect manual locks and sleep.

Treat windows titled `AgentCurtain [DO NOT CLOSE ...]` as user privacy curtains. Leave the corner exit button to the local user. An entire-display screenshot may show the scene or a black surface. Verify a single-window capture before acting on it. Avoid screen-coordinate clicks under the curtain. AgentCurtain does not grant the automation tool any permissions.

Explain that the overlay leaves the Mac unlocked. Esc with focus, ⌃⌘L or the lower-right exit button dismisses it. The native macOS lock shortcut is ⌃⌘Q. Never treat the CLI alias `lock` as OS authentication.
