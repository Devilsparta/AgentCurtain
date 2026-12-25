## AgentCurtain v0.5.0

Thanks to the community engineers who described unattended runs stuck behind approval prompts and asked how a closed MacBook would recover after a crash. Both reports shaped this release.

- **Read-only prompt alerts.** The curtain shows a count and the oldest wait by default. Choose Frosted Pill, Mono Ribbon or Warm Ambient and one of four positions. Detailed mode shows an app name and a sanitized summary that may still contain private information. The HUD cannot approve, dismiss or click through. Press Esc or ⌃⌘L and unlock macOS to review.
- **Optional closed-lid protection.** Off by default. Install the helper from the menu after copying the app into Applications. Each full curtain can hold a lease for its lifetime or for 1, 2 or 4 hours. The helper tracks ownership, respects external power changes and uses socket disconnection and startup recovery for crash cleanup. Expiry and the battery guard leave the curtain up. With no external display, closing the lid pauses rendering.

Check `agent-curtain prompt-hud`, `agent-curtain power lid` and `agent-curtain status --json`. Prompt detection is best effort. It uses existing Accessibility trust for app dialogs. The optional helper needs administrator authorization at installation. Check the lease before closing the lid and turn protection off before packing your Mac. A privacy curtain keeps the underlying session unlocked. Press ⌃⌘Q for a native lock.

## 中文说明

感谢社区工程师反馈无人值守时审批弹窗卡住任务的情况，也感谢大家提出应用崩溃后合盖防休眠该如何恢复的问题。这两项反馈直接推动了本次更新。

- **幕布上的只读提醒**默认只显示等待数量和最久等待时间。可选磨砂胶囊、仪器光带、微光氛围三种样式及四个位置。详细模式会显示应用名和脱敏摘要，仍可能包含隐私信息。提醒层不能代为批准、关闭或透传点击。按 Esc 或 ⌃⌘L，等 macOS 锁屏并解锁后查看原弹窗。
- **按次合盖防休眠**默认关闭。把应用放入「应用程序」后，可从菜单授权安装助手。每次正式开启幕布，可选择跟随幕布或限时 1、2、4 小时。助手跟踪设置归属，尊重外部电源设置修改，通过套接字断线和启动恢复处理崩溃。到期或触发低电量保护时保留幕布。合盖且没有活动外屏时暂停渲染。

可用 `agent-curtain prompt-hud`、`agent-curtain power lid` 和 `agent-curtain status --json` 查看状态。应用弹窗识别依赖已有辅助功能权限，存在漏报和误报的可能。可选助手安装时需要管理员授权。合盖前先确认租约生效，放进包前关闭保护。幕布下的会话保持解锁，按 ⌃⌘Q 可直接锁定 Mac。

**macOS 14+ · Apple silicon** — [User guide](https://github.com/Devilsparta/AgentCurtain/blob/v0.5.0/docs/USER_GUIDE.md) · [中文指南](https://github.com/Devilsparta/AgentCurtain/blob/v0.5.0/docs/USER_GUIDE.zh-CN.md) · [SHA256SUMS.txt](https://github.com/Devilsparta/AgentCurtain/releases/download/v0.5.0/SHA256SUMS.txt)
