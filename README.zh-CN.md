# AgentCurtain

[English](README.md) · MIT · macOS 14 及以上版本 · Apple Silicon

AgentCurtain 0.1.0 可以为桌面命令加上可见的限时隐私幕布。命令始终以当前登录用户的身份运行。**使用前请本人解锁 Mac。** 检测到锁屏或不在本地控制台时，CLI 会在启动命令前退出。本版不包含自动解锁、认证插件、特权守护进程或系统安装器。

## 快速上手

用 Swift 6 和完整 Xcode 工具链构建。如果独立 Command Line Tools 找不到 Testing 模块，可像下面这样仅为当前终端选择工具链。无需打开 Xcode 界面。

```bash
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
swift test
./scripts/build-all.sh
./scripts/smoke.sh
export PATH="$PWD/dist/bin:$PATH"
curtain doctor --json
curtain exec -- echo "hello curtain"
```

下载压缩包后，请先与 `SHA256SUMS.txt` 中对应的哈希值比对。完整解压目录，将其中的 `bin` 加入 PATH，保留同级的 Guardian 应用。默认构建采用临时签名，macOS 可能阻止下载的程序运行。可在本地从源码构建，或选择可信的已公证发行版。

**预览模式**会短暂覆盖所有显示器。移鼠标或按任意键即可结束。预览仅监听应用窗口内的事件，退出时不会请求锁屏。

```bash
curtain preview-curtain --duration 4 --reason "隐私幕布演示"
```

## 配合桌面 Agent

用 [agent-desktop](https://github.com/vercel-labs/agent-desktop) 或 [Peekaboo](https://github.com/openclaw/Peekaboo) 查看和操作桌面。AgentCurtain 负责传递参数，不实现点击，也不代替工具申请权限。

```bash
curtain exec -- agent-desktop status
curtain exec -- agent-desktop snapshot --help
curtain exec -- peekaboo --help
```

Antigravity、Claude Code、Codex 和 Gemini CLI 均可通过 Shell 调用这些命令。集成方式为 CLI 和 [Agent Skill](skills/agent-curtain/SKILL.md)，不附带编辑器扩展或 MCP 服务。可在源码目录运行 `npx skills add . --skill agent-curtain`。仓库公开后也可使用 `npx skills add Devilsparta/AgentCurtain --skill agent-curtain`。

### 单任务保护

**此模式可能终止前台任务并锁屏。** 请先保存工作，并在系统设置中检查 Guardian 的输入监控权限。未建立输入监听或未能显示所有幕布窗口时，命令不会启动。任务原因显示在主屏幕，请勿填入敏感信息。

```bash
curtain exec --always-curtain --ttl 120 --reason "检查窗口" -- agent-desktop status
```

子进程正常结束后收起幕布并保留退出码。检测到物理输入、超时、收到中断信号或失去监听时，Guardian 会取消托管的子进程并请求锁屏。看门狗进程在 Guardian 的通信管道意外断开时请求锁屏。它无法处理进程卡死，也无法保证所有后代进程都已退出。

### 多步租约

**独立租约到期或主动停止时会请求锁屏。** 下例需要 Bash 和 jq。若中断时必须同时终止命令，建议改用单次受保护的 `exec` 包裹前台脚本。

```bash
set -euo pipefail
id=$(curtain lease start --ttl 120 --reason "查看桌面窗口" --json | jq -er '.data.lease_id')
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

## 命令速查

所有命令都支持 `--json`。请将它放在子命令分隔符之前。`curtain` 是指向 `agent-curtain` 的软链。

| 命令 | 功能 |
| --- | --- |
| `status` | 会话状态、用户态 Broker 连接、应用和系统组件清单、权限预检及活跃租约 |
| `doctor` | 只读检查和后续建议，不请求授权 |
| `preview-curtain [--duration 4] [--reason TEXT]` | 带倒计时的幕布演示 |
| `exec [--always-curtain] [--ttl 120] [--reason TEXT] -- COMMAND ...` | 默认直接替换 CLI 进程并继承标准流。TTL 仅用于保护模式 |
| `lease start [--ttl 120] [--reason TEXT]` | 开启一个用户会话幕布，返回 UUID 和 ISO 8601 到期时间 |
| `lease renew --lease-id UUID [--ttl 120]` | 从当前时刻重新计算到期时间 |
| `lease status` | 获取活跃状态及租约信息 |
| `lease stop [--lease-id UUID]` | 结束指定租约，省略 ID 时结束当前租约 |
| `enable --dry-run` | 检查便携目录布局，明确列出零项系统修改。实际启用和卸载均返回不支持 |

时长取 1 至 3600 的整数秒。JSON 模式把子进程的标准输出转到标准错误，保证标准输出仅包含一个封装结果。非零子进程退出码也属于执行完成，请检查 `exit_code` 和 CLI 退出码。

```json
{"version":"0.1.0","ok":true,"command":"exec","data":{"mode":"passthrough","exit_code":0}}
```

```json
{"version":"0.1.0","ok":false,"command":"exec","error":{"code":"screen_locked","message":"An unlocked local desktop is required.","recovery":"Ask the user to unlock macOS at the console, then retry."}}
```

## 架构与限制

```mermaid
flowchart LR
  CLI --> Gate[检查控制台会话]
  Gate -->|锁屏或离开控制台| Stop[返回错误]
  Gate -->|已解锁| Direct[直接替换进程]
  Gate -->|需要遮罩| Guardian[Guardian 应用]
  Guardian --> Screens[每块显示器一个窗口]
  Guardian --> Input[只读输入监听]
  Guardian --> Job[托管子进程或独立租约]
  CLI <-->|本地 JSON 套接字| Guardian
  Guardian -->|管道| Watchdog[看门狗]
```

- Broker 运行在 Guardian 内部。控制套接字使用私有目录、同用户身份检查、消息长度限制和读取超时。同用户进程能查看和管理租约。IPC 不接受执行命令或解锁请求。
- 幕布可以减少旁观者看到屏幕内容的机会，无法阻止截屏、控制其他应用、拦截输入或保证在空间切换、显示器热插拔和睡眠时持续遮挡。截图可能包含幕布。系统锁定标志和锁屏请求依赖未公开的 macOS 行为，可能随系统版本变化。重要任务请本人确认锁屏结果。
- 过滤器忽略带特定标记或来源 PID 为正的事件。PID 为零的按键、点击、滚轮立即触发中断，移动距离累计超过六个单位时触发。启发式判断可能误判，不记录按键内容，也不保证固定响应上限。
- 独立租约无法接管另行启动的工具。会话状态为采样结果，默认直通仅在开始时检查一次。锁屏请求可能失败，请先保存工作，并对重要任务保持监督。

## 验证与分发

`swift test` 使用内存替身模拟会话、权限、输入与锁屏请求，并测试临时目录中的真实套接字和无害子进程。`./scripts/smoke.sh` 只运行只读诊断、干跑和无害直通检查，不启动幕布或保护租约。

用 `./scripts/package-release.sh 0.1.0` 在 `dist/release` 生成 tar.gz、ZIP 和 SHA-256 清单。CI 由推送和拉取请求触发。Release 由版本匹配的标签或在该标签对应提交上手动触发。两者均使用 macOS 15。

如需 Developer ID 分发，请先构建，将 `DEVELOPER_ID` 设为 Developer ID Application 签名身份，将 `NOTARY_PROFILE` 设为现有钥匙串配置名。仅在明确要向 Apple 提交时运行 `./scripts/notarize-release.sh`。脚本会启用加固运行时并签名应用与 CLI，提交应用公证，装订并验证票据，然后重新打包并提交 ZIP。ZIP 本身不能装订票据。详见 [Apple 公证工作流](https://developer.apple.com/documentation/security/customizing-the-notarization-workflow)。
