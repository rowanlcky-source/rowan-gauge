# Rowan Gauge · Live token usage for Codex on Mac

English · [简体中文](README.md)

Rowan Gauge is a free token usage monitor for the Codex desktop app on macOS. See input tokens, output tokens, cache reads and remaining context in one line below your local chat. Expand the bar to compare the latest request with the conversation total.

[![Project sponsor OneMux. Up to 90% off AI models. Visit OneMux.](../../docs/rowan-gauge/onemux-sponsor-en.png)](https://onemux.net/)

## How do I install Rowan Gauge in Codex for Mac?

You need macOS 13 or later and the Codex desktop app. Both Apple silicon and Intel Macs are supported.

Copy the whole line into a Codex chat on your Mac.

```text
Install Rowan Gauge from https://github.com/rowanlcky-source/rowan-gauge and enable the usage bar below the chat input.
```

When you are ready to restart, choose **Quit and Reopen Codex**, then open a local chat. If a reply is still coming in, choose **Keep Chatting**. After starting Codex again from its regular icon, you can ask “Enable Rowan Gauge.”

## Inside the usage bar

**Expanded view** · Click the bar to see remaining context, recent input trends and a breakdown of the last request alongside session totals.

![Expanded Rowan Gauge showing context remaining, input history, cache reads and token counts](../../docs/rowan-gauge/usage-expanded-en.png)

**Collapsed view** · See input, output, cache reads and remaining context while you chat.

![Collapsed usage bar showing the six session metrics](../../docs/rowan-gauge/usage-bar-en.png)

*Both previews use sample data.*

## Language and controls

Expand the bar and use **Language** to choose **Auto**, **English** or **中文**. Auto uses the page language when available and otherwise uses the browser language. Mac menus and restart prompts use the system’s preferred supported language.

The menu bar chart icon lets you hide or resume the bar. To uninstall, quit Codex, remove the skill and delete `~/Library/Application Support/Emerald Usage/skill-runtime`.

## Usage data

The bar reads the current local chat’s usage records on your Mac and refreshes as new records arrive. Cache reads are included in input. Context remaining uses the most recent request and its reported window size. Session totals accumulate across requests. Missing numbers appear as a dash.

**Why does a new chat show a dash for remaining context?** Rowan Gauge waits for Codex to record usage for that conversation. If a record includes token counts but no context window size, the bar shows the available counts and leaves remaining context as a dash.

[macOS component source](../../native/rowan-gauge)
