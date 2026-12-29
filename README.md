# claudemonit

A macOS menu bar app that shows your Claude Code usage: tokens, estimated cost and plan limits.

It works from files on your Mac and has no third-party dependencies. It makes no network requests unless you set up [another machine to read over SSH](#another-machine-over-ssh).

<p>
  <img src="docs/images/usage.png" width="300" alt="Usage tab: plan limits, then tokens for today">
  <img src="docs/images/cost.png" width="300" alt="Cost and session tab: estimated cost and the latest session">
</p>

The floating window, which stays above other apps:

<img src="docs/images/floating.png" width="244" alt="Floating window with the plan limits">

The screenshots use made-up data.

## What you need

- macOS 14 or later
- [Claude Code](https://claude.com/claude-code), used at least once on this Mac

## Install

You need full Xcode (the Command Line Tools alone cannot run the tests). Open Xcode once, or accept its license with `sudo xcodebuild -license`.

```sh
git clone https://github.com/jainpiyush26/claudemonit.git
cd claudemonit
scripts/install.sh
```

The script:

1. builds the app and installs it to `~/Applications/claudemonit.app` (use `APP_DIR=/Applications scripts/install.sh` to install it elsewhere)
2. copies the status line hook to `~/Library/Application Support/claudemonit/`
3. adds a `statusLine` entry to `~/.claude/settings.json`, after backing the file up. If you already have a status line, it is left alone and the script tells you what to do
4. opens the app

The app is ad-hoc signed, which is enough to run on the Mac that built it.

Keep the cloned folder if you want to use **Advanced options → Rebuild & relaunch**, which rebuilds from it. To update, run `git pull` and then `scripts/install.sh`.

## Using it

Click the icon in the menu bar.

- **Usage:** plan limits, and tokens by app (terminal or desktop), model and project
- **Cost & session:** estimated cost and the latest session
- **Show limits on screen:** a floating window with the plan limits
- **Start at login**
- **Advanced options:** font, transparency and rebuild

Limits and session details appear after your next message in Claude Code. Plan limits are only reported for Claude subscriptions.

Costs are estimates at API list prices, not your subscription bill. The prices are built into the app, so they can go out of date.

### Claude desktop

Sessions from the desktop app's **Code** tab are counted along with terminal ones, and its plan limit readings are used when they are newer. Regular chats and their tokens are not shown. This relies on the desktop app's internal files, so an update to it could break these features.

### Another machine over SSH

If Claude Code runs on a server you SSH to, open **Advanced options**, enter `user@host` (or a host from `~/.ssh/config`) and click **Save**. Its usage is added to this Mac's, with a **By machine** breakdown.

- `ssh user@host` must get in without asking for anything, and both machines need `rsync`.
- **Claude folder** is `.claude` in the server's home folder. Change it only if Claude Code keeps its data elsewhere there.
- Every 30 seconds the app copies what changed to `~/Library/Application Support/claudemonit/remote/`. The copy includes your conversations, and is deleted when you clear or change the host. Nothing is written on the server.

For live limits and session details from the server, set up the status line hook there too. Run this on your Mac, from the cloned folder:

```sh
ssh user@host 'd="$HOME/Library/Application Support/claudemonit"; mkdir -p "$d" && cat >"$d/statusline.sh" && chmod 755 "$d/statusline.sh"' < scripts/statusline.sh
```

Then add this to `~/.claude/settings.json` on the server:

```json
"statusLine": {
  "type": "command",
  "command": "\"$HOME/Library/Application Support/claudemonit/statusline.sh\""
}
```

### Your own mascot

To replace the built-in owl, save a PNG with a transparent background as `~/Library/Application Support/claudemonit/mascot.png`, then reopen the app. Run the installer again to update the app icon too.

## Privacy

The app reads the session logs under `~/.claude/projects/`, the hook's files, and the Claude desktop app's session details (including titles) and plan limit history under `~/Library/Application Support/Claude/`. It only reads them. The hook saves the session information Claude Code gives it (including the project folder path) to `~/Library/Application Support/claudemonit/`. Nothing is sent from your Mac. With another machine set up, the app connects to it over SSH to copy its logs and hook files here.

## Uninstall

1. Turn off **Start at login**, then quit the app.
2. Delete `claudemonit.app` and `~/Library/Application Support/claudemonit/`.
3. Remove the `statusLine` entry from `~/.claude/settings.json`.

## Development

```sh
swift build
swift test
swift format lint --strict -r Sources Tests
```

## License

[MIT](LICENSE)
