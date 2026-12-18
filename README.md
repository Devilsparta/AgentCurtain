# AgentCurtain

[简体中文](README.zh-CN.md) · MIT · macOS 14+ · Apple Silicon

AgentCurtain 0.1.0 wraps a desktop command in an optional, visible privacy curtain. The command still runs as the signed-in user. **Unlock the Mac yourself first.** A locked or off-console session stops execution before the command starts. This edition contains no authentication plug-in, privileged service, system installer or automatic unlock.

## Quick start

Build with Swift 6 and the full Xcode toolchain. If Command Line Tools cannot find the Testing module, select Xcode for this shell only. The GUI can stay closed.

```bash
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
swift test
./scripts/build-all.sh
./scripts/smoke.sh
export PATH="$PWD/dist/bin:$PATH"
curtain doctor --json
curtain exec -- echo "hello curtain"
```

For a downloaded archive, verify it with the matching entry in `SHA256SUMS.txt`. Extract the whole directory and add its `bin` to PATH. Keep the sibling app in place. The default build uses ad-hoc signatures. macOS may block downloaded builds. Use a local source build or a trusted notarized distribution.

**Preview** covers every display temporarily. Move the pointer or press a key to exit. It uses local window events and never requests a lock.

```bash
curtain preview-curtain --duration 4 --reason "AgentCurtain Privacy Shield Demo"
```

## Using desktop agents

Use [agent-desktop](https://github.com/vercel-labs/agent-desktop) or [Peekaboo](https://github.com/openclaw/Peekaboo) for inspection and interaction. AgentCurtain forwards the argument vector. It does not implement clicks or request the tool's permissions.

```bash
curtain exec -- agent-desktop status
curtain exec -- agent-desktop snapshot --help
curtain exec -- peekaboo --help
```

Antigravity, Claude Code, Codex and Gemini CLI can call the same commands from a shell. This is a command-line integration. No editor extensions or MCP server are bundled. Load [the skill](skills/agent-curtain/SKILL.md) from a checkout with `npx skills add . --skill agent-curtain`. Once published, use `npx skills add Devilsparta/AgentCurtain --skill agent-curtain`.

### Protected execution

**This can lock the Mac and terminate the foreground job.** Save your work first. Check Input Monitoring for Guardian in System Settings. Without an active listener and visible windows the job will not start. The reason is visible on the primary display. Keep secrets out of it.

```bash
curtain exec --always-curtain --ttl 120 --reason "Inspect windows" -- agent-desktop status
```

Normal child exit removes the curtain and preserves the exit code. Physical takeover, timeout, signal or loss of monitoring cancels the managed child and requests a lock. A separate watchdog requests a lock on unexpected Guardian pipe loss. The watchdog cannot recover a hung process or guarantee termination of surviving descendants.

### Multiple steps

**Stopping or expiring a standalone lease requests a system lock.** This example requires Bash and jq. Use one managed foreground script instead when cancellation must also stop the commands.

```bash
set -euo pipefail
id=$(curtain lease start --ttl 120 --reason "Window inventory" --json | jq -er '.data.lease_id')
trap 'curtain lease stop --lease-id "$id"' EXIT
check_lease() {
  curtain lease status --json | jq -e --arg id "$id" '.data.lease.lease_id == $id' >/dev/null
}
check_lease
agent-desktop status
curtain lease renew --lease-id "$id" --ttl 120
check_lease
agent-desktop snapshot --help
```

## Command reference

Every command accepts `--json` before the child separator. `curtain` is a symlink to `agent-curtain`.

| Command | Effect |
| --- | --- |
| `status` | Session, local broker connection, app and system component inventory, permission preflights and active lease if any |
| `doctor` | Read-only checks and next steps, without requesting permissions |
| `preview-curtain [--duration 4] [--reason TEXT]` | Local demo with countdown |
| `exec [--always-curtain] [--ttl 120] [--reason TEXT] -- COMMAND ...` | Default passthrough replaces the CLI process and inherits standard streams. TTL applies to protected mode |
| `lease start [--ttl 120] [--reason TEXT]` | Start one user-session curtain, returning its UUID and ISO 8601 expiry |
| `lease renew --lease-id UUID [--ttl 120]` | Set a new deadline from now |
| `lease status` | Return active state and lease when present |
| `lease stop [--lease-id UUID]` | Stop the matching lease or the current one if the ID is omitted |
| `enable --dry-run` | Inspect the portable layout and report zero system changes. Real enable and disable return an unsupported error |

Durations are whole seconds from 1 to 3600. In JSON mode child stdout goes to stderr, leaving one envelope on stdout. A nonzero child exit still counts as a completed execution. Inspect `exit_code` and the CLI exit status.

```json
{"version":"0.1.0","ok":true,"command":"exec","data":{"mode":"passthrough","exit_code":0}}
```

```json
{"version":"0.1.0","ok":false,"command":"exec","error":{"code":"screen_locked","message":"An unlocked local desktop is required.","recovery":"Ask the user to unlock macOS at the console, then retry."}}
```

## Architecture and limits

```mermaid
flowchart LR
  CLI --> Gate[Console session check]
  Gate -->|locked or off console| Stop[Return error]
  Gate -->|unlocked| Direct[Replace process]
  Gate -->|protected| Guardian[Guardian app]
  Guardian --> Screens[One window per display]
  Guardian --> Input[Listen-only input tap]
  Guardian --> Job[Managed child or standalone lease]
  CLI <-->|local JSON socket| Guardian
  Guardian -->|pipe| Watchdog
```

- The broker lives inside Guardian. A private directory, peer UID checks, size limits and bounded reads protect the control socket. Same-user processes can see and manage the lease. No executable commands or unlock operations are accepted over IPC.
- The overlay reduces casual observation. It cannot prevent capture, control other apps, suppress input or guarantee continuous coverage across Spaces, hot-plug events or sleep. Screenshots may show the curtain. The system lock flag and lock request use undocumented macOS behavior and may change. Confirm the lock yourself when privacy matters.
- The filter ignores marked events and positive source PIDs. Key, click and scroll events from PID zero interrupt immediately. Pointer motion accumulates until it exceeds six units. These heuristics may misclassify input. Event contents are never logged. No hard latency bound is guaranteed.
- A standalone lease has no ownership of separate tools. Session state is sampled. Default passthrough only checks once. A lock request may fail. Save work and supervise important tasks.

## Verification and distribution

`swift test` uses in-memory doubles for the session, permissions, input and lock requests. It also exercises a real temporary socket and harmless subprocesses. `./scripts/smoke.sh` runs read-only diagnostics, a dry run and harmless passthrough checks. It does not start a curtain or a protected lease.

`./scripts/package-release.sh 0.1.0` produces tar.gz, ZIP and SHA-256 checksums under `dist/release`. CI runs on push and pull requests. Release runs for a matching version tag or a manual dispatch at the tagged commit. Both workflows use macOS 15.

For Developer ID distribution, build first, then set `DEVELOPER_ID` to your Developer ID Application identity and `NOTARY_PROFILE` to an existing Keychain profile. Run `./scripts/notarize-release.sh` only when you intend to submit to Apple. It signs the app and CLI with hardened runtime, submits the app, staples and validates its ticket, repackages and submits the ZIP. ZIP archives cannot be stapled. See [Apple’s notarization workflow](https://developer.apple.com/documentation/security/customizing-the-notarization-workflow).
