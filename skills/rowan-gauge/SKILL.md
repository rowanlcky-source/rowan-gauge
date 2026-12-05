---
name: rowan-gauge
description: Enable, resume, or hide the Rowan Gauge bar for local chats in Codex on macOS. 用户想在 Mac 版 Codex 输入框下启用、恢复或停用祖母绿实时用量栏，查看当前聊天的输入、输出、缓存读取和上下文余量时使用。
---

用户要求启用或恢复时，从本文件所在的 Skill 目录运行 `/bin/bash ./scripts/enable.sh`。组件随 Skill 提供。脚本校验并打开组件，菜单栏会出现柱状图标。若 Codex 已打开，用户可以在弹窗里选「退出并重新打开 Codex」，也可以选「继续聊天」稍后再启用。让用户自己选择。

脚本成功表示已发出打开请求。进入本地对话后，用量栏才有显示位置；收到本次对话的用量记录后才有数字。用户从原图标重新启动 Codex 后，可再次说「启用 Rowan Gauge」。

用户要暂时隐藏时，请其点 macOS 菜单栏的柱状图标，选「停用用量栏」。只询问功能或安装方式时，直接回答。

For an English request such as “Enable Rowan Gauge”, use the same script. Respond in the user’s language. The footer defaults to Auto. Its expanded Language control can switch between English and Chinese. Native menus and restart prompts follow macOS.
