---
name: agent-curtain
description: Use AgentCurtain to check the local macOS session or add a visible, timed privacy curtain to authorized agent-desktop or Peekaboo tasks on an unlocked Mac. Use for a requested preview, protected command or multi-step lease. Stop at a locked or off-console session.
---

# AgentCurtain

Run `agent-curtain status --json` before a desktop task. Use `agent-desktop status` or the chosen tool's own diagnostics for its permissions. If the session is `screen_locked` or `off_console`, stop and ask the user to return to the Mac and unlock normally. Recheck before resuming. Do not ask for credentials.

- For ordinary output use `agent-curtain exec -- agent-desktop status` or `agent-curtain exec -- peekaboo --help`. Options after the separator belong to the child.
- To demonstrate the overlay use `agent-curtain preview-curtain --duration 4` when the user wants a preview. It takes over all displays briefly.
- Only use protected mode when the user has authorized covering the screens and locking on interruption. Check `agent-curtain doctor --json`. Put a short, non-sensitive description on screen. Prefer one invocation such as `agent-curtain exec --always-curtain --ttl 120 --reason "Inspect windows" -- agent-desktop status`. If monitoring or coverage fails, stop. Never silently retry without protection.
- For multiple commands under one curtain, make sure the user expects a lock at the end. Start with `agent-curtain lease start --ttl 120 --reason "Inspect windows" --json`. Save `data.lease_id` and `data.expires_at`. Check that `agent-curtain lease status --json` still reports that ID before each step. Stop work immediately on loss, takeover or error. Only renew within the authorized time budget with `agent-curtain lease renew --lease-id "$id" --ttl 120`.
- Always run `agent-curtain lease stop --lease-id "$id"` in cleanup, including after failure. Stop only the lease you created. A standalone lease does not own independently launched commands. Prefer wrapping a foreground script in protected exec if cancellation must terminate the work.
- If a lock request fails, alert the user to lock the Mac manually. Report errors accurately. Never assume a curtain provides authentication or blocks capture.
