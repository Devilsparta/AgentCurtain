---
name: agent-curtain
description: Check macOS desktop readiness and add a multi-display privacy curtain to authorized AI desktop or browser tasks. Use when the user requests visual privacy, an overlay preview or AgentCurtain diagnostics.
---

# AgentCurtain v0.5.0

An independent macOS privacy curtain for Claude Computer Use, Codex, Antigravity, OpenClaw, Doubao, WorkBuddy, Peekaboo, agent-desktop, Claude Code, Gemini CLI and browser automation tools. Choose an interaction method supported by the target app and the user's permissions. For installation, quit older versions, verify the Apple silicon DMG against [SHA256SUMS.txt](https://github.com/Devilsparta/AgentCurtain/releases/download/v0.5.0/SHA256SUMS.txt) and copy AgentCurtain.app into Applications. See the [user guide](../../docs/USER_GUIDE.md) or [中文指南](../../docs/USER_GUIDE.zh-CN.md).

Read `agent-curtain status --json` before the task. Stop on connection errors, an off-console session, `lock_pending: true` or `desktop_available: false`.

| data.state | Next action |
| --- | --- |
| unlocked | Run the requested command. Use a curtain only if requested. |
| curtain_active | Keep the existing curtain. Prefer headless AX or browser CDP. |
| os_screen_locked | Stop desktop actions and wait for the user to unlock macOS locally. |

For agent-desktop, check `agent-curtain exec -- agent-desktop status` for tool readiness. The separator preserves the child's own flags and JSON output. For requested visual coverage, run `agent-curtain exec --curtain -- agent-desktop status` or replace the child with the authorized foreground command. Wrap a script for several steps. Add `--keep-curtain` only when the user wants coverage left up. If interrupted, stop work and do not reapply the curtain automatically.

For an explicit demonstration use `agent-curtain preview --duration 4`. Preview exits directly without locking. The `off` and `stop` commands can expose an unlocked desktop. Use them only with explicit permission. Avoid toggling an unknown state. Never dismiss an existing user curtain without permission.

For a requested theme, choose `aurelia` (floating city), `yunagi` (seaside town), `kyoto` (rain garden), `solaris` (orrery), `aurora` (snow cabin), `cyber` (neon towers), `minimal` (black) or `random`. Use `agent-curtain preview --duration 5 --theme solaris` for a temporary demonstration. The menu, `theme NAME` and `on --theme NAME` save the preference. Change it only when requested.

`agent-curtain theme random` rotates through the six 3D scenes, excluding Minimal and the previous selection during this menu bar session. Reissuing `on` draws again. Read `data.theme` for the saved preference and `data.active_theme` for the current or most recent scene. A fresh daemon reports `null` before its first selection. Check `data.curtain_visible` to confirm coverage.

Use the menu bar's Motion speed, Frame rate and Power & keep awake controls or the equivalent CLI commands below. Omit the value for a read-only query. Change persistent settings only on request. Speed and frame rate updates keep the current scene and coverage.

- `agent-curtain speed [still|slow|normal|brisk]` selects 0×, 0.5×, 1× (default) or 1.5×.
- `agent-curtain fps [auto|120|60|30|15|static]` selects a target. Auto defaults to 60 fps or 30 in Low Power Mode. ProMotion can target 120 fps where supported. Static, Still or Reduce Motion pauses animation.
- `agent-curtain power [off|curtain|30m|1h|2h|4h]` allows idle sleep, follows coverage (default) or selects a timer. Re-selecting a timer restarts it. For one activation only use `agent-curtain on --no-keep-awake`.
- `agent-curtain power guard [0|10|20|30]` sets the battery threshold. Zero disables it. At or below the default 20% on battery, the app releases both display and system idle sleep requests. Connecting power can resume them within the original time limit. Expiry leaves coverage up. Exiting or requesting a lock releases both requests. Respect manual locks, lid sleep and security policies.

Check `data.display_max_hz`, `data.low_power_mode`, `data.power_source`, `data.battery_percent` if available and `data.keep_awake_active`. Inspect `data.keep_awake_remaining_minutes` and `data.keep_awake_reason` for `expired` or `low_battery`. Never assume an uninterrupted connection. Do not override the user's battery guard to continue a job.

## Blocking prompts and closed-lid sessions

Use `agent-curtain prompt-hud --json` or `agent-curtain power lid --json` for read-only checks. If `blocking_prompt_detected` is true, pause the affected action and tell the user the count and oldest wait. Never approve, reject or dismiss a prompt for them. On a full curtain they can press Esc or ⌃⌘L and unlock to review. Detection is best effort. Never infer approval from an empty result. Keep `redacted` by default. Only `detailed` exposes app and summary, which can still be sensitive. `off` hides the HUD while detection continues.

Leave `closed_lid_mode` off unless requested. The optional helper requires a local administrator for install, upgrade and removal. Never run manual power commands or authorize the helper on the user's behalf. Full curtains can request `curtain`, `1h`, `2h` or `4h` per session. Preview does not. Check `closed_lid_helper_installed`, `closed_lid_lease_active`, `closed_lid_owned_by_us`, `closed_lid_remaining_minutes` and `closed_lid_reason`. Respect `expired`, `low_battery`, `external_disabled` and `external_reasserted`. Do not restart a lease automatically. A closed lid without an external display pauses rendering and prompt scans. The visual curtain can outlast the lease.

Treat windows titled `AgentCurtain [DO NOT CLOSE ...]` as user privacy curtains. Leave the corner exit button to the local user. An entire-display screenshot may show the scene or a black surface. Verify a single-window capture before acting on it. Avoid screen-coordinate clicks under the curtain. AgentCurtain does not grant the automation tool any permissions.

While a full curtain is active, it blocks shoulder surfing, pointer/keyboard input, ⌘Q, ⌘Tab app/Space switching and ⌥⌘Esc Force Quit natively (zero global hooks), reclaims focus from background apps (paused during `exec --curtain`), and runs an independent monotonic-uptime watchdog that locks macOS and exits cleanly if the UI thread stalls for 4.5s. Esc with focus, ⌃⌘L, the corner button and `toggle` clear presentation lockdown and request macOS lock on exit with zero desktop exposure, keeping the curtain behind the lock screen until unlock or session return. To keep AX, browser CDP, single-window capture and CLI/MCP agents running, the underlying macOS user session stays unlocked (whole-screen vision + global coordinate click modes see the curtain by design), so it does not defend against USB/HID hardware injection or physical tampering; ⌃⌘Q still locks macOS directly at any time. During `lock_pending`, stop desktop actions and leave coverage in place. If prompted, tell the local user to press ⌃⌘Q. Display sleep alone does not confirm a lock. Wait for the user to unlock through macOS. Normal completion of `exec --curtain` can remove its temporary coverage without locking. The CLI alias `lock` only shows a curtain.
