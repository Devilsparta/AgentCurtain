# AgentCurtain 保姆级使用指南（零基础 5 分钟上手）

[English](USER_GUIDE.md) · [⬅️ 返回项目首页](../README.zh-CN.md) · [下载最新版](https://github.com/Devilsparta/AgentCurtain/releases/latest)

**第一次用，先试 4 秒。** 安装后点屏幕右上角的两个重叠矩形，选「预览 4 秒」。看到浮空城，再自动回到桌面，就成功了。只想用菜单和快捷键？读到第三步就够了。

## 目录

1. [一分钟看懂它能帮你解决什么问题](#why)
2. [第一步 · 下载与安装](#install)（[首次打开受阻](#first-open) · [可选命令行](#cli)）
3. [第二步 · 30 秒看六景与随机轮换](#gallery)
4. [第三步 · 日常按键速查](#keys)
5. [第四步 · 搭配 agent-desktop 和 AI 助手](#agents)
6. [进阶小技巧](#tips)
7. [常见问题、安全边界、升级与卸载](#faq)

<a name="why"></a>

## 一分钟看懂它能帮你解决什么问题

假设 AI 正在替你整理访达里的文件，你需要在旁边接个电话。按 **⌃⌘Q** 真锁屏后，macOS 会把桌面交给登录界面，依赖桌面的工具就没法照常操作了。

按 **⌃⌘L** 则会在每块屏幕上盖一层幕布。旁人看到的是风景，点在幕布空白处也碰不到下面的文件。Mac 仍然解锁，所以 [agent-desktop](https://github.com/vercel-labs/agent-desktop) 这类能直接找到应用按钮和列表的工具，通常可以继续工作。

> **v0.3.1 的「只锁不露」** 指正式幕布的本机退出方式。按 Esc（幕布有焦点时）、再按 ⌃⌘L 或点右下角按钮，应用先请求苹果锁屏，等待确认时继续遮挡。回来后用 Touch ID（如可用）或系统密码解锁，就能看到桌面。

如果你要离开无人照看的 Mac，**直接按 ⌃⌘Q 并确认已锁定**。幕布用来防旁观和鼠标误点，无法阻止他人使用这台仍解锁的电脑。

<a name="install"></a>

## 第一步：下载与安装（无需懂代码、无需装 Xcode）

1. 点左上角 ** → 关于本机**。确认「芯片」是 Apple M 系列，macOS 版本为 **14 或更高**。Intel Mac 不适用此安装包。
2. 打开 [GitHub Releases 最新版页面](https://github.com/Devilsparta/AgentCurtain/releases/latest)，在 **Assets** 展开下载列表，选名字以 **`-macos-arm64.dmg`** 结尾的文件。以 [v0.3.1](https://github.com/Devilsparta/AgentCurtain/releases/tag/v0.3.1) 为例，文件名是 `AgentCurtain-v0.3.1-macos-arm64.dmg`。跳过 Source code。
3. [核对下载文件](#verify)后，双击「下载」文件夹里的 DMG。把 **AgentCurtain.app** 拖到访达侧边栏的「应用程序」。等复制完成，推出安装磁盘。
4. 打开「应用程序」，双击 **AgentCurtain**。它住在屏幕顶部菜单栏，平时没有主窗口。把鼠标停在两个重叠矩形上，看到「AgentCurtain」即可[开始预览](#gallery)。

<a name="verify"></a>

<details>
<summary><strong>如何核对下载文件？</strong> 展开看 v0.3.1 的例子</summary>

在同一发布页下载 `SHA256SUMS.txt`，用文本编辑打开。按 **⌘空格**，搜索「终端」并打开，粘贴下面这行，按回车。假设 DMG 保存在默认的「下载」文件夹，其他版本请替换文件名。

```bash
shasum -a 256 ~/Downloads/AgentCurtain-v0.3.1-macos-arm64.dmg
```

把结果开头的 64 位字符与清单里 **同名 DMG 那一行**逐字对照。v0.3.1 的 DMG 应为 `10d7d793c7a54ddf82892a3347ef31330eda7855e47a866a08a894708ff0f5e1`。不一致就停止安装。匹配说明文件与发布清单一致，仍需自行判断是否信任来源。

</details>

<a name="first-open"></a>

### 首次打开提示「无法验证开发者」或「已损坏」怎么办？

社区版 v0.3.1 采用临时签名，未经 Apple 公证。浏览器下载的文件通常带隔离标记，macOS 会在首次打开时检查它。请先看清提示。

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
| 从正式幕布回到 Mac | **Esc**、再按 **⌃⌘L** 或移到右下角点 **锁屏并退出 (Esc)** | 请求系统锁屏，确认后撤幕。用苹果原生方式解锁 |
| 直接锁定电脑 | **⌃⌘Q** | 随时交给 macOS 处理，预览时也会真锁屏 |
| 手滑少按了 Control | **⌘Q / ⌘W / ⌘H / ⌘M** | 幕布有焦点时会拦住这些误关、隐藏或最小化操作。焦点在别处时，按键仍由那个应用处理 |

**Esc 没反应？** 先点一下幕布空白处再按，或用已启用的全局快捷键。若右下角提示「请按 ⌃⌘Q 锁定 Mac」，请照做。请求失败或等了两秒还没确认锁屏时，应用会继续遮挡。显示器变暗本身不能证明已经上锁。

**担心几分钟后自动息屏？** 「幕布期间防止自动息屏」默认勾选。应用会在显示幕布时请求保持屏幕点亮，可能更耗电。要恢复平常的空闲休眠设置，取消勾选，或在[配置文件](#tips)中把 `keep_awake_while_active` 设为 `false`。只改一次可用 `agent-curtain on --no-keep-awake`。合盖、主动锁屏和系统安全策略仍然有效。

<a name="agents"></a>

## 第四步：搭配 agent-desktop 与主流 AI Agent

Antigravity、Claude Code、Codex 和 Gemini CLI 都可以在允许执行本机命令时使用这套流程。先完成[命令行设置](#cli)，再按 [agent-desktop 的说明](https://github.com/vercel-labs/agent-desktop) 安装工具、检查辅助功能权限。幕布不会代替工具申请权限。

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
  "keep_awake_while_active": false
}
```

这个例子将主快捷键换成 **⌃⌘P**，另加 **⌃⌘K**，开启随机轮换，允许自动息屏。只想换字母就只改 `key`。两个字母必须不同，使用英文字母，Q 留给苹果锁屏。若快捷键冲突，两组都可能失效。检查菜单「启用应用快捷键」与「状态诊断…」。

**多屏和电池。** 主屏用 Metal 渲染 3D，目标每秒 60 帧，低电量模式下为 30 帧。开启 macOS「减弱动态效果」后改为静态构图。副屏显示同色系渐变，加载场景时主屏也会先显示渐变。想让每块屏幕全黑，选 Minimal。

**为什么新来的 AI 也可能认得它？** 窗口标题里写了 `AgentCurtain [DO NOT CLOSE ...]`，辅助功能说明提醒 AI 直接操作目标应用，把退出按钮留给本机用户。软件可能忽略这条提示，请给 AI 明确指令。

<a name="faq"></a>

## 常见问题与诚实的安全边界（FAQ）

### 1. 有幕布就等于锁屏吗？

不等于。正式幕布的本机退出会请求系统锁屏，底下的桌面在锁定前仍处于解锁状态。切换空间、接入屏幕、程序崩溃或同账户的其他程序都可能让桌面露出来。需要真正限制访问时按 **⌃⌘Q**，确认看到苹果锁屏界面。

### 2. 画面卡住，该怎么恢复？

首先按 **⌃⌘Q**。幕布使用 macOS 高层窗口（通常为 1500），低于光标，不拦截系统锁屏快捷键。可以试 **⌥⌘Esc** 打开[强制退出窗口](https://support.apple.com/zh-cn/102586)。系统窗口能否显示在上方、菜单栏应用是否列出，取决于系统状态。

确认周围安全后，可从已有终端运行 `agent-curtain off` 撤幕，或 `agent-curtain stop` 撤幕并退出应用。**这两条命令和强制退出都可能直接露出桌面。** 正式幕布期间，菜单会暂时隐藏「退出」和「状态诊断」。

### 3. 它会收集我的 Mac 密码吗？

不会。AgentCurtain 没有密码输入框，也不验证密码。只有 macOS 负责解锁。如果显示器只是休眠，唤醒后何时要密码取决于[系统锁定设置](https://support.apple.com/zh-cn/guide/mac-help/mchlp2270/mac)。

### 4. 按了 ⌃⌘Q 之后，远程 AI 还能操作桌面吗？

请让 AI 停下。AgentCurtain 检测到 `os_screen_locked` 后拒绝新的桌面任务，等你在 Mac 上解锁。它不会自动解锁，也不能替你停止所有独立运行的脚本或远程服务。

### 5. 怎样升级？

回到桌面，点菜单栏图标 →「退出 AgentCurtain」。按[安装步骤](#install)把新应用拖进「应用程序」，选择替换，再打开。个人设置单独保存在 `~/.config/agent-curtain`，替换应用会保留它们。

### 6. 怎样彻底卸载？

1. 从菜单退出应用，将「应用程序」里的 `AgentCurtain.app` 移到废纸篓。
2. 在访达按 **⇧⌘G**，分别前往 `~/.config` 和个人主目录 `~`，移除前者里的 `agent-curtain` 设置文件夹，以及后者里的 `.agent-curtain` 运行目录（如有）。按 **⇧⌘.** 可显示隐藏项目。
3. 如果做过[命令行设置](#cli)，只删除自己创建的 `~/.local/bin/agent-curtain`、`~/.local/bin/curtain` 两个链接，并移除自己在 `~/.zshrc` 里添加的 PATH 行。另装的 Skill 可在对应 AI 工具里单独移除。无需卸载系统登录插件。

[⬆️ 回到目录](#目录) · [⬅️ 返回项目首页](../README.zh-CN.md) · [English](USER_GUIDE.md)
