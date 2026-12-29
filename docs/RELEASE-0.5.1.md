## AgentCurtain v0.5.1

Two read-only indicators now separate requests that need your attention from notifications that can wait.

- **Top right · Blocking prompts.** The amber alert shows how many requests are waiting and how long the oldest has waited. The timer now follows your language. To review a request, press Esc or ⌃⌘L, then unlock macOS and use the original prompt.
- **Top left · Private notifications.** The blue bar shows a count by default. Choose privacy and position separately for each indicator. Up to 50 recent notifications stay in memory and are cleared when the curtain closes.
- **Quiet deliveries.** When full-screen presentation mode silences a banner, AgentCurtain can still count its delivery. It matches deliveries to visible banners to avoid double counting. Detection is best effort. Full-screen input and presentation restrictions stay in place.

## 中文说明

幕布上新增独立的通知栏，方便你一眼分清哪些请求正在等你处理，哪些消息可以稍后再看。两个提醒区都只读。

- **右上角 · 阻塞提醒。** 琥珀色提醒显示等待中的请求数和最久等待时间，计时文字会随界面语言切换。按 Esc 或 ⌃⌘L，待 macOS 锁屏后解锁，再回到原弹窗处理。
- **左上角 · 私密通知栏。** 蓝色通知栏默认只显示数量。两处提醒的隐私模式和位置可分别设置。最近的通知最多保留 50 条，只存于内存，退出幕布即清空。
- **静默送达也可计数。** 全屏演示模式隐藏横幅时，幕布仍可跟踪送达记录，并与可见横幅匹配去重。部分通知可能漏记，全屏时的输入限制和演示保护保持不变。

**macOS 14+ · Apple silicon** · Developer ID signed and notarized by Apple. 已使用 Developer ID 签名并通过 Apple 公证。

Install or upgrade with Homebrew / 通过 Homebrew 安装或升级

```sh
brew install --cask devilsparta/tap/agent-curtain
brew upgrade --cask agent-curtain
```

To verify, download the DMG, ZIP, TAR.GZ and [SHA256SUMS.txt](https://github.com/Devilsparta/AgentCurtain/releases/download/v0.5.1/SHA256SUMS.txt) into one folder. 将这四个文件放在同一目录下，运行 `shasum -a 256 -c SHA256SUMS.txt` 校验。
