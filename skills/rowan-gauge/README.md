# Rowan Gauge · Mac 版 Codex 实时 Token 用量栏

[English](README.en.md) · 简体中文

Rowan Gauge 是 Mac 版 Codex 的免费用量工具。在本地聊天的输入框下，一行就能看到输入 Token、输出 Token、缓存读取和上下文余量。点击展开，可以对比最近一次请求和整条对话的用量。

[![项目赞助商 OneMux：主流 AI 模型低至1折。点击访问官网。](../../docs/rowan-gauge/onemux-sponsor-zh.png)](https://onemux.net/)

## 如何在 Mac 版 Codex 安装 Rowan Gauge？

需要 macOS 13 或更新版本，以及已安装的 Codex 桌面版。支持 Apple 芯片和 Intel Mac。

复制下面一整行，发给 Mac 版 Codex。

```text
请从 https://github.com/rowanlcky-source/rowan-gauge 安装 Rowan Gauge，并启用输入框下方的用量栏。
```

准备好重启时，在弹窗中选「退出并重新打开 Codex」。如果还在等回复，先选「继续聊天」。进入本地聊天后即可看到用量栏。如果之后从原图标重新启动 Codex，可以说「启用 Rowan Gauge」。

## 用量栏长什么样？

**展开看明细** · 点一下用量栏，就能看到剩余上下文、最近输入趋势，以及最近一次请求和整条对话分别用了多少 token。

![Rowan Gauge 展开效果，含上下文余量、最近输入趋势、缓存读取和逐项用量](../../docs/rowan-gauge/usage-expanded.png)

**折叠看概览** · 聊天时留一行，就能看到输入、输出、缓存读取和上下文余量。

![Rowan Gauge 折叠效果，一行展示六项会话指标](../../docs/rowan-gauge/usage-bar.png)

*两张预览均使用示例数据。*

展开用量栏后，在底部「语言」选择自动、English 或中文。Mac 菜单和重启提示跟随系统语言。

## 数据与开关

- 折叠时也能看到输入、输出和缓存读取。缓存读取属于输入的一部分。
- 上下文余量按最近一次请求的总用量和该次上下文容量计算。累计用量单独显示。新对话或缺少用量记录时，数值显示 `—`。
- 用量来自当前本地对话的 Codex 会话记录，按对话 ID 匹配，在记录更新后刷新。工具在本机处理这些数据。
- 想临时隐藏时，在 macOS 菜单栏点柱状图图标，选「停用用量栏」。想恢复时，在同一菜单选「打开 Codex 并显示用量」。要卸载 Skill 版，正常退出 Codex 后移除 Skill，再删除 `~/Library/Application Support/Emerald Usage/skill-runtime`。

**为什么新对话的上下文余量显示 `—`？** Rowan Gauge 等待 Codex 写入这条对话的第一条用量记录。若记录中只有 Token 数，没有上下文容量，用量栏会显示已有的数字，上下文余量继续显示 `—`。

## 开发

在 [Mac 组件源码目录](../../native/rowan-gauge) 下运行 `./build.sh` 可本地构建。生成正式安装包用 `./scripts/release.sh`，通过 `SIGN_ID` 和 `NOTARY_PROFILE` 指定发布方的 Developer ID 和公证配置。发布脚本将已签名、公证的用量组件打入 Skill，并输出独立 Skill 压缩包和可选的 Mac 安装包。
