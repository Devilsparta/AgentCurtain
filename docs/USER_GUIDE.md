# AgentCurtain User Guide · Get started in 5 minutes

[简体中文](USER_GUIDE.zh-CN.md) · [⬅️ Back to README](../README.md) · [Download the latest version](https://github.com/Devilsparta/AgentCurtain/releases/latest)

**Try four seconds first.** After installation, click the two overlapping rectangles in the menu bar and choose **Preview for 4 seconds**. If a floating city appears and your desktop comes back on its own, you're ready. For everyday use, the first three steps are all you need.

## Contents

1. [What does the curtain do?](#why)
2. [Step 1 · Download and install](#install) ([trouble opening the app](#first-open) · [optional terminal setup](#cli))
3. [Step 2 · Explore six scenes in 30 seconds](#gallery)
4. [Step 3 · Everyday shortcuts](#keys)
5. [Step 4 · Work with agent-desktop and AI assistants](#agents)
6. [Tips and preferences](#tips)
7. [FAQ, privacy limits, updates and removal](#faq)

<a name="why"></a>

## What does the curtain do?

Imagine your assistant is sorting files in Finder while you're taking a call at your desk. If you lock your Mac with **⌃⌘Q**, macOS brings up the lock screen. Tools that need the desktop can no longer interact with it as usual.

Press **⌃⌘L** to put a scene on every display. People passing by see the scene. An accidental click on the scenery stays there. Your Mac stays unlocked, so tools like [agent-desktop](https://github.com/vercel-labs/agent-desktop) can often keep working by addressing buttons and lists inside Finder directly.

> **Lock on exit in v0.3.1.** With the full curtain up, press Esc while it has focus, press ⌃⌘L again, or click the lower-right button. AgentCurtain asks macOS to lock and keeps the scene in place while it waits for confirmation. Unlock with Touch ID, if available, or your Mac password to return to your desktop.

Leaving your Mac unattended? **Press ⌃⌘Q and check that it locked.** The curtain helps with shoulder surfing and stray clicks. Anyone with access to the unlocked Mac could still use it.

<a name="install"></a>

## Step 1 · Download and install

You don't need Xcode or any programming experience.

1. Choose **Apple menu → About This Mac**. Look for an Apple M-series chip and **macOS 14 or later**. This download is for Apple silicon only.
2. Open the [latest GitHub release](https://github.com/Devilsparta/AgentCurtain/releases/latest). Expand **Assets** and choose the file ending in **`-macos-arm64.dmg`**. For [v0.3.1](https://github.com/Devilsparta/AgentCurtain/releases/tag/v0.3.1), that's `AgentCurtain-v0.3.1-macos-arm64.dmg`. Skip the Source code links.
3. [Check your download](#verify), then double-click the DMG in Downloads. Drag **AgentCurtain.app** to **Applications** in the Finder sidebar. Wait for the copy to finish, then eject the disk image.
4. Open Applications and double-click **AgentCurtain**. Look at the top right of your screen. The app lives in the menu bar and has no regular window. Hover over the two overlapping rectangles to see the name “AgentCurtain,” then [try a preview](#gallery).

<a name="verify"></a>

<details>
<summary><strong>How do I check the download?</strong> See an example for v0.3.1</summary>

Download `SHA256SUMS.txt` from the same release and open it in TextEdit. Press **⌘Space**, search for Terminal and open it. Paste the line below and press Return. This assumes you saved the DMG in Downloads. Adjust the filename for other versions.

```bash
shasum -a 256 ~/Downloads/AgentCurtain-v0.3.1-macos-arm64.dmg
```

Compare the first 64 characters of the result with the line for the **same DMG** in the text file. For v0.3.1 the value is `10d7d793c7a54ddf82892a3347ef31330eda7855e47a866a08a894708ff0f5e1`. Stop if they differ. A match confirms you have the file listed in the release. You still need to trust the source.

</details>

<a name="first-open"></a>

### What if macOS can't verify the developer or says the app is damaged?

The v0.3.1 community build uses an ad hoc signature and hasn't been notarized by Apple. Browsers usually mark downloaded files for a safety check when you first open them. Read the exact alert before you proceed.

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
| Get back to your Mac from the full curtain | **Esc**, **⌃⌘L** again, or **Lock Mac (Esc)** in the lower-right corner | The app requests a lock and waits for confirmation before removing the curtain. Unlock through macOS |
| Lock immediately | **⌃⌘Q** | macOS handles this shortcut directly, even during a preview |
| Accidentally let go of Control | **⌘Q / ⌘W / ⌘H / ⌘M** | The focused curtain catches quit, close, hide and minimize shortcuts. If another app has focus, it gets the keystrokes |

**Esc didn't work?** Click the scenery to focus the curtain and try again, or use the registered global shortcut. If the corner says **Press ⌃⌘Q to lock Mac**, do so. The curtain stays up if the request fails or macOS hasn't confirmed a lock after two seconds. A sleeping display alone doesn't prove your Mac locked.

**Will the screen go dark after a few minutes?** By default, **Keep display awake while active** asks macOS to keep the display on during coverage. This can use more battery. Uncheck it in the menu to allow normal idle sleep, or set `keep_awake_while_active` to `false` in [preferences](#tips). For one session, use `agent-curtain on --no-keep-awake`. Closing the lid, locking manually and system security policies still apply.

<a name="agents"></a>

## Step 4 · Work with agent-desktop and AI assistants

Antigravity, Claude Code, Codex and Gemini CLI can follow the same steps if you allow them to run local commands. Complete [terminal setup](#cli), then follow the [agent-desktop instructions](https://github.com/vercel-labs/agent-desktop) to install it and check its Accessibility permissions. Each tool needs its own permissions.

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
  "keep_awake_while_active": false
}
```

This example sets **⌃⌘P** as the main shortcut, adds **⌃⌘K**, selects Random and allows idle display sleep. To change just the primary letter, edit only `key`. Pick distinct letters from A to Z. Q is reserved for macOS lock. A conflict can disable both shortcuts. Check **Enable app shortcuts** and **Diagnostics…** in the menu.

**Multiple displays and battery life.** The main screen renders a 3D scene with Metal, targeting 60 frames per second or 30 in Low Power Mode. Turn on Reduce Motion in macOS for a still composition. Other screens use a matching color gradient. You'll also see a gradient briefly while the main scene loads. Choose Minimal for black on every screen.

**How can an unfamiliar assistant recognize it?** The window title includes `AgentCurtain [DO NOT CLOSE ...]`. Accessibility help asks tools to work directly with the intended app and leave the corner button to the person at the Mac. Software can ignore these hints, so give your assistant clear instructions.

<a name="faq"></a>

## FAQ, privacy limits, updates and removal

### 1. Is my Mac locked under the curtain?

No. Exiting the full curtain locally requests a system lock. Until macOS locks, the desktop remains unlocked. Switching Spaces, attaching a display, an app crash or another process in your account can expose it. For access protection, press **⌃⌘Q** and check for the macOS lock screen.

### 2. What if I'm stuck looking at a scene?

Try **⌃⌘Q** first. The curtain uses a high macOS window level (typically 1500), below the pointer. It leaves the system lock shortcut alone. You can try **⌥⌘Esc** to open [Force Quit](https://support.apple.com/en-us/102586). Whether that window appears on top and whether the menu bar app is listed can vary.

Once it's safe to show the desktop, use an existing terminal to run `agent-curtain off` to remove the curtain or `agent-curtain stop` to remove it and quit. **Both commands and force quitting can expose the desktop immediately.** The full curtain hides Quit and Diagnostics in the menu.

### 3. Does it collect my Mac password?

No. AgentCurtain has no password field or password verification code. macOS handles authentication. If the display only went to sleep, [your Mac's lock settings](https://support.apple.com/guide/mac-help/mchlp2270/mac) determine when it asks for a password on wake.

### 4. Can my remote assistant still use the desktop after ⌃⌘Q?

Have it stop. When AgentCurtain detects `os_screen_locked`, it refuses to start new desktop commands. Unlock at your Mac to resume. AgentCurtain can't unlock your Mac or stop every independent script or remote service.

### 5. How do I update?

Return to the desktop and choose **Quit AgentCurtain** in the menu bar. Follow the [installation steps](#install), drag the new app into Applications, choose Replace and reopen it. Your preferences live separately in `~/.config/agent-curtain` and carry over.

### 6. How do I uninstall everything?

1. Quit from the menu bar and move `AgentCurtain.app` from Applications to the Trash.
2. In Finder, press **⇧⌘G** and go to `~/.config`. Remove the `agent-curtain` settings folder. Go to your home folder (`~`) and remove the `.agent-curtain` runtime folder if present. Press **⇧⌘.** to show hidden items.
3. If you followed [terminal setup](#cli), remove only the links you created at `~/.local/bin/agent-curtain` and `~/.local/bin/curtain` and the PATH line you added to `~/.zshrc`. Remove any optional skill separately in your AI tool. There are no system login plugins to uninstall.

[⬆️ Back to contents](#contents) · [⬅️ Back to README](../README.md) · [简体中文](USER_GUIDE.zh-CN.md)
