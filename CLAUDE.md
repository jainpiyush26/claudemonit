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
- Test: `swift test`
- Lint: `swift format lint --strict -r Sources Tests`
- Format: `swift format --in-place -r Sources Tests`

## Layout
- `Sources/claudemonit/`: menu bar app and mascot drawing
- `Sources/ClaudemonitCore/`: usage logic, no UI
- `Tests/ClaudemonitCoreTests/`: tests for the core

## Data
- Claude Code session logs are under `~/.claude/projects/`.

## Conventions
- Add tests for log parsing and usage/cost calculation.
- Use synthetic log data in test fixtures.

## Do not
- Do not modify or delete anything under `~/.claude/`; read only.
- Do not commit real session logs, which contain private conversation content.
- Do not add third-party dependencies without asking.
