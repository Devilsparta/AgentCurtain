# AgentCurtain

[English](README.md) · macOS 14 及以上版本 · Apple Silicon · MIT

为 [agent-desktop](https://github.com/vercel-labs/agent-desktop) 和 [Peekaboo](https://github.com/openclaw/Peekaboo) 准备的菜单栏应用与命令行工具。按 **⌃⌥⌘L** 在每块显示器上显示黑色遮罩。再次按快捷键、点击遮罩，或在遮罩有焦点时按 Esc 即可退出。

> **任何人都能收起遮罩，当前会话仍处于解锁状态。** 离开工位时，请使用 **⌃⌘Q** 锁定 Mac。AgentCurtain 保留系统锁屏快捷键，永远不会索要登录密码。

## 安装

用 `SHA256SUMS.txt` 中对应的哈希值校验下载文件。把 `AgentCurtain.app` 复制到“应用程序”，或保留在解压后的 `bin` 同级目录。打开应用即可看到菜单栏图标。默认分发包使用临时签名。如果 macOS 阻止运行，请从源码构建或使用可信的已公证版本。

把解压后的 `bin` 目录加入 PATH 即可使用 `agent-curtain` 及其短别名 `curtain`。应用内部也附带一份 CLI。如果只把应用复制到了“应用程序”，可这样使用。

```bash
export PATH="/Applications/AgentCurtain.app/Contents/MacOS:$PATH"
agent-curtain status --json
agent-curtain doctor --json
```

## 搭配 agent-desktop

运行桌面任务前先检查会话。想了解幕布效果时，可以先试用限时预览。

```bash
agent-curtain preview --duration 4
agent-curtain exec -- agent-desktop status
agent-curtain exec --lock-after --reason "检查完成" -- agent-desktop status
agent-curtain hide
```

CLI 在运行工具前检查控制台会话。如果 Mac 已锁定或用户不在本地控制台，命令会返回错误。默认直通会直接替换 CLI 进程，保留目标工具的参数、标准流和退出码。使用 `--lock-after` 时，CLI 等待子进程结束后再显示防窥遮罩，即使子进程退出码非零也会请求显示。若请求失败，错误信息中会包含子进程退出码。

同样可以包裹 `peekaboo`，或通过 Antigravity、Claude Code、Codex 和 Gemini CLI 的 Shell 工具调用。在源码目录中用 `npx skills add . --skill agent-curtain` 安装[可选 Skill](skills/agent-curtain/SKILL.md)，也可以使用 `npx skills add Devilsparta/AgentCurtain --skill agent-curtain` 从 GitHub 安装。

### 遮罩的边界

每块屏幕都会显示黑色窗口和退出提示。可选的任务原因会显示在主屏幕，请避免填写敏感信息。菜单、系统界面和更高层级的窗口可能依然可见。显示器变化时应用会重建遮罩；无法覆盖所有显示器时会收起窗口并报告错误。

应用使用普通 AppKit 窗口，不全局拦截输入、不修改苹果菜单、不阻止截屏，也不监听击键内容。桌面工具需要自行取得所需权限。遮罩可能改变焦点，截图也可能包含遮罩。基于辅助功能的窗口操作能否继续取决于具体应用，无法保证远程控制始终可用。应用不会阻止睡眠或系统锁屏。

## 命令

所有命令都支持 `--json`，请放在子命令分隔符之前。

| 命令 | 行为 |
| --- | --- |
| `start` 或 `daemon` | 按需启动菜单栏应用，就绪后返回 |
| `stop` | 收起幕布，释放应用快捷键并退出 |
| `show [--reason TEXT]` 或 `lock [--reason TEXT]` | 显示可随时退出的幕布，必要时启动应用 |
| `hide` | 收起幕布，保留菜单栏应用 |
| `preview [--duration 4]` | 启动 1 至 60 秒的倒计时后立即返回，已有持续遮罩时拒绝替换 |
| `status` | 报告会话、应用、快捷键、辅助功能预检及遮罩状态 |
| `doctor` | 只读诊断，不请求授权或启动应用 |
| `hotkey status` | 查看已配置和已注册的应用快捷键 |
| `hotkey enable` 或 `hotkey restore` | 启用应用快捷键，或释放并停用它们 |
| `exec [--lock-after] [--reason TEXT] -- COMMAND ...` | 在已解锁的控制台运行命令，可选结束后显示遮罩 |

`curtain_visible` 表示窗口显示状态。`curtain_locked` 和 `hotkey_hijacked` 始终为假。`os_screen_locked` 反映采样时的系统锁屏标志，离开控制台请检查 `session` 是否为 `off_console`。会话检测依赖 WindowServer 的未公开行为，结果仅供参考。

使用 `exec --json` 时，子进程标准输出会转到标准错误，标准输出仅包含一份 JSON 结果。命令执行完成时仍可能返回非零退出码。

```json
{"version":"0.1.0","ok":true,"command":"exec","data":{"exit_code":0,"curtain_locked":false}}
```

## 快捷键和本地通信

应用运行时默认注册 **Control + Option + Command + L**。如需再加一个使用相同修饰键的快捷键，将以下内容写入 `~/.config/agent-curtain/config.json` 后重启应用。

```json
{"enabled":true,"additional":"P"}
```

附加键可选 L、Q 以外的单个 ASCII 字母，按 ANSI 物理键位识别。遇到注册冲突会撤销本组注册并在诊断中提示。`hotkey restore` 保留附加键配置并停用注册。全局偏好设置保持不变。

菜单栏应用通过 `~/.agent-curtain/run/daemon.sock` 接收按行分隔的 JSON 请求。连接双方必须属于相同用户。该用户的其他进程也能显示或收起遮罩。套接字只接受固定操作，子命令由 CLI 在本地运行。

## 构建与验证

使用完整 Xcode 提供的 Swift 6 工具链。如果独立 Command Line Tools 无法导入 Testing，可仅在当前终端设置 `DEVELOPER_DIR`。

```bash
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
swift test
./scripts/build-all.sh
./scripts/smoke.sh
./scripts/package-release.sh 0.1.0
```

单元测试通过协议替身模拟会话、权限、窗口、快捷键注册、配置和命令执行。套接字测试使用私有临时目录。冒烟测试仅运行帮助、状态、诊断和快捷键状态查询。

给构建及打包脚本设置 `APPLE_SIGNING_IDENTITY` 可使用 Developer ID 证书签名，默认使用临时签名，公证需另行完成。打包脚本在 `dist/release` 生成 DMG、tar.gz、ZIP 和校验和。CI 在 macOS 15 上测试推送和拉取请求。Release 支持匹配版本的标签推送或手动选择标签对应提交。
