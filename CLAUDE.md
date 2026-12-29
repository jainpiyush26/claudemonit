# claudemonit

A macOS menu bar app that monitors Claude Code usage (tokens, cost and limits) from local Claude Code session logs.

## Stack
- Swift 6.4, Swift Package Manager
- SwiftUI menu bar app
- Swift Testing for tests, `swift format` for lint and format

## Toolchain
Full Xcode is required, with its license accepted (`sudo xcodebuild -license`). Command Line Tools alone cannot run the tests.

## Commands
- Build: `swift build`
- Run: `swift run`
- Install as an app: `scripts/install.sh`
- Test: `swift test`
- Lint: `swift format lint --strict -r Sources Tests`
- Format: `swift format --in-place -r Sources Tests`

## Layout
- `Sources/claudemonit/`: menu bar app and mascot drawing
- `Sources/ClaudemonitCore/`: usage logic, no UI
- `scripts/`: app installer and status line hook
- `Tests/ClaudemonitCoreTests/`: tests for the core

## Data
- Claude Code session logs are under `~/.claude/projects/`: tokens, and limits from `/usage` runs.
- `scripts/statusline.sh` is the status line hook. It saves `session.json` and `limits.json` to `~/Library/Application Support/claudemonit/`. Its installed copy lives there too, so copy it again after changing it.
- The Claude desktop app keeps Code session details in `claude-code-sessions/` and limit readings in `plan-usage-history.json`, under `~/Library/Application Support/Claude/`. The formats are undocumented; read only.
- An optional SSH machine is mirrored with `rsync` into `claudemonit/remote/` (`Remote.swift`); read only on that machine.
- Model prices are hardcoded in `Sources/ClaudemonitCore/Pricing.swift`; take updates from the official pricing page.

## Conventions
- Add tests for log parsing and usage/cost calculation.
- Use synthetic log data in test fixtures.

## Do not
- Do not modify or delete anything under `~/.claude/`; read only. The one approved exception is the `statusLine` entry in `~/.claude/settings.json`.
- Do not commit real session logs, which contain private conversation content.
- Do not add third-party dependencies without asking.
