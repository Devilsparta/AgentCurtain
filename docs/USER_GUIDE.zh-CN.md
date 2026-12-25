# AgentCurtain 保姆级使用指南（零基础 5 分钟上手）

[English](USER_GUIDE.md) · [⬅️ 返回项目首页](../README.zh-CN.md) · [下载最新版](https://github.com/Devilsparta/AgentCurtain/releases/latest)

AgentCurtain 是为所有 macOS AI 桌面智能体设计的独立开源隐私幕布。只使用菜单栏也可以设置场景、速度、帧率和防休眠。

**第一次用，先试 4 秒。** 安装后点屏幕右上角的两个重叠矩形，选「预览 4 秒」。看到浮空城，再自动回到桌面，就成功了。只想用菜单和快捷键？读到第三步就够了。

## 目录

1. [一分钟看懂它能帮你解决什么问题](#why)
2. [第一步 · 下载与安装](#install)（[首次打开受阻](#first-open) · [可选命令行](#cli)）
3. [第二步 · 30 秒看六景与随机轮换](#gallery)
4. [第三步 · 日常按键速查](#keys) · [调速、120 fps 与防休眠](#controls) · [弹窗与合盖](#alerts)
5. [第四步 · 搭配 AI 桌面智能体](#agents)
6. [进阶小技巧](#tips)
7. [常见问题、安全边界、升级与卸载](#faq)

<a name="why"></a>

## 一分钟看懂它能帮你解决什么问题

假设 AI 正在替你整理访达里的文件，你需要在旁边接个电话。按 **⌃⌘Q** 真锁屏后，macOS 会把桌面交给登录界面，依赖桌面的工具就没法照常操作了。

按 **⌃⌘L** 则会在每块屏幕上盖一层幕布。旁人看到的是风景，点在幕布空白处也碰不到下面的文件。Mac 仍然解锁，所以 [agent-desktop](https://github.com/vercel-labs/agent-desktop) 这类能直接找到应用按钮和列表的工具，通常可以继续工作。

> **v0.5.0 的全封锁防护与「只锁不露」。** 全封锁隐私幕布开启期间，能防住屏幕偷窥、鼠标乱点/拖拽、普通键盘输入、**⌘Q**、**⌘Tab** 切应用/切桌面、**⌥⌘Esc** 强退绕过与后台应用抢夺焦点（零全局键盘钩子、零额外权限）。按 **Esc**、再按 **⌃⌘L** 或点右下角按钮试图退出时，应用会立即归零呈现限制并先触发 macOS 原生真锁屏（0 帧漏桌面）；收到锁屏信号 2 秒后画面静止以省电（睡眠时立即静止），用 Touch ID 或系统密码解锁后幕布立即消失。

**与原生真锁屏的客观对比：** 为了让无障碍（AX）、浏览器 CDP、单窗口捕获与 CLI/MCP 智能体继续运行，底层 macOS 用户会话保持未锁定状态（注：依赖全屏像素截图 + 全局坐标点击的模式按设计会截到幕布本身），因此不防御 USB/HID 外设硬件注入或物理拆机篡改。**⌃⌘Q** 仍随时可直接触发系统锁屏。

<a name="install"></a>

## 第一步：下载与安装（无需懂代码、无需装 Xcode）

**已经在用 Homebrew？** 如果你的 Mac 配备 Apple 芯片且运行 macOS 14 或更高版本，打开「终端」，复制下面这行命令并按回车。

```bash
brew install --cask devilsparta/tap/agent-curtain
```

安装后从「应用程序」打开 **AgentCurtain**，即可[开始预览](#gallery)。Homebrew 已配置好 `agent-curtain` 和 `curtain` 两个命令，可以跳过 DMG 下载和 PATH 设置。若系统拦截，请看[首次打开提示](#first-open)。

**手动安装（DMG）**

1. 点左上角 ** → 关于本机**。确认「芯片」是 Apple M 系列，macOS 版本为 **14 或更高**。Intel Mac 不适用此安装包。
2. 打开 [GitHub Releases 最新版页面](https://github.com/Devilsparta/AgentCurtain/releases/latest)，在 **Assets** 展开下载列表，选名字以 **`-macos-arm64.dmg`** 结尾的文件。以 [v0.5.0](https://github.com/Devilsparta/AgentCurtain/releases/tag/v0.5.0) 为例，文件名是 `AgentCurtain-0.5.0-macos-arm64.dmg`。跳过 Source code。
3. [核对下载文件](#verify)后，双击「下载」文件夹里的 DMG。把 **AgentCurtain.app** 拖到访达侧边栏的「应用程序」。等复制完成，推出安装磁盘。
4. 打开「应用程序」，双击 **AgentCurtain**。它住在屏幕顶部菜单栏，平时没有主窗口。把鼠标停在两个重叠矩形上，看到「AgentCurtain」即可[开始预览](#gallery)。

<a name="verify"></a>

<details>
<summary><strong>如何核对下载文件？</strong> 展开看 v0.5.0 的例子</summary>

在同一发布页下载 `SHA256SUMS.txt`，用文本编辑打开。按 **⌘空格**，搜索「终端」并打开，粘贴下面这行，按回车。假设 DMG 保存在默认的「下载」文件夹，其他版本请替换文件名。

```bash
shasum -a 256 ~/Downloads/AgentCurtain-0.5.0-macos-arm64.dmg
```

把结果开头的 64 位字符与清单里 **同名 DMG 那一行**逐字对照。请使用 [v0.5.0 官方 SHA256SUMS.txt](https://github.com/Devilsparta/AgentCurtain/releases/download/v0.5.0/SHA256SUMS.txt)。不一致就停止安装。匹配说明文件与发布清单一致，仍需自行判断是否信任来源。

</details>

<a name="first-open"></a>

### 首次打开提示「无法验证开发者」或「已损坏」怎么办？

社区版 v0.5.0 采用 Developer ID 签名，未经 Apple 公证。浏览器下载的文件通常带隔离标记，macOS 会在首次打开时检查它。请先看清提示。

- **无法验证开发者**：确认来源可信、校验一致后，尝试打开一次，再去 **系统设置 → 隐私与安全性**，向下找到被拦截的应用，点「仍要打开」并按系统提示确认。详见 [Apple 的安全说明](https://support.apple.com/zh-cn/102445)。
- **已损坏、将损坏电脑或检测到恶意软件**：停止打开。文件可能确实损坏或被修改。删除下载和已复制的应用，回官方发布页重新下载并核对。警告持续出现时请保留提示文字向项目反馈，不要强行运行。

<details>
<summary>可选排查 · 已确认可信，只剩下载隔离标记时</summary>

优先用上面的系统入口。仅当你已核对官方 DMG、信任来源、确认没有损坏或恶意软件警告，且了解影响时，才考虑在「终端」执行一次以下命令。

```bash
xattr -cr /Applications/AgentCurtain.app
```

它会递归清除该应用内的**所有扩展属性**，包括隔离标记，可能跳过下载安全检查。它不能修复损坏或验证安全性。不要把路径换成整个「应用程序」目录。拿不准就跳过。

</details>

<a name="cli"></a>

### 可选：让终端和 AI 找到两个命令

只用菜单可直接[跳到第二步](#gallery)。如果你只拖入了应用，里面有 `agent-curtain`，短名 `curtain` 随发行包的 `bin` 目录提供。两者功能一样。

想在 Mac 默认的 zsh 终端随处使用两个名字？确认 `~/.local/bin` 中这两个名字没有被占用，再把下面整段粘贴到「终端」执行**一次**。它创建两个指向应用的链接，并把链接所在目录加到终端的命令搜索路径。

```bash
mkdir -p "$HOME/.local/bin"
ln -s /Applications/AgentCurtain.app/Contents/MacOS/agent-curtain "$HOME/.local/bin/agent-curtain"
ln -s agent-curtain "$HOME/.local/bin/curtain"
printf '%s\n' 'export PATH="$HOME/.local/bin:$PATH"' >> "$HOME/.zshrc"
export PATH="$HOME/.local/bin:$PATH"
curtain status --json
```

最后一行只读状态。看到 `"ok":true` 就表示命令能用了。若从图形界面启动的 AI 找不到命令，可直接指定 `/Applications/AgentCurtain.app/Contents/MacOS/agent-curtain`。

<a name="gallery"></a>

## 第二步：30 秒体验 6 套原生 3D 场景与随机轮换

点菜单栏图标 → **幕布主题** → 选一景，再点图标 → **预览 4 秒**。想提前结束，按 Esc 或把鼠标移到右下角点「退出预览 (Esc)」。**预览结束会直接显示桌面，不会锁屏**，请在方便展示桌面时尝试。

下面是用应用同一套 SceneKit 场景经 Metal 离屏渲染的画面。点击图片查看 1280 × 720 原图。

<table>
  <tr>
    <td width="33%" align="center"><a href="assets/aurelia.jpg"><img src="assets/aurelia.jpg" alt="玻璃尖塔与列车悬在云海之上，金蓝光环交错"></a><br><strong>云穹浮空城 · Aurelia</strong><br>列车绕过穹顶，光环在云中交错。</td>
    <td width="33%" align="center"><a href="assets/yunagi.jpg"><img src="assets/yunagi.jpg" alt="夕阳映红海面，红白灯塔守着山坡上的小镇"></a><br><strong>夕凪海滨町 · Yunagi</strong><br>电车驶过坡道，海上亮起一片晚霞。</td>
    <td width="33%" align="center"><a href="assets/kyoto.jpg"><img src="assets/kyoto.jpg" alt="月色下的朱桥、枫树与亮着暖灯的茶室"></a><br><strong>雨夜禅庭 · Kyoto</strong><br>细雨落进鲤鱼池，纸门透出暖光。</td>
  </tr>
  <tr>
    <td width="33%" align="center"><a href="assets/solaris.jpg"><img src="assets/solaris.jpg" alt="层层黄铜刻度环围绕金色恒星和带环行星"></a><br><strong>黄金星象仪 · Solaris</strong><br>黄铜环缓缓交错，行星绕着小太阳运行。</td>
    <td width="33%" align="center"><a href="assets/aurora.jpg"><img src="assets/aurora.jpg" alt="翠绿极光下的雪峰、冰湖与亮着灯的尖顶木屋"></a><br><strong>极光冰屿 · Aurora</strong><br>极光掠过雪峰，冰湖边留着一盏灯。</td>
    <td width="33%" align="center"><a href="assets/cyber.jpg"><img src="assets/cyber.jpg" alt="青色和品红霓虹照亮雨夜楼群与双层高架"></a><br><strong>霓虹雨塔 · Cyber</strong><br>雨夜车灯沿两层高架穿行。</td>
  </tr>
</table>

默认是「云穹浮空城 · Aurelia」。想每次有点新鲜感，选 **幕布主题 → 随机轮换 · Random**。同一次应用运行期间，每次开幕都会跳过上一景，但之后仍可能再次遇见它。纯黑的 **Minimal** 需单独选择。

想只看 5 秒雨夜禅庭，又保留原来的偏好？在[设置好命令行](#cli)后运行下面这行。预览可设 1 到 60 秒，无法覆盖已开启的正式幕布。

```bash
curtain preview --duration 5 --theme kyoto
```

<a name="keys"></a>

## 第三步：日常怎么用？一张按键与场景速查表

⌃ 是 **Control**，⌘ 是 **Command**。按住这两个键，再轻按一次字母键。

| 你想做什么 | 操作 | 会发生什么 |
| --- | --- | --- |
| 挡住屏幕，让 AI 继续工作 | **⌃⌘L** 或菜单「显示隐私遮罩」 | 开启正式幕布，没有倒计时。空白处单击、拖动、滚动都不会退出 |
| 从正式幕布回到 Mac | **Esc**、再按 **⌃⌘L** 或移到右下角点 **锁屏并退出 (Esc)** | 请求系统锁屏，解锁或会话恢复时撤幕 |
| 直接锁定电脑 | **⌃⌘Q** | 随时交给 macOS 处理，立即归零呈现限制，解锁后自动撤幕 |
| 试图切应用或强制退出 | **⌘Tab / ⌥⌘Esc / ⇧⌥⌘Esc** | 正式全封锁幕布期间在 WindowServer 层原生禁用（零全局钩子）；预览模式保持正常 |
| 手滑少按了 Control | **⌘Q / ⌘W / ⌘H / ⌘M** | 幕布内拦截误关/隐藏/最小化；独立全封锁期间后台应用若抢焦会自动夺回焦点 |

**Esc 没反应？** 先点一下幕布空白处再按，或用已启用的全局快捷键。若右下角提示「请按 ⌃⌘Q 锁定 Mac」，请照做。请求失败或等了两秒还没确认锁屏时，应用会继续遮挡。显示器变暗本身不能证明已经上锁。

<a name="controls"></a>

### 不用终端，调速度、帧率和防休眠

**开启幕布前**点菜单栏图标，按需求选下面三项。设置会自动保存。

| 你的场景 | 3D 动画速度 | 渲染帧率 | 电源与防休眠 |
| --- | --- | --- | --- |
| 日常看慢悠悠的风景 | 舒缓 0.5× | 智能自适应 Auto | 跟随幕布防休眠 |
| 想试试 ProMotion 流畅度 | 标准 1.0× | 120 fps ProMotion | 限时 1 小时，建议插电 |
| 在外面想省电 | 静止 0× | 静态省电 Static | 关闭防休眠 |

**速度**决定景物走多快，最快的「轻快」是 1.5 倍速。**帧率**决定一秒画几次。Auto 默认目标 60 fps，系统低电量模式下自动降至 30 fps。也可以选 120、60、30 或 15 fps。菜单顶部会写主屏上限，[SceneKit 会按屏幕能力调整](https://developer.apple.com/documentation/scenekit/scnview/preferredframespersecond)，60 Hz 屏幕最多显示 60 fps。实际流畅度还取决于场景和电脑负载。「静止」「静态省电」和 macOS「减弱动态效果」都会暂停连续动画。想恢复动态，记得检查这三处。

**任务大概还要一小时？** 选「电源与防休眠 → 限时 1 小时」。应用会临时请求屏幕和 Mac 都不因空闲休眠。从开启幕布或在幕布显示时选定限时档开始计时，重选限时档会重新计时。**到点只释放两项请求，幕布依然显示**，之后机器按系统设置自然息屏、休眠或锁屏。默认「跟随幕布防休眠」也适用于预览。希望照常节能就选「关闭防休眠」。

**用电池时**，建议勾选「低电量保护」。未插电且电量小于等于 20% 时自动暂停防休眠。在「保护阈值」里可以选 10%、20% 或 30%。插电后若未到期，会恢复防休眠。保护期间计时照常走。菜单能看到电源、电量（如有）、暂停原因和剩余时间。点「打开系统锁屏设置…」可查看 Mac 自己的策略。正式幕布期间会隐藏这个入口、诊断和退出。

撤幕、请求锁屏、睡眠、切换会话或退出时，应用会释放临时请求。系统的长期电源设置不会变。长任务建议插电。仅凭空闲防休眠无法阻止合盖睡眠、覆盖安全策略或保证网络不断线。

<details>
<summary>可选命令行操作与状态字段</summary>

下面的示例会保存偏好。调整速度和帧率时，当前幕布不会撤下，镜头从当前位置继续。

```bash
agent-curtain speed slow
agent-curtain fps 120
agent-curtain power 1h
agent-curtain power guard 20
agent-curtain status --json
agent-curtain doctor --json
```

省略参数值即可查询。`speed` 可选 `still`、`slow`、`normal`（默认）、`brisk`。`fps` 可选 `auto`、`120`、`60`、`30`、`15`、`static`。`power curtain` 跟随幕布，`power off` 允许自动休眠，限时可选 `30m`、`1h`、`2h`、`4h`。`power guard` 可选 `10`、`20`、`30`，`0` 关闭保护。仅这一次允许自动休眠可用 `agent-curtain on --no-keep-awake`。

查看 status 的 `data` 或 doctor 的 `data.status`。`display_max_hz` 是屏幕上限。`motion_speed`、`frame_rate` 是已保存的档位。`power_source`、`battery_percent`（如有）、`low_power_mode` 是电源、电量和低电量模式。`keep_awake_active` 表示两项防休眠请求是否都生效，`keep_awake_remaining_minutes` 是限时剩余分钟数。即使幕布还在，`keep_awake_reason` 也可能是 `low_battery`（电量过低）或 `expired`（已到期）。

</details>

<a name="alerts"></a>

### 怎么知道 AI 在等我？

「阻塞弹窗提醒 (HUD)」默认用右上角的磨砂胶囊显示数量和最久等待时间。**没有任何可点击的审批按钮。** 按 Esc 或 ⌃⌘L，等系统锁屏再解锁，回到原应用核实请求。预览会直接退出。关闭提醒只隐藏画面，状态仍报告数量和类别。详细模式会在幕布和同账户的命令行中显示应用名和最多 140 个字符的摘要。常见令牌和密码会被替换，但项目名、个人信息和其他敏感内容仍可能出现。

应用每两秒对照开启幕布时的窗口列表，识别新出现或处于高层的安全、权限、首次打开和更新提示。仅在已有辅助功能权限时，才检查应用的对话框和同组的允许、拒绝类按钮。已有弹窗及审批卡需稳定四秒。每个应用的检查预算为 25 毫秒，每个窗口最多 240 个元素、深度 7。自绘控件和没有暴露给辅助功能的内容可能漏报，也可能误报。锁屏和合盖暂停渲染期间停止检查。应用不会为此弹出权限申请。

### 合盖后继续运行

1. 默认关闭。先把应用复制到 `/Applications/AgentCurtain.app`。选择「合盖防休眠」里的非关闭档位，或点「安装合盖助手」。首次安装和更新助手由 macOS 要求管理员授权。日常快捷键不会申请授权。若签名变化，请重新安装助手。
2. 选择「本次幕布期间」或 1、2、4 小时。每次正式开启幕布开始新租约，包括快捷键、菜单、`on`、`toggle` 开启及 `exec --curtain`。预览不申请租约。普通空闲防休眠与合盖保护分别设置。
3. 确认 `closed_lid_lease_active` 后再合盖。无活动外屏时暂停连续渲染，保留不透明幕布。开盖或接入外屏后恢复。低电量保护沿用 `power guard` 阈值，默认电池供电时 20%，0 为关闭。到期或低电量时租约结束，幕布保留，系统仍可能休眠。请保持通风，收进包前关闭保护并检查实际休眠状态。
4. 助手通过 `pmset -a disablesleep 1` 暂时改变全系统设置。若原本已开启，助手不写入也不恢复。若外部关闭或在没有其他设置差异时重写为开启，助手让出控制权。调整其他电源选项会保留租约。观察依据是文件变化，无法识别未落盘的操作。
5. 撤幕、锁屏、关闭保护或客户端断线时，助手仅在仍持有设置时执行 `pmset -a disablesleep 0`。应用崩溃时由套接字断线触发，助手重启后先恢复遗留租约。卸载可选「卸载合盖助手」。手动命令只显示或复制，手动修改需自行恢复。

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

`a/b/c` 依次对应三种样式，`always` 等同于 `curtain`。菜单和 CLI 共用偏好。`status --json` 的 `data` 包含以下字段。

- `prompt_hud_mode`, `prompt_hud_style`, `prompt_hud_position`
- `blocking_prompt_detected`, `blocking_prompt_count`, `blocking_prompt_oldest_seconds`, `blocking_prompts`
- `closed_lid_mode`, `closed_lid_helper_installed`, `closed_lid_lease_active`, `closed_lid_owned_by_us`, `closed_lid_remaining_minutes`, `closed_lid_reason`
- `clamshell_closed`, `clamshell_gpu_paused`

<a name="agents"></a>

## 第四步：搭配 AI 桌面智能体

无论你使用豆包（Doubao）、WorkBuddy、Antigravity、Codex、Claude Computer Use、Claude Code、OpenClaw、agent-desktop、Peekaboo、Gemini CLI 及浏览器自动化工具中的哪一种，先确认它怎么操作应用。能直接读取控件或网页内容的模式通常更合适。依赖整屏截图的模式可能只看到幕布。各工具需要各自的权限。

下面用 [agent-desktop](https://github.com/vercel-labs/agent-desktop) 示范。若助手支持执行本机命令，先完成[命令行设置](#cli)，再按工具说明安装并检查辅助功能权限。

**可选：教 AI 识别幕布。** 在装有 Node.js 和 `npx` 的项目终端中执行下面一行，按提示选择你的 AI 工具。这个[配套 Skill](../skills/agent-curtain/SKILL.md) 是一份操作说明，应用和 agent-desktop 仍需单独安装。详见 [Skills 安装工具](https://github.com/vercel-labs/skills)。

```bash
npx skills add Devilsparta/AgentCurtain --skill agent-curtain
```

### 最常用的三条命令

**1. 先问 Mac 现在能不能操作。** 这条命令不会开幕。

```bash
agent-curtain status --json
```

看结果中的 `data.state`。如果 `desktop_available` 为 `false`、`lock_pending` 为 `true`、有连接错误 `connection_error`，或 `session` 是 `off_console`（当前用户已切出），先停止桌面操作。

| 读到的状态 | 到底是什么意思 | AI 怎么做 |
| --- | --- | --- |
| `unlocked` | 桌面可见 | 只运行你授权的任务 |
| `curtain_active` | 幕布已显示，含预览 | 保留幕布。`mode` 为 `privacy` 是正式幕布，`preview` 是短时预览 |
| `os_screen_locked` | 系统已锁 | 停下，等你本人解锁 |

**2. 确认 agent-desktop 准备好了。** 双横线后面是交给工具的原命令。这个写法只在启动时检查桌面，不改变幕布。

```bash
agent-curtain exec -- agent-desktop status
```

**3. 遮住屏幕后读取访达窗口，完成后继续遮挡。** 先打开一个访达窗口，再运行下面的例子。输出可能包含私人文件名，请勿公开粘贴。

```bash
agent-curtain exec --curtain --keep-curtain -- agent-desktop snapshot --app Finder -i
```

`--curtain` 会在幕布可见后运行命令，期间如果幕布撤下或桌面不可用，会请求停止直接启动的进程。请保留 **`--keep-curtain`**，否则最后一个任务正常结束时，它自己创建的临时幕布会直接收起，**不会锁屏**。原本手动开启的幕布会保留。

### 我的 AI 还能看见什么？

| 工具怎么工作 | 开幕后的表现 |
| --- | --- |
| agent-desktop 默认的无界面辅助功能操作（AX） | 直接找应用里的按钮、列表和文本，通常能继续。取决于应用支持和权限 |
| Playwright 或 CDP 连接浏览器 | 直接操作网页，通常不受前面那层幕布影响 |
| 指定一个窗口截图 | 有机会直接截到目标窗口。先确认返回的是目标应用，注意截图仍可能包含隐私 |
| 截取整块屏幕再看图点击 | 可能只看到风景或黑色。不要让 AI 猜坐标点击 |
| 模拟鼠标、键盘 | 点击可能落在幕布上，键盘输入跟着当前焦点走 |

<a name="tips"></a>

## 进阶小技巧

**换快捷键。** 先在菜单选一次主题，让应用保存配置。回到桌面后选「退出 AgentCurtain」。在访达按 **⇧⌘G**（前往文件夹），输入 `~/.config/agent-curtain`。用纯文本编辑器打开 `config.json`，备份后按需修改，保存再打开应用。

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

这个例子将主快捷键换成 **⌃⌘P**，另加 **⌃⌘K**，开启随机轮换、舒缓速度和 1 小时防休眠。旧配置没有 `power_mode` 时沿用 `keep_awake_while_active`。两个字段都有时以 `power_mode` 为准。只想换字母就只改 `key`。两个字母必须不同，使用英文字母，Q 留给苹果锁屏。若快捷键冲突，两组都可能失效。检查菜单「启用应用快捷键」与「状态诊断…」。

**多屏和电池。** 主屏用 Metal 渲染 3D，Auto 档目标每秒 60 帧，低电量模式下为 30 帧。开启 macOS「减弱动态效果」后改为静态构图。副屏显示同色系渐变，加载场景时主屏也会先显示渐变。想让每块屏幕全黑，选 Minimal。

**为什么新来的 AI 也可能认得它？** 窗口标题里写了 `AgentCurtain [DO NOT CLOSE ...]`，辅助功能说明提醒 AI 直接操作目标应用，把退出按钮留给本机用户。软件可能忽略这条提示，请给 AI 明确指令。

<a name="faq"></a>

## 常见问题与诚实的安全边界（FAQ）

### 1. 全封锁幕布和原生真锁屏有什么区别？

- **能防住什么**：屏幕偷窥、鼠标乱点/拖拽、普通键盘输入、**⌘Q**、**⌘Tab** 切走焦点与多指切桌面、**⌥⌘Esc** 强退绕过、后台普通应用抢夺焦点（独立全封锁期间），以及按 **Esc** / **⌃⌘L** / 角落按钮试图关幕布（会先触发原生真锁屏，0 帧漏桌面）。
- **与原生真锁屏的客观差距**：为了让无障碍（AX）、浏览器 CDP、单窗口捕获与 CLI/MCP 智能体继续运行，底层 macOS 用户会话保持未锁定状态（注：依赖全屏像素截图 + 全局坐标点击的模式按设计会截到幕布本身），因此不防御 USB/HID 外设硬件注入、物理拆机篡改或同账户进程显式调用 `off`/`stop`。**⌃⌘Q** 仍随时可直接触发系统锁屏。

### 2. 禁用 `⌥⌘Esc` 后，如果界面卡死怎么办？

绝不会被锁死到硬关机。首先，**⌃⌘Q** 始终直达 macOS 系统锁屏，解锁后幕布自动撤掉。其次，应用内置一条完全独立于主线程的后台心跳看门狗线程，使用仅在唤醒态计时的单调时钟（`CLOCK_UPTIME_RAW`，休眠唤醒绝不误判）：一旦 UI/Metal 主线程连续超过 **4.5 秒**未响应，后台线程直接调用已预加载的 `SACLockScreenImmediate()` 先把 macOS 真锁屏（0 帧漏桌面），等待 300 毫秒后直接 `_exit(0)` 终止卡死进程，按指纹或输密码即可回到干净桌面。

确认周围安全后，也可从已有终端或 SSH 运行 `agent-curtain off` 撤幕，或 `agent-curtain stop` 撤幕并退出应用。**这两条命令会直接露出桌面。** 正式幕布期间，菜单会暂时隐藏「退出」和「状态诊断」。

### 3. 它会收集我的 Mac 密码吗？

不会。AgentCurtain 没有密码输入框，也不验证密码。只有 macOS 负责解锁。如果显示器只是休眠，唤醒后何时要密码取决于[系统锁定设置](https://support.apple.com/zh-cn/guide/mac-help/mchlp2270/mac)。

### 4. 按了 ⌃⌘Q 之后，远程 AI 还能操作桌面吗？

请让 AI 停下。AgentCurtain 检测到 `os_screen_locked` 后拒绝新的桌面任务，等你在 Mac 上解锁。它不会自动解锁，也不能替你停止所有独立运行的脚本或远程服务。

### 5. 怎样升级？

回到桌面，点菜单栏图标 →「退出 AgentCurtain」。按[安装步骤](#install)把新应用拖进「应用程序」，选择替换，再打开。个人设置单独保存在 `~/.config/agent-curtain`，替换应用会保留它们。

### 6. 怎样彻底卸载？

1. 若安装过助手，先在「合盖防休眠」里卸载助手。再从菜单退出应用，将「应用程序」里的 `AgentCurtain.app` 移到废纸篓。
2. 在访达按 **⇧⌘G**，分别前往 `~/.config` 和个人主目录 `~`，移除前者里的 `agent-curtain` 设置文件夹，以及后者里的 `.agent-curtain` 运行目录（如有）。按 **⇧⌘.** 可显示隐藏项目。退出后可运行 `defaults delete dev.agentcurtain.app` 清除新版偏好。
3. 如果做过[命令行设置](#cli)，只删除自己创建的 `~/.local/bin/agent-curtain`、`~/.local/bin/curtain` 两个链接，并移除自己在 `~/.zshrc` 里添加的 PATH 行。另装的 Skill 可在对应 AI 工具里单独移除。无需卸载系统登录插件。

[⬆️ 回到目录](#目录) · [⬅️ 返回项目首页](../README.zh-CN.md) · [English](USER_GUIDE.md)
