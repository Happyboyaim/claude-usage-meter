# Claude Usage Meter

A small macOS menu bar app that shows how much of your Claude plan's usage limits you have left, so you don't have to open Claude Code's `/usage` screen to check:

- **5h**: the current session (the rolling 5-hour window)
- **Wk**: the weekly limit (all models)

![Claude Usage Meter in a dark macOS menu bar with its dropdown open](docs/preview.png)

*The 5h and Wk bars in the menu bar, and the dropdown with session, weekly and Sonnet limits.*

> **Unofficial.** This project is not made by, affiliated with, or endorsed by Anthropic. It reads usage from an Anthropic endpoint that is **not publicly documented**, so it may stop working at any time without notice. Use at your own risk.

## What it shows

In the menu bar: two small stacked bars, each tagged and followed by the percent left. **5h** sits on top and **Wk** underneath. Each bar fills with the share you still have. You can switch the tags to `S` / `W` or hide them under ⋯ > Menu Bar Labels. The icon is a template image, so it matches light, dark and tinted menu bars, and it dims when the reading isn't fresh.

Click it for the dropdown:

- two ring gauges (green, then amber, orange and red as a limit runs out) with % left and when each limit resets, in your local time
- a thin bar for the weekly Sonnet limit, if your plan reports one
- a Live / Last reading badge and the time of the last update
- a refresh button (⌘R)
- a ⋯ menu with Menu Bar Labels, Open at Login and Quit

It checks every 5 minutes and right after your Mac wakes.

## Requirements

- macOS 13 (Ventura) or later
- Swift, from Xcode or the Command Line Tools (run `xcode-select --install` if `swift --version` fails)
- [Claude Code](https://docs.anthropic.com/en/docs/claude-code) installed and signed in with your Claude account

## Install

1. Clone the repo:
   ```
   git clone https://github.com/Happyboyaim/claude-usage-meter.git ~/claude-usage-meter
   cd ~/claude-usage-meter
   ```
2. Optional: check that the data source works on your machine. This prints the raw response and never prints your token:
   ```
   bash scripts/check-usage.sh
   ```
   You want `HTTP 200` and numbers under `five_hour` and `seven_day`.
3. Build, install to `~/Applications`, and start it:
   ```
   bash scripts/install.sh
   ```
4. If macOS asks whether **security** may use the "Claude Code-credentials" Keychain item, enter your Mac login password and choose **Always Allow**. That's macOS's own Keychain prompt; the app never sees your password. The prompt can come back after Claude Code updates its sign-in.
5. Optional: turn on **Open at Login** in the ⋯ menu.

The app is ad-hoc signed on your machine during the build, so no Apple developer account is needed.

To remove it: `bash scripts/uninstall.sh`

## How it works

1. **Main source: Anthropic's usage endpoint.** The app calls `https://api.anthropic.com/api/oauth/usage` with the OAuth token that Claude Code already stores in your Mac's Keychain (item `Claude Code-credentials`, or `~/.claude/.credentials.json` if Claude Code uses that). This is the same data Claude Code's `/usage` screen shows.
   - **Not officially documented.** The address, the `anthropic-beta: oauth-2025-04-20` header and the response fields (`five_hour`, `seven_day`, each with `utilization` 0–100 and `resets_at`) come from other open-source tools that use it (listed below). Anthropic could change or close it at any time.
   - **The token expires** after a while, and only Claude Code renews it. If you haven't used Claude Code recently, the dropdown will say the sign-in expired. Use Claude Code once, then press Refresh. This app never renews, rewrites or stores the token.
   - A token from `claude setup-token` won't work here. It needs the normal Claude Code sign-in (`/login` with your Claude account).
2. **Backup source (optional, documented): Claude Code's status line.** On Pro and Max plans, Claude Code passes `rate_limits.five_hour` and `rate_limits.seven_day` to a status line command. `scripts/statusline-tee.sh` saves that input so the app can fall back to it if the live check fails. It's only as fresh as your last Claude Code message, and the app labels it that way.

### Turning on the backup source

```
mkdir -p ~/.claude/usage-meter
cp scripts/statusline-tee.sh ~/.claude/usage-meter/
chmod +x ~/.claude/usage-meter/statusline-tee.sh
```

Then in `~/.claude/settings.json`:

```json
"statusLine": { "type": "command", "command": "~/.claude/usage-meter/statusline-tee.sh" }
```

If you already have a `statusLine` command, keep it by passing it in quotes:
`"command": "~/.claude/usage-meter/statusline-tee.sh 'your existing command'"`.
With no existing command, the script shows nothing in Claude Code's status line; it only saves the data.

## Privacy and security

- The token is read locally and sent only to `api.anthropic.com`. Redirects are refused, so it can't be forwarded to another host.
- Nothing is logged or sent anywhere else, and the token is never written to disk.
- The optional backup file (`~/.claude/usage-meter/statusline.json`) holds Claude Code's status line input (model, folder, usage) and stays on your Mac.
- Reading the Keychain means trusting this code with your Claude Code sign-in. It's short; read `Sources/ClaudeUsageMeter/Credentials.swift` and `UsageClient.swift` before you install.

## Troubleshooting

- **"sign-in token has expired" / 401**: use Claude Code once, then Refresh.
- **403**: run `/login` in Claude Code with your Claude account.
- **429**: Anthropic asked for fewer requests; the app pauses for 10 minutes.
- **Bars with `–` and no numbers**: open the dropdown to read the error, and run `scripts/check-usage.sh` to see the raw response.
- **`Permission denied` on a script**: run scripts with `bash scripts/<name>.sh`, or `chmod +x scripts/*.sh`.
- **Build errors**: please open an issue with the error output and your macOS and Swift versions.

## Project layout

- `Sources/ClaudeUsageMeter/`: the SwiftUI app
  - `App.swift` app entry and menu bar item
  - `MenuBarIcon.swift` the stacked-bar menu bar icon
  - `MenuContentView.swift` the dropdown
  - `UsageStore.swift` refresh loop
  - `UsageClient.swift` the usage endpoint
  - `Credentials.swift` Keychain read
  - `StatusLineCache.swift` backup source
- `Resources/Info.plist`: app bundle settings (menu bar only, no Dock icon)
- `scripts/`: build, install, uninstall, a data-source check, and the status line helper

## Credits and alternatives

The endpoint details come from these open-source projects, which are also good alternatives:

- [CodexBar](https://github.com/steipete/CodexBar): mature macOS menu bar app covering many providers, including Claude's session and weekly limits
- [claude-meter](https://github.com/aki77/claude-meter): Claude-only, Python, uses the same endpoint

## Contributing

Pull requests and issues are welcome. I review them when I have time, so it may take a while, and I may not merge every one.

## License

[MIT](LICENSE)
