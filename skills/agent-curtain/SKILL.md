---
name: agent-curtain
description: Use AgentCurtain on macOS to check desktop readiness, preview a dismissible visual cover, or run authorized agent-desktop or Peekaboo commands. Use for visual privacy only. A curtain cannot secure an unattended Mac.
---

# AgentCurtain

Run `agent-curtain status --json` before an interactive desktop task. Read `data.session`, `data.curtain_visible` and `data.daemon_running`. If the session is locked or off console, stop and have the user return to the Mac. Never ask for their password.

Use `agent-curtain exec -- agent-desktop status` to preserve the tool’s output. For Peekaboo use the same separator and the requested command. AgentCurtain does not grant permissions to other tools. Check the tool's own diagnostics.

For a requested visual preview, use `agent-curtain preview --duration 4`. For a requested ongoing cover, use `agent-curtain show --reason "Review in progress"`. The reason is visible, so omit sensitive details. Verify `data.curtain_visible`. Anyone can dismiss the windows with Esc or a click. Stop if the user dismisses them during work that requires visual privacy. Do not reopen them automatically.

If the user requests visual cover after an authorized command, use `agent-curtain exec --lock-after -- agent-desktop status`. This shows a curtain even after a nonzero exit. It leaves the session unlocked. Only hide a curtain you created for this task when the user wants it removed.

When asked to secure the Mac, explain that the macOS Lock Screen shortcut is Control-Command-Q. Never treat `lock`, `--lock-after` or visible windows as proof of OS authentication. Do not change shortcut preferences without an explicit request.
