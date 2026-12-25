# AgentCurtain User Guide · Get started in 5 minutes

[简体中文](USER_GUIDE.zh-CN.md) · [⬅️ Back to README](../README.md) · [Download the latest version](https://github.com/Devilsparta/AgentCurtain/releases/latest)

AgentCurtain is an independent open-source privacy curtain for all macOS AI computer-use agents. You can set scenes, speed, frame rate and power from the menu bar alone.

**Try four seconds first.** After installation, click the two overlapping rectangles in the menu bar and choose **Preview for 4 seconds**. If a floating city appears and your desktop comes back on its own, you're ready. For everyday use, the first three steps are all you need.

## Contents

1. [What does the curtain do?](#why)
2. [Step 1 · Download and install](#install) ([trouble opening the app](#first-open) · [optional terminal setup](#cli))
3. [Step 2 · Explore six scenes in 30 seconds](#gallery)
4. [Step 3 · Everyday shortcuts](#keys) · [Speed, 120 fps and power](#controls) · [Alerts and lid](#alerts)
5. [Step 4 · Work with desktop AI agents](#agents)
6. [Tips and preferences](#tips)
7. [FAQ, privacy limits, updates and removal](#faq)

<a name="why"></a>

## What does the curtain do?

Imagine your assistant is sorting files in Finder while you're taking a call at your desk. If you lock your Mac with **⌃⌘Q**, macOS brings up the lock screen. Tools that need the desktop can no longer interact with it as usual.

Press **⌃⌘L** to put a scene on every display. People passing by see the scene. An accidental click on the scenery stays there. Your Mac stays unlocked, so tools like [agent-desktop](https://github.com/vercel-labs/agent-desktop) can often keep working by addressing buttons and lists inside Finder directly.

> **Full curtain lockdown & Lock-on-Exit in v0.5.0.** While the full curtain is active, it blocks shoulder surfing, stray clicks/drags, plain keyboard input, **⌘Q**, **⌘Tab** app/Space switching, **⌥⌘Esc** Force Quit bypasses and background focus theft (with zero global keyboard hooks or extra permissions). Press **Esc**, **⌃⌘L** again, or click the lower-right button to exit: AgentCurtain immediately clears presentation lockdown and triggers native macOS lock first with zero desktop flash, then freezes rendering after two seconds (or immediately on sleep) and clears on Touch ID / password unlock.

**Honest comparison with native macOS lock:** To keep Accessibility (AX), browser CDP, single-window capture and CLI/MCP agents working in the background, the underlying macOS user session stays unlocked (note: whole-screen screenshot + global coordinate click modes see the curtain itself by design). Therefore it does not defend against USB/HID hardware injection or physical tampering. You can still press **⌃⌘Q** anytime to trigger native macOS lock directly.

<a name="install"></a>

## Step 1 · Download and install

You don't need Xcode or any programming experience.

**Already use Homebrew?** On an Apple silicon Mac running macOS 14 or later, open Terminal and run this command.

```bash
brew install --cask devilsparta/tap/agent-curtain
```

Open **AgentCurtain** from Applications and [try a preview](#gallery). Homebrew sets up both `agent-curtain` and `curtain`, so you can skip the DMG and PATH steps. If macOS blocks the app, see [first launch](#first-open).

**Manual installation (DMG)**

1. Choose **Apple menu → About This Mac**. Look for an Apple M-series chip and **macOS 14 or later**. This download is for Apple silicon only.
2. Open the [latest GitHub release](https://github.com/Devilsparta/AgentCurtain/releases/latest). Expand **Assets** and choose the file ending in **`-macos-arm64.dmg`**. For [v0.5.0](https://github.com/Devilsparta/AgentCurtain/releases/tag/v0.5.0), that's `AgentCurtain-0.5.0-macos-arm64.dmg`. Skip the Source code links.
3. [Check your download](#verify), then double-click the DMG in Downloads. Drag **AgentCurtain.app** to **Applications** in the Finder sidebar. Wait for the copy to finish, then eject the disk image.
4. Open Applications and double-click **AgentCurtain**. Look at the top right of your screen. The app lives in the menu bar and has no regular window. Hover over the two overlapping rectangles to see the name “AgentCurtain,” then [try a preview](#gallery).

<a name="verify"></a>

<details>
<summary><strong>How do I check the download?</strong> See an example for v0.5.0</summary>

Download `SHA256SUMS.txt` from the same release and open it in TextEdit. Press **⌘Space**, search for Terminal and open it. Paste the line below and press Return. This assumes you saved the DMG in Downloads. Adjust the filename for other versions.

```bash
shasum -a 256 ~/Downloads/AgentCurtain-0.5.0-macos-arm64.dmg
```

Compare the first 64 characters of the result with the line for the **same DMG** in the text file. Use the [official v0.5.0 SHA256SUMS.txt](https://github.com/Devilsparta/AgentCurtain/releases/download/v0.5.0/SHA256SUMS.txt). Stop if they differ. A match confirms you have the file listed in the release. You still need to trust the source.

</details>

<a name="first-open"></a>

### What if macOS can't verify the developer or says the app is damaged?

The v0.5.0 community build uses a Developer ID signature and hasn't been notarized by Apple. Browsers usually mark downloaded files for a safety check when you first open them. Read the exact alert before you proceed.

- **Developer can't be verified.** If you trust the source and the checksum matches, try opening the app once. Then go to **System Settings → Privacy & Security**, scroll to the blocked app, click **Open Anyway** and follow the prompts. See [Apple's safety guidance](https://support.apple.com/en-us/102445).
- **Damaged, will damage your computer, or malware detected.** Stop. The file could be corrupt or modified. Discard the download and the copy in Applications, then download and check a fresh copy from the official release. If the warning persists, report the message to the project. Leave the app closed.

<details>
<summary>Optional troubleshooting for a trusted app with a download quarantine flag</summary>

Try the system option above first. Only consider the following Terminal command if you've verified the official DMG, trust the source, have ruled out damage and malware warnings, and understand the effect.

```bash
xattr -cr /Applications/AgentCurtain.app
```

This recursively clears **all extended attributes** inside the app, including the quarantine flag. It can bypass download checks. It cannot fix corruption or establish that software is safe. Never substitute the whole Applications folder. Skip this step if you're unsure.

</details>

<a name="cli"></a>

### Optional · Give Terminal and your AI access to both commands

Prefer the menu? [Skip to Step 2](#gallery). If you dragged only the app into Applications, it contains `agent-curtain`. The portable package also provides the short name `curtain` in its `bin` folder. Both names run the same tool.

To use either name in your Mac's default zsh shell, first check that neither name is taken in `~/.local/bin`. Paste this block into Terminal **once**. It creates two links to the app's command and adds their folder to the list of places Terminal looks for commands.

```bash
mkdir -p "$HOME/.local/bin"
ln -s /Applications/AgentCurtain.app/Contents/MacOS/agent-curtain "$HOME/.local/bin/agent-curtain"
ln -s agent-curtain "$HOME/.local/bin/curtain"
printf '%s\n' 'export PATH="$HOME/.local/bin:$PATH"' >> "$HOME/.zshrc"
export PATH="$HOME/.local/bin:$PATH"
curtain status --json
```

The last line just checks status. Look for `"ok":true`. If an assistant launched from a desktop app can't find the command, give it the full path `/Applications/AgentCurtain.app/Contents/MacOS/agent-curtain`.

<a name="gallery"></a>

## Step 2 · Explore six scenes in 30 seconds

Click the menu bar icon, open **Curtain theme** and choose a scene. Click the icon again and choose **Preview for 4 seconds**. Press Esc to finish early or move the pointer to the lower-right corner and click **Exit preview (Esc)**. **A preview returns directly to your desktop without locking.** Try it where it's safe to show your screen.

These images were rendered offscreen with Metal using the app's own SceneKit scenes. Click any image for the full 1280 × 720 view.

<table>
  <tr>
    <td width="33%" align="center"><a href="assets/aurelia.jpg"><img src="assets/aurelia.jpg" alt="Glass towers and a train above the clouds, framed by gold and blue rings"></a><br><strong>Aurelia</strong><br>A train glides past glass domes above the clouds.</td>
    <td width="33%" align="center"><a href="assets/yunagi.jpg"><img src="assets/yunagi.jpg" alt="A red and white lighthouse beside a hillside town at sunset"></a><br><strong>Yunagi</strong><br>A hillside tram rolls past a lighthouse at sunset.</td>
    <td width="33%" align="center"><a href="assets/kyoto.jpg"><img src="assets/kyoto.jpg" alt="A vermilion bridge, maples and a lantern-lit tea house in moonlight"></a><br><strong>Kyoto</strong><br>Rain dimples a koi pond beside a glowing tea house.</td>
  </tr>
  <tr>
    <td width="33%" align="center"><a href="assets/solaris.jpg"><img src="assets/solaris.jpg" alt="Graduated brass rings around a golden sun and a ringed planet"></a><br><strong>Solaris</strong><br>Brass rings turn as planets circle a miniature sun.</td>
    <td width="33%" align="center"><a href="assets/aurora.jpg"><img src="assets/aurora.jpg" alt="Green northern lights over snowy peaks, a frozen lake and a lit cabin"></a><br><strong>Aurora</strong><br>Northern lights sweep over a cabin by a frozen lake.</td>
    <td width="33%" align="center"><a href="assets/cyber.jpg"><img src="assets/cyber.jpg" alt="Cyan and magenta neon over high-rises and twin elevated roads in the rain"></a><br><strong>Cyber</strong><br>Traffic winds through neon towers in the rain.</td>
  </tr>
</table>

**Aurelia** is the default. For variety, choose **Curtain theme → Random**. Each time you raise the curtain, it skips the previous scene for as long as the menu bar app stays running. A scene can come back later. For a plain black screen, choose **Minimal** separately.

Want five seconds in Kyoto without changing your saved theme? After [terminal setup](#cli), try this command. Previews last 1 to 60 seconds and can't replace an existing full curtain.

```bash
curtain preview --duration 5 --theme kyoto
```

<a name="keys"></a>

## Step 3 · Everyday shortcuts

⌃ means **Control** and ⌘ means **Command**. Hold both keys and tap the letter once.

| What you want | What to press | What happens |
| --- | --- | --- |
| Cover your screens while your assistant works | **⌃⌘L** or **Show curtain** in the menu | The full curtain stays up with no timer. Clicks on the scenery, drags and scrolling leave it up |
| Get back to your Mac from the full curtain | **Esc**, **⌃⌘L** again, or **Lock Mac (Esc)** in the lower-right corner | The curtain stays behind the macOS lock screen until you unlock or return to the session |
| Lock immediately | **⌃⌘Q** | macOS handles this shortcut directly, immediately clears presentation options, and dismisses the curtain on unlock |
| Try to switch apps or force quit | **⌘Tab / ⌥⌘Esc / ⇧⌥⌘Esc** | Natively disabled at the WindowServer layer during full curtain (zero global hooks); normal behavior during preview |
| Accidentally let go of Control | **⌘Q / ⌘W / ⌘H / ⌘M** | Caught locally by the curtain; during standalone full curtain, focus is automatically reclaimed from background apps |

**Esc didn't work?** Click the scenery to focus the curtain and try again, or use the registered global shortcut. If the corner says **Press ⌃⌘Q to lock Mac**, do so. The curtain stays up if the request fails or macOS hasn't confirmed a lock after two seconds. A sleeping display alone doesn't prove your Mac locked.

<a name="controls"></a>

### Set motion, frame rate and power without Terminal

Open the menu bar icon **before raising the curtain**. Your choices are saved. Try these starting points.

| If you want… | Motion speed | Frame rate | Power & keep awake |
| --- | --- | --- | --- |
| A gentle everyday scene | Slow 0.5× | Auto | While the curtain is up |
| Smooth motion on a ProMotion display | Normal 1.0× | 120 fps ProMotion | 1 hour, preferably on AC |
| Lower power use on battery | Still 0× | Static | Allow idle sleep |

**Speed** changes how fast the world moves. Brisk runs at 1.5×. **Frame rate** controls how often it redraws. Auto targets 60 fps, dropping to 30 in Low Power Mode. You can also choose 120, 60, 30 or 15 fps. The menu shows your main display's maximum refresh rate. [SceneKit adjusts to your display](https://developer.apple.com/documentation/scenekit/scnview/preferredframespersecond), so a 60 Hz display can't show 120 fps. Actual rates also depend on the scene and your Mac. Still, Static and macOS Reduce Motion each pause continuous animation. To get moving again, check all three.

**Need an hour for a job?** Under **Power & keep awake**, choose **1 hour**. During coverage the app temporarily asks macOS to keep the display and Mac awake. The clock starts when you raise the curtain or select a timer while it's up. Picking a timer again restarts it. When time runs out, the two requests end. **The curtain stays up** and normal sleep and lock settings apply. The default is **While the curtain is up**, including previews. Choose **Allow idle sleep** to opt out.

**Running on battery?** Leave **Low battery guard** checked. At or below 20% on battery, both requests pause. Choose 10%, 20% or 30% under **Battery threshold**. Plugging in restores protection if the timer hasn't expired. The timer keeps counting on battery. The menu shows the power source, charge when available, the reason protection stopped and any time left. Choose **Open Lock Screen Settings…** to review your Mac's own policy. This item, Diagnostics and Quit are hidden during full coverage.

The app releases its temporary requests on dismissal, lock request, sleep, switching sessions or quitting. It makes no permanent changes to your Mac's power settings. For a long job use AC power. Idle assertions alone won't prevent lid sleep, override security rules or guarantee a network connection.

<details>
<summary>Optional terminal controls and status fields</summary>

These examples save your choices. Speed and frame rate changes apply to the current scene without restarting its orbit or taking down the curtain.

```bash
agent-curtain speed slow
agent-curtain fps 120
agent-curtain power 1h
agent-curtain power guard 20
agent-curtain status --json
agent-curtain doctor --json
```

Omit the value to read a setting. Use `speed` with `still`, `slow`, `normal` (default) or `brisk`. Use `fps` with `auto`, `120`, `60`, `30`, `15` or `static`. Choose `power curtain`, `power off` or a duration of `30m`, `1h`, `2h` or `4h`. Use `power guard` with `10`, `20` or `30`, or `0` to disable the guard. For a single activation with normal sleep behavior use `agent-curtain on --no-keep-awake`.

Read `data` in status or `data.status` in doctor. `display_max_hz` is the screen limit. `motion_speed` and `frame_rate` are saved preferences. Look at `power_source`, `battery_percent` if available and `low_power_mode`. `keep_awake_active` tells you whether the app holds both requests. `keep_awake_remaining_minutes` shows time left. `keep_awake_reason` can show `low_battery` or `expired` even with the curtain still visible.

</details>

<a name="alerts"></a>

### How can I tell when a run needs me?

**Prompt Alerts (HUD)** starts with a frosted pill at the top right. It shows a count and the oldest wait. **There are no approval buttons.** Press Esc or ⌃⌘L, wait for macOS to lock and unlock to inspect the original request. Preview exits directly. Off hides the overlay while status retains counts and kinds. Detailed shows the source and up to 140 characters on the curtain and to same-account CLI clients. Common token and password patterns are masked. Names and other sensitive text may remain.

Every two seconds the app compares windows with the activation baseline. It looks for new or elevated security, permission, Gatekeeper and update prompts. With existing Accessibility trust it also checks dialogs, sheets and paired approval and rejection buttons in a common group. Existing dialogs and stable approval cards need four seconds. The scan budgets 25 ms per app, 240 elements per window and seven levels. Custom controls may be inaccessible. False positives and missed prompts are possible. Scans stop during lock and headless rendering suspension. Detection requests no new permission.

### Keeping a job running with the lid closed

1. Start with Off. Put the app in `/Applications/AgentCurtain.app`. Choose a non-Off preset under **Closed-Lid Protection** or select **Install Closed-Lid Helper**. macOS asks for administrator authorization at installation or helper update. The shortcut never asks. Reinstall the helper after a change of app signature.
2. Select While Curtain Active or 1, 2 or 4 hours. Each full activation gets a fresh lease, including the shortcut, menu, `on`, activation via `toggle` and `exec --curtain`. Preview skips it. Idle assertions and closed-lid protection have independent settings.
3. Verify `closed_lid_lease_active` before closing the lid. With no active external display the opaque curtain stays in place and continuous rendering pauses. Opening the lid or connecting a display restores playback. The `power guard` threshold defaults to 20% on battery. Zero disables it. Expiry or low battery ends the lease, leaving the curtain up. macOS can then sleep. Keep the Mac ventilated and check that it sleeps before putting it in a bag.
4. The helper temporarily changes a system-wide setting with `pmset -a disablesleep 1`. It leaves a pre-existing override alone. It yields when someone disables sleep protection or rewrites the enabled flag without any other settings changing. Other power edits are preserved. Detection depends on observable file writes.
5. Dismissal, lock, Off and socket disconnection restore only an owned setting using `pmset -a disablesleep 0`. A crash closes the socket. On restart the helper recovers an outstanding owned lease before accepting connections. Choose **Uninstall Closed-Lid Helper** for removal. Manual commands are displayed or copied only. You must undo manual changes yourself.

```text
agent-curtain prompt-hud
agent-curtain prompt-hud mode redacted|detailed|off
agent-curtain prompt-hud style pill|mono|ambient|a|b|c
agent-curtain prompt-hud position top-right|top-center|top-left|bottom-left
agent-curtain power lid
agent-curtain power lid off|curtain|always|1h|2h|4h
agent-curtain power lid install-helper
agent-curtain power lid uninstall-helper
agent-curtain power lid manual-commands
```

Styles `a/b/c` map to the three named styles in order. `always` means `curtain`. Menu and CLI share preferences. Inspect these fields under `data` in `status --json`.

- `prompt_hud_mode`, `prompt_hud_style`, `prompt_hud_position`
- `blocking_prompt_detected`, `blocking_prompt_count`, `blocking_prompt_oldest_seconds`, `blocking_prompts`
- `closed_lid_mode`, `closed_lid_helper_installed`, `closed_lid_lease_active`, `closed_lid_owned_by_us`, `closed_lid_remaining_minutes`, `closed_lid_reason`
- `clamshell_closed`, `clamshell_gpu_paused`

<a name="agents"></a>

## Step 4 · Work with desktop AI agents

Whether you use Claude Computer Use, Codex, Antigravity, OpenClaw, Doubao, WorkBuddy, Peekaboo, agent-desktop, Claude Code, Gemini CLI and browser automation tools, check how your tool interacts with apps. Direct controls or browser APIs usually work best. Whole-screen vision may see only the curtain. Each tool needs its own permissions.

The examples below use [agent-desktop](https://github.com/vercel-labs/agent-desktop). If your assistant can run local commands, complete [terminal setup](#cli), install the tool and check its Accessibility permissions.

**Optional · Teach your assistant about the curtain.** With Node.js and `npx` available, run this in your project folder and select your assistant when prompted. The [companion skill](../skills/agent-curtain/SKILL.md) provides instructions for your assistant. Install AgentCurtain and agent-desktop separately. See the [Skills installer](https://github.com/vercel-labs/skills) for details.

```bash
npx skills add Devilsparta/AgentCurtain --skill agent-curtain
```

### Three useful commands

**1. Check whether the desktop is ready.** This leaves the curtain as it is.

```bash
agent-curtain status --json
```

Look for `data.state`. Stop desktop work if `desktop_available` is `false`, `lock_pending` is `true`, there's a `connection_error`, or `session` is `off_console` (another session has the local display).

| State | What it means | What your assistant should do |
| --- | --- | --- |
| `unlocked` | The desktop is visible | Run only the task you authorized |
| `curtain_active` | A scene or black curtain is visible | Leave it up. Check `mode` for `privacy` (full curtain) or `preview` (short demo) |
| `os_screen_locked` | macOS is locked | Stop and wait for you to unlock it |

**2. Check that agent-desktop is ready.** The command after the double dash goes to the other tool. This form checks the session only at launch and leaves the curtain alone.

```bash
agent-curtain exec -- agent-desktop status
```

**3. Cover the displays, read a Finder window and leave the curtain up.** Open one Finder window first. The result can include private filenames, so keep it out of public logs.

```bash
agent-curtain exec --curtain --keep-curtain -- agent-desktop snapshot --app Finder -i
```

`--curtain` waits for coverage before starting the command. If the curtain comes down or the desktop becomes unavailable, it asks the process it launched to stop. Keep **`--keep-curtain`** in this example. Otherwise, the last task to finish normally removes its own temporary curtain **without locking**. A curtain you raised manually beforehand stays up.

### What can my assistant still see?

| How the tool works | What to expect |
| --- | --- |
| agent-desktop's default headless Accessibility (AX) actions | It can often read and use buttons, lists and text directly. App support and permissions matter |
| Playwright or CDP connected to a browser | Page actions usually work independently of what's in front of the browser |
| Capture of one specific window | You may still get the target window. Check the result first and treat the image as private |
| An assistant that looks at the whole screen and clicks | It may see only the scene or a black screen. Avoid guessing where to click |
| Simulated clicks and typing | Clicks can land on the curtain. Keystrokes go to whatever has focus |

<a name="tips"></a>

## Tips and preferences

**Pick another shortcut.** Choose a theme in the menu once to save a settings file. Back on the desktop, choose **Quit AgentCurtain**. In Finder press **⇧⌘G** (Go to Folder) and enter `~/.config/agent-curtain`. Make a backup of `config.json`, edit it as plain text, save it and reopen the app.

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

This example sets **⌃⌘P** as the main shortcut, adds **⌃⌘K**, selects Random with slow motion and sets a one-hour timer. Existing files without `power_mode` keep the old `keep_awake_while_active` preference. An explicit `power_mode` takes precedence. To change just the primary letter, edit only `key`. Pick distinct letters from A to Z. Q is reserved for macOS lock. A conflict can disable both shortcuts. Check **Enable app shortcuts** and **Diagnostics…** in the menu.

**Multiple displays and battery life.** In Auto, the main screen renders a 3D scene with Metal, targeting 60 frames per second or 30 in Low Power Mode. Turn on Reduce Motion in macOS for a still composition. Other screens use a matching color gradient. You'll also see a gradient briefly while the main scene loads. Choose Minimal for black on every screen.

**How can an unfamiliar assistant recognize it?** The window title includes `AgentCurtain [DO NOT CLOSE ...]`. Accessibility help asks tools to work directly with the intended app and leave the corner button to the person at the Mac. Software can ignore these hints, so give your assistant clear instructions.

<a name="faq"></a>

## FAQ, privacy limits, updates and removal

### 1. How does the full curtain compare to native macOS lock?

- **What it blocks:** shoulder surfing, stray clicks and drags, plain keyboard input, **⌘Q**, **⌘Tab** app/Space switching, **⌥⌘Esc** Force Quit bypasses, background focus theft (during standalone full coverage), and attempts to dismiss via **Esc**, **⌃⌘L**, or the corner button (which trigger native macOS lock first with zero desktop flash).
- **Objective gap vs. native macOS lock:** To keep Accessibility (AX), browser CDP, single-window capture and CLI/MCP agents running, the underlying macOS user session stays unlocked (whole-screen screenshot + global coordinate click modes see the curtain by design). Because of that, it does not defend against USB/HID hardware injection, physical tampering, or same-account processes explicitly calling `off`/`stop`. Press **⌃⌘Q** anytime to trigger native macOS lock directly.

### 2. What if the UI or Metal renderer freezes while `⌥⌘Esc` is disabled?

You cannot get locked out. First, **⌃⌘Q** always goes directly to macOS to lock the screen and clear the curtain on unlock. Second, AgentCurtain runs an independent background heartbeat watchdog thread using monotonic awake-only uptime (`CLOCK_UPTIME_RAW`, immune to sleep/wake false alarms): if the main thread stops responding for more than **4.5 seconds**, the background thread calls preloaded `SACLockScreenImmediate()` to lock macOS first (zero desktop exposure), waits 300 ms, and terminates the frozen process with `_exit(0)` so unlocking returns you to a clean desktop.

Once it's safe to show the desktop, an existing terminal or SSH session can also run `agent-curtain off` to remove the curtain or `agent-curtain stop` to remove it and quit. **Both commands reveal the desktop immediately.** The full curtain hides Quit and Diagnostics in the menu.

### 3. Does it collect my Mac password?

No. AgentCurtain has no password field or password verification code. macOS handles authentication. If the display only went to sleep, [your Mac's lock settings](https://support.apple.com/guide/mac-help/mchlp2270/mac) determine when it asks for a password on wake.

### 4. Can my remote assistant still use the desktop after ⌃⌘Q?

Have it stop. When AgentCurtain detects `os_screen_locked`, it refuses to start new desktop commands. Unlock at your Mac to resume. AgentCurtain can't unlock your Mac or stop every independent script or remote service.

### 5. How do I update?

Return to the desktop and choose **Quit AgentCurtain** in the menu bar. Follow the [installation steps](#install), drag the new app into Applications, choose Replace and reopen it. Your preferences live separately in `~/.config/agent-curtain` and carry over.

### 6. How do I uninstall everything?

1. If installed, remove the helper through **Closed-Lid Protection** first. Quit from the menu bar and move `AgentCurtain.app` from Applications to the Trash.
2. In Finder, press **⇧⌘G** and go to `~/.config`. Remove the `agent-curtain` settings folder. To clear the new preferences, run `defaults delete dev.agentcurtain.app` after quitting. Go to your home folder (`~`) and remove the `.agent-curtain` runtime folder if present. Press **⇧⌘.** to show hidden items.
3. If you followed [terminal setup](#cli), remove only the links you created at `~/.local/bin/agent-curtain` and `~/.local/bin/curtain` and the PATH line you added to `~/.zshrc`. Remove any optional skill separately in your AI tool. There are no system login plugins to uninstall.

[⬆️ Back to contents](#contents) · [⬅️ Back to README](../README.md) · [简体中文](USER_GUIDE.zh-CN.md)
