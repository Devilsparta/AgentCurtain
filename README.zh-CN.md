# AgentCurtain

[![Latest Release](https://img.shields.io/github/v/release/Devilsparta/AgentCurtain?display_name=tag)](https://github.com/Devilsparta/AgentCurtain/releases/latest)

[English](README.md) · **[📖 保姆级使用指南（5 分钟上手）](docs/USER_GUIDE.zh-CN.md)** · [下载最新版](https://github.com/Devilsparta/AgentCurtain/releases/latest) · macOS 14 及以上版本 · Apple Silicon · MIT

AgentCurtain 是面向所有 macOS AI 桌面智能体的独立开源隐私幕布。按 **⌃⌘L**，六套原生 Metal 3D 场景为桌面遮挡视线，支持最高 120 fps、限时防休眠、原生 `⌘Tab` / `⌥⌘Esc` 封锁、焦点守护与退出时锁屏。后台工具仍可通过辅助功能或浏览器接口操作目标应用。

https://github.com/user-attachments/assets/06eb8b37-b905-439d-9f11-ae3db4bcf26f

> **客观安全边界。** 全封锁隐私幕布开启期间，能防住屏幕偷窥、鼠标乱点/拖拽、普通键盘输入、**⌘Q**、**⌘Tab** 切应用/切桌面、**⌥⌘Esc** 强退绕过与后台应用抢夺焦点；按 **Esc**、**⌃⌘L** 或右下角按钮试图关幕布时，会先触发 macOS 原生真锁屏（0 帧漏桌面）。与原生真锁屏的客观差距在于：为了让无障碍（AX）、浏览器 CDP、单窗口捕获与 CLI/MCP 智能体继续运行，底层 macOS 用户会话保持未锁定状态（注：依赖全屏像素截图 + 全局坐标点击的模式按设计会截到幕布本身），因此不防御 USB/HID 外设硬件注入或物理拆机篡改。**⌃⌘Q** 仍随时可直接触发系统锁屏。AgentCurtain 不索取凭据、不修改系统认证设置，也不安装全局键盘钩子。

**第一次用？** 跟着[图文指南](docs/USER_GUIDE.zh-CN.md#install)安装，再从菜单栏选「预览 4 秒」。预览结束直接回到桌面。

## v0.5.1 · 双独立提醒栏（阻塞弹窗 + 系统通知）

- **右上角 · 琥珀色阻塞提醒**显示待处理的弹窗数量和最久等待时间，计时文字随界面语言切换。幕布开启期间，AgentCurtain 会检查可见控件，并限量读取 Claude Code、Codex 和 Antigravity 的本地会话数据。
- **左上角 · 蓝色系统通知栏**最多在内存中保留最近 50 条通知，退出幕布即清空。即使全屏演示模式隐藏了通知横幅，AgentCurtain 也能尝试统计静默送达的通知，并与辅助功能（AX）检测到的可见横幅匹配去重。检测可能漏记，全屏输入限制和演示保护始终生效。

两个提醒栏都只读，位置和隐私级别可分别设置。位置冲突时，通知栏自动避让。默认只显示数量（`count`），也可显示应用名（`apps`）或脱敏摘要（`preview`）。命令行状态沿用相同设置。脱敏可能遗漏隐私信息，共享屏幕时建议保留 `count`。

```bash
agent-curtain prompt-hud mode apps
agent-curtain notifications mode count
agent-curtain notifications position top-left
agent-curtain notifications --json
```

## v0.5.0 · 查看等待中的操作，按次设置合盖保护

**阻塞弹窗提醒 (HUD)** 默认在右上角显示数量和最久等待时间。要查看原弹窗，请按 Esc 或 ⌃⌘L 锁定 Mac，解锁后再操作。提醒层无法点击。可选磨砂胶囊、仪器光带、微光氛围三种样式。详细模式会显示应用名和脱敏摘要，旁人也能看到。

**合盖防休眠** 默认关闭。把应用放入 `/Applications`，在菜单中任选「本次幕布期间」或 1、2、4 小时，按 macOS 提示授权安装助手。每次正式开启幕布单独计时。到期、触发低电量保护或应用断开后，助手只撤销自己持有的设置。计时结束保留幕布。合盖且没有活动外屏时，场景暂停渲染。详见[使用指南](docs/USER_GUIDE.zh-CN.md#alerts)。

```bash
agent-curtain prompt-hud
agent-curtain prompt-hud style ambient
agent-curtain prompt-hud position top-center
agent-curtain power lid
agent-curtain status --json
```

## v0.5.0 幕布主题

<table>
  <tr>
    <td width="33%" align="center"><a href="docs/assets/aurelia.jpg"><img src="docs/assets/aurelia.jpg" alt="玻璃尖塔与列车悬在云海之上，金蓝光环交错"></a><br><strong>云穹浮空城 · Aurelia</strong></td>
    <td width="33%" align="center"><a href="docs/assets/yunagi.jpg"><img src="docs/assets/yunagi.jpg" alt="夕阳映红海面，红白灯塔守着山坡上的小镇"></a><br><strong>夕凪海滨町 · Yunagi</strong></td>
    <td width="33%" align="center"><a href="docs/assets/kyoto.jpg"><img src="docs/assets/kyoto.jpg" alt="月色下的朱桥、枫树与亮着暖灯的茶室"></a><br><strong>雨夜禅庭 · Kyoto</strong></td>
  </tr>
  <tr>
    <td width="33%" align="center"><a href="docs/assets/solaris.jpg"><img src="docs/assets/solaris.jpg" alt="层层黄铜刻度环围绕金色恒星和带环行星"></a><br><strong>黄金星象仪 · Solaris</strong></td>
    <td width="33%" align="center"><a href="docs/assets/aurora.jpg"><img src="docs/assets/aurora.jpg" alt="翠绿极光下的雪峰、冰湖与亮着灯的尖顶木屋"></a><br><strong>极光冰屿 · Aurora</strong></td>
    <td width="33%" align="center"><a href="docs/assets/cyber.jpg"><img src="docs/assets/cyber.jpg" alt="青色和品红霓虹照亮雨夜楼群与双层高架"></a><br><strong>霓虹雨塔 · Cyber</strong></td>
  </tr>
</table>

在「幕布主题」中选择场景。默认是 **Aurelia**，**Random** 每次从六景中抽取，跳过上一景。**Minimal** 让所有屏幕保持纯黑，无 3D 动画。点击图片查看 1280 × 720 原图。

## 安装和试用

用 **Homebrew** 一次安装应用和 `agent-curtain`、`curtain` 两个命令。

```bash
brew install --cask devilsparta/tap/agent-curtain
```

**手动安装（DMG）**

升级前请先退出旧版菜单栏应用。从[最新发行版](https://github.com/Devilsparta/AgentCurtain/releases/latest)下载 `AgentCurtain-*-macos-arm64.dmg`，对照 [SHA256SUMS.txt](https://github.com/Devilsparta/AgentCurtain/releases/latest/download/SHA256SUMS.txt) 核对 SHA-256。ZIP 和 tar.gz 各有对应的校验条目。

v0.5.1 及后续官方发行包均已通过 Developer ID（`AK9547694P`）签名与 Apple 官方公证（已装订票据）。

将 `AgentCurtain.app` 复制到「应用程序」后打开。若 macOS 显示警告，请参阅[首次打开时的排查步骤](docs/USER_GUIDE.zh-CN.md#first-open)。菜单栏图标提供 4 秒预览、快捷键开关、诊断与退出。

发行包包含 `bin/agent-curtain` 和短别名软链 `bin/curtain`。便携使用时请保留同级的应用。如果只复制了应用，可使用内置 CLI。

```bash
export PATH="/Applications/AgentCurtain.app/Contents/MacOS:$PATH"
agent-curtain status --json
agent-curtain doctor --json
agent-curtain preview --duration 4
```

### 用命令行切换主题

```bash
agent-curtain theme
agent-curtain preview --duration 5 --theme solaris
agent-curtain on --theme kyoto --no-keep-awake
agent-curtain off
agent-curtain theme random
agent-curtain on
agent-curtain off
```

`theme 名称`、菜单栏选择和 `on --theme 名称` 都会保存主题。预览指定的主题只在本次演示期间有效。升级时请先退出旧菜单栏应用再打开新版本，既有快捷键配置会保留。

`agent-curtain theme random` 会保存随机轮换偏好。用 **⌃⌘L** 开启幕布、执行 `on` 或随机预览时都会重新抽取。查询状态、重新接入显示器或加入已开启的任务不会重新抽取。

`status --json` 中的 `data.theme` 是保存的偏好。`data.active_theme` 是实际选中的场景，收起后仍显示最近一次结果。菜单栏应用重启后，首次开启前该字段为 `null`。请用 `data.curtain_visible` 判断幕布是否可见。

主屏使用原生 SceneKit 与 Metal，开启 4 倍多重采样抗锯齿。Swift 几何模型、物理材质、Core Graphics 贴图和 HDR 泛光均在本机生成，不依赖外部美术资源。透明输入层隔开了指针和镜头，拖拽不会旋转模型。副屏只显示同色系渐变。主屏在模型加载期间或 Metal 不可用时也显示渐变。

### 在菜单栏调速、选帧率、管理电源

打开幕布前点菜单栏图标即可设置。通过菜单或命令修改的偏好会自动保存。调整速度和帧率时，正在显示的幕布会保留，镜头从当前位置继续。省略最后的参数即可查询。

| 菜单 | 命令 | 效果 |
| --- | --- | --- |
| 3D 动画速度 | `agent-curtain speed [still\|slow\|normal\|brisk]` | 静止 0×、舒缓 0.5×、标准 1×（默认）、轻快 1.5× |
| 渲染帧率 | `agent-curtain fps [auto\|120\|60\|30\|15\|static]` | 默认 Auto 目标 60 fps，低电量模式下 30 fps。Static 保持静态构图 |
| 电源与防休眠 | `agent-curtain power [off\|curtain\|30m\|1h\|2h\|4h]` | 允许自动休眠、跟随幕布（默认），或限时 30 分钟、1、2、4 小时 |
| 低电量保护 | `agent-curtain power guard [0\|10\|20\|30]` | 仅电池供电且电量小于等于阈值时释放，默认 20%，0 关闭保护 |

**120 fps ProMotion** 是最高目标档位。[SceneKit 会根据屏幕能力选择实际帧率](https://developer.apple.com/documentation/scenekit/scnview/preferredframespersecond)。60 Hz 屏幕最高 60 fps，实际表现还取决于 GPU 负载。「静止」「静态省电」或系统「减弱动态效果」都会暂停连续渲染。恢复动画时请检查这三项。

幕布显示期间（含预览），应用通过 IOKit 临时请求显示器和系统都不因空闲而休眠。限时从开启幕布或重新选择限时档开始计算。**时间到只释放两项请求，幕布仍在。** 触发低电量保护会暂停防休眠，插电后若未到期就自动恢复。撤幕、请求锁屏、睡眠、切换会话或退出时释放。`on --no-keep-awake` 只对本次关闭防休眠。普通防休眠不阻止合盖睡眠。单独启用合盖助手时，它会在租约期间更改系统级电源设置。安全策略和网络中断仍可能影响任务。

在 `status --json` 的 `data` 或 `doctor --json` 的 `data.status` 下查看 `motion_speed`、`frame_rate`、`display_max_hz`、`power_source`、`battery_percent`（如有）、`low_power_mode`、`keep_awake_active`、`keep_awake_remaining_minutes` 和 `keep_awake_reason`。`expired` 表示到期，`low_battery` 表示触发保护。正式幕布期间菜单隐藏系统设置、诊断和退出。

原来的 `~/.config/agent-curtain/config.json` 仍可用。缺少 `power_mode` 时，旧版 `keep_awake_while_active: false` 会沿用关闭状态。明确填写 `power_mode` 时以它为准。以下示例限时 1 小时，手动编辑后请重启应用。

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

幕布窗口标题和辅助功能帮助会向桌面工具说明这是用户主动开启的防窥层。其他软件可能忽略这些提示。Agent 应直接操作目标应用，将右下角退出按钮留给本地用户。

### v0.5.0 全封锁防护、看门狗保底与退出时锁屏

| 操作 | 正式全封锁幕布（`mode: privacy`） | 预览（`mode: preview`） |
| --- | --- | --- |
| 有焦点时按 Esc、已注册的 ⌃⌘L、菜单开关或 CLI `toggle` | 立即清零呈现限制、请求 macOS 锁屏，并保留幕布直至解锁或会话恢复 | 直接回到桌面 |
| 任意显示器右下角按钮 | **锁屏并退出 (Esc)** | **退出预览 (Esc)** |
| `⌘Tab`、多指切桌面、`⌥⌘Esc` / `⇧⌥⌘Esc` | 在 WindowServer 层原生禁用（零全局键盘钩子、零额外权限） | 保持正常系统行为 |
| 后台普通应用抢夺激活/焦点 | 独立全封锁期间自动夺回键盘焦点（`exec --curtain` 子命令运行期暂停抢焦） | 保持正常系统行为 |
| 倒计时结束 | 无倒计时 | 直接回到桌面 |
| ⌃⌘Q | 原生系统锁屏（立即归零呈现限制，解锁后自动撤幕） | 原生系统锁屏 |
| `off` 或 `stop` | 归零呈现限制并直接撤幕，不请求锁屏 | 结束预览 |

全封锁隐私幕布激活期间（非 `preview`、非 `lock_pending`、非 `os_screen_locked`），应用通过 `NSApp.presentationOptions = [.hideDock, .hideMenuBar, .disableProcessSwitching, .disableForceQuit]` 在 macOS WindowServer 层原生封锁 `⌘Tab` 切应用、多指切桌面与 `⌥⌘Esc` / `⇧⌥⌘Esc` 强退面板，无需任何全局键盘钩子或额外权限。在常规独立全封锁期间（非 `exec --curtain` 子命令运行期），若后台普通应用意外抢走激活态或主屏幕布失去键盘焦点，应用会立即夺回焦点，避免物理按键盲打进底层窗口。一旦进入 `lock_pending`、检测到 `os_screen_locked` 或撤幕/退出，`presentationOptions` 立即归零为 `[]`。

禁用 `⌥⌘Esc` 后，应用通过一条完全独立于主线程的后台心跳看门狗线程保底：全封锁激活且未进入锁屏流程时，每 1.5 秒向主线程投递心跳，使用仅在唤醒态计时的单调时钟（`CLOCK_UPTIME_RAW`，系统休眠期间不走表，彻底杜绝休眠唤醒误判）。若 UI/Metal 主线程连续超过 4.5 秒未响应，后台线程直接调用已预加载的 `SACLockScreenImmediate()` 先把 macOS 真锁屏（0 帧漏桌面），等待 300 毫秒后以 `_exit(0)` 退出卡死进程，用户按指纹/输密码即可回到干净桌面。

应用在调用私有入口 `SACLockScreenImmediate` 前会先归零呈现限制并释放显示器和系统的防休眠断言。⌃⌘Q 始终由 macOS 处理。系统发出锁屏信号时，锁屏画面可能还在淡入，高刷新率外接屏上尤其明显。正式幕布会继续留在锁屏界面下方，从首次锁屏或会话失活信号起计时，满 2 秒停止连续渲染，保留不透明窗口。若 Mac 进入睡眠，幕布立即静止。解锁或会话恢复时，应用立即撤窗，不抢焦点，即使在这 2 秒内解锁也一样。

若找不到私有入口，应用会通过 `pmset displaysleepnow` 请求显示器休眠。[唤醒时何时需要密码取决于 Mac 的设置](https://support.apple.com/zh-cn/guide/mac-help/mchlp2270/mac)。等待锁屏期间，单凭休眠不能确认锁屏。若请求失败或 2 秒后仍未确认，幕布会继续显示（此时 `presentationOptions` 已归零），右下角提示**请按 ⌃⌘Q 锁定 Mac**。超时只触发提示，不会撤幕。

当 `lock_pending` 为真时，`desktop_available` 为假。即使 `state` 仍是 `curtain_active`，Agent 也应停止桌面操作。本机退出会中断受监督任务，任务清理不会提前撤掉正在等待锁屏的幕布。仅在确认可以露出桌面时使用 `off` 或 `stop`。

空白处点击、拖动和滚动不会退出。幕布窗口有焦点时会在本应用内拦截 ⌘Q、⌘W、⌘H 和 ⌘M，并在正式幕布期间隐藏菜单中的“退出”和“状态诊断”。为使无障碍（AX）、浏览器 CDP、单窗口捕获与 CLI/MCP 智能体继续运行，底层 macOS 用户会话保持未锁定状态（依赖全屏像素截图 + 全局坐标点击的模式按设计会截到幕布本身），因此不防御 USB/HID 外设硬件注入、物理拆机篡改或同账户进程显式执行 `off`/`stop`。

## 搭配桌面智能体与浏览器自动化

适用场景包括豆包（Doubao）、WorkBuddy、Antigravity、Codex、Claude Computer Use、Claude Code、OpenClaw、agent-desktop、Peekaboo、Gemini CLI 及浏览器自动化工具。兼容性取决于具体操作方式，整屏视觉模式可能只看到幕布。下面以 [agent-desktop](https://github.com/vercel-labs/agent-desktop) 为例。

```bash
agent-curtain exec -- agent-desktop status
agent-curtain exec --curtain -- agent-desktop status
agent-curtain exec --curtain --keep-curtain -- agent-desktop status
agent-curtain off
```

连续多步可用一次 `exec --curtain` 包裹前台脚本。应用报告窗口可见后才会启动命令，CLI 约每 200 毫秒检查一次会话和幕布。幕布被收起或会话变得不可用时，CLI 请求终止直接子进程。自行脱离的后代进程可能继续运行。用户收起幕布后不会自动重新遮挡。

并发任务可以共享幕布。正常完成时，最后一个任务会直接收起为任务创建的临时幕布，不请求锁屏，并保留用户原本手动开启的幕布。`--keep-curtain` 隐含 `--curtain`，命令返回后保留幕布，包括命令以非零退出码结束的情况。若 CLI 被强行终止，幕布可能保留，可通过上述任一出口收起。

Antigravity、Claude Code、Codex 和 Gemini CLI 均可通过 Shell 使用相同命令。运行 `npx skills add Devilsparta/AgentCurtain --skill agent-curtain` 安装[配套 Skill](skills/agent-curtain/SKILL.md)。每个工具仍需自行取得所需权限。

| 工具或操作 | 幕布下的行为 |
| --- | --- |
| agent-desktop Headless AX | 辅助功能操作通常无需移动鼠标，仍取决于应用支持和权限 |
| 浏览器 CDP / Playwright | 页面级操作通常不依赖桌面窗口顺序 |
| 单窗口截图，包括部分 [Peekaboo](https://github.com/openclaw/Peekaboo) 模式 | 可能获取目标窗口内容，需核实截图后端、目标和权限 |
| 整屏截图或视觉 Agent | 可能只看到幕布场景或纯黑画面，请勿盲点 |
| 坐标点击和模拟键入 | 指针事件落在幕布上，键盘事件跟随焦点 |

## 三态模型

读取 `status --json` 返回的 `data.state`。预览期间也属于幕布激活状态。

| 状态 | curtain_visible | os_screen_locked | Agent 行为 |
| --- | --- | --- | --- |
| `unlocked` | false | false | 可运行已获授权的命令 |
| `curtain_active` | true | false | 优先选择 AX 或 CDP |
| `os_screen_locked` | false | true | 停止桌面任务，等待用户本人解锁 |

当 `session` 为 `off_console` 时没有可用的本地桌面状态，`desktop_available` 为假，拒绝执行命令。判断应用状态前还应检查 `connection_error`。会话锁定标志和分布式锁屏通知依赖未公开的 macOS 行为，检测结果仅供参考。

## CLI

将 `--json` 放在子命令分隔符之前。每个命令都能返回包含版本、命令、成功标志及数据或错误信息的 JSON。

| 命令 | 行为 |
| --- | --- |
| `start` / `stop` | 启动菜单栏应用，或关闭幕布并退出 |
| `theme [NAME]` | 查看或保存主题 |
| `on [--theme NAME] [--no-keep-awake]` / `off` / `toggle` | 显示、显式撤幕或切换。切换退出正式幕布时请求系统锁屏。`lock` 只是 `on` 的别名 |
| `preview [--duration 4] [--theme NAME]` | 启动 1 至 60 秒的预览，不替换已有的持续幕布 |
| `status` / `doctor` | 只读状态或诊断建议，不请求权限 |
| `hotkey status` / `enable` / `restore` | 查看、启用或释放应用自身快捷键 |
| `exec [--curtain] [--keep-curtain] -- COMMAND ...` | 启动前检查会话。普通直通直接替换进程，仅在启动时检查 |
| `prompt-hud [mode MODE\|style STYLE\|position POSITION]` | 查看提示浮窗状态，或设置隐私模式、样式和位置 |
| `notifications [mode MODE\|position POSITION]` | 查看系统通知栏状态，或设置隐私模式和位置 |
| `power lid [off\|curtain\|always\|1h\|2h\|4h]` | 查看或设置合盖防休眠策略 |

使用 `exec --json` 时，子进程标准输出会转到标准错误，标准输出只保留一份 JSON。即使 `ok` 为真也应检查子进程退出码。

```json
{"version":"0.5.1","ok":true,"command":"exec","data":{"exit_code":0,"curtain_visible":false,"curtain_locked":false}}
```

## 配置与限制

在 `~/.config/agent-curtain/config.json` 写入 `{"enabled":true,"key":"P"}` 并重启应用，即可将 L 换成 P。可再加 `"additional":"K"`。请选择不同的 ASCII 字母，按 ANSI 物理键位识别，修饰键为 Control 和 Command。Q 保留给系统。注册冲突会撤销本组注册并显示在诊断中。应用不会改写全局设置。

每个显示器对应一个不透明 AppKit 窗口，通过 `CGWindowLevelForKey(.assistiveTechHighWindow)` 取得[窗口层级](https://developer.apple.com/documentation/appkit/nswindow/level-swift.property)，支持跨空间和辅助全屏窗口。显示器变化时重新布局。较低层级的普通应用窗口通常位于下方。系统界面、更高层窗口、空间切换和显示器重连可能影响遮挡。窗口层级无法保证持续防窥或阻止截屏。

本地套接字 `~/.agent-curtain/run/daemon.sock` 只接收同一用户发送的有限长度 JSON 消息。同一用户的其他进程也能关闭幕布。子命令由 CLI 运行，套接字不执行命令。

## 构建与验证

使用完整 Xcode 提供的 Swift 6 工具链。如果独立 Command Line Tools 无法导入 Testing，可只在当前终端指定 Xcode。

```bash
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
swift test -Xswiftc -warnings-as-errors
./scripts/build-all.sh
./scripts/smoke.sh
./scripts/package-release.sh 0.5.1
```

单元测试用协议替身模拟窗口、会话、权限、快捷键、配置、电源断言、锁屏请求和子进程。套接字测试使用私有临时目录。冒烟测试仅运行只读查询，不启动真实幕布、注册快捷键或锁屏。

正式版在本机运行 `./scripts/release.sh <version>`，完成 Developer ID 签名、Apple 公证、票据装订和发布。GitHub Actions 的 [release.yml](.github/workflows/release.yml) 仅作手动备用（`workflow_dispatch`），推送标签不会触发发布。
