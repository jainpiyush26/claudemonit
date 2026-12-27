# claudemonit

A macOS menu bar app that monitors Claude Code usage (tokens, cost and limits) from local Claude Code session logs.

## Stack
- Swift 6.4, Swift Package Manager
- SwiftUI menu bar app
- Swift Testing for tests, `swift format` for lint and format

## Toolchain
Xcode is required. With only the Command Line Tools (the state at project setup, 2026-12-27):
- `import Testing` fails with "no such module"
- SwiftUI macros such as `@State` fail to compile (missing `SwiftUIMacros` plugin)
- `swift build` fails with "Unknown error parsing property list"

After installing Xcode: `sudo xcode-select -s /Applications/Xcode.app/Contents/Developer`

## Commands
No `Package.swift` exists yet. Once it does:
- Build: `swift build`
- Run: `swift run`
- Test: `swift test`
- Lint: `swift format lint --strict -r Sources Tests`
- Format: `swift format --in-place -r Sources Tests`

## Data
- Claude Code session logs are under `~/.claude/projects/`.

## Conventions
- Add tests for log parsing and usage/cost calculation.
- Use synthetic log data in test fixtures.

## Do not
- Do not modify or delete anything under `~/.claude/`; read only.
- Do not commit real session logs, which contain private conversation content.
- Do not add third-party dependencies without asking.
