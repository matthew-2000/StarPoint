# StarPoint

StarPoint is a minimal padel scorekeeper designed primarily for Apple Watch.

The Apple Watch app is the main experience: start or resume a match, tap the team that won the point, undo mistakes, and keep playing. The iPhone app is a small companion for local settings and match review.

## MVP Scope

- Watch-first scoring experience
- Local-only active match persistence
- Local completed match history
- Pre-match player setup on iPhone
- Team names and default scoring mode settings
- Lightweight WatchConnectivity sync
- No backend, login, cloud sync, subscriptions, analytics, HealthKit, widgets, or complications

## Scoring Modes

Star Point is the default scoring mode.

- Advantage: at 40-40, a team must win two consecutive points to win the game. If the advantaged team loses the next point, the game returns to deuce. This can repeat indefinitely.
- Golden Point: at 40-40, the next point wins the game immediately.
- Star Point: at 40-40, play first advantage. If that advantage is lost, return to deuce and play second advantage. If second advantage is lost, enter Star Point, where the next point wins the game.

Display labels are:

- `Star Point`
- `Advantage`
- `Golden Point`
- `Deuce`
- `Advantage <team>`
- `Second Advantage <team>`

The public `ScoringMode` cases are `starPoint`, `advantage`, and `goldenPoint`.

## Apple Watch

The Watch app works independently during active scoring.

- Start a quick match with saved local settings
- Resume the active match after app restart
- Score Team A or Team B with large tap targets
- See points, games, sets, and current game status
- Undo the last point
- Reset score with confirmation
- End and save scored matches with confirmation
- Keep active match state local to the Watch
- Receive optional iPhone settings over lightweight WatchConnectivity

Small Watch layouts are tuned for compact screens such as Apple Watch SE 40mm.

## iPhone Companion

The iPhone app is optional and secondary.

- Home shows current or last match and a New Match action
- New Match supports player names for two players on Team A and two players on Team B
- Empty player names are allowed and fall back to Team A / Team B
- Player names are trimmed before saving
- New Match supports Star Point, Advantage, and Golden Point selection
- History lists locally completed matches
- Match Detail shows teams, players, final score, scoring mode, and date
- Settings stores default player setup and scoring mode
- Destructive actions require confirmation

The Watch still supports quick matches with Team A / Team B and does not require iPhone setup.

## Persistence

Persistence is local only.

- Active match is stored locally and restored after restart
- Completed matches are saved locally when ended with score history
- Match settings store player names and default scoring mode
- Storage uses Codable JSON files under Application Support
- Legacy UserDefaults data is migrated when present
- Missing or corrupted stored data is removed or ignored instead of crashing
- No SwiftData, CloudKit, backend, login, analytics, or sync service is used

## Sync

WatchConnectivity stays lightweight.

- iPhone can send default player setup and scoring mode to Watch
- Watch stores received settings locally for future quick matches
- Watch can send completed match summaries back to iPhone
- The Watch remains the local source of truth while scoring

## Project Structure

- `Shared/Domain`: scoring, match state, display formatting, local persistence abstractions
- `Shared/Sync`: lightweight WatchConnectivity transport
- `StarPoint Watch App`: Apple Watch scoring UI
- `StarPoint`: iPhone companion UI
- `StarPointTests`: domain and persistence tests

## Build

Open `StarPoint.xcodeproj` in Xcode and use these schemes:

- `StarPoint`
- `StarPoint Watch App`
- `StarPointTests`

Command-line examples:

```sh
xcodebuild build -project StarPoint.xcodeproj -scheme StarPoint -destination 'platform=iOS Simulator,name=iPhone 17,OS=26.2'
xcodebuild build -project StarPoint.xcodeproj -scheme 'StarPoint Watch App' -destination 'platform=watchOS Simulator,name=Apple Watch Series 11 (42mm),OS=26.2'
xcodebuild test -project StarPoint.xcodeproj -scheme StarPointTests -destination 'platform=iOS Simulator,name=iPhone 17,OS=26.2'
```

Use destinations available on your machine if these simulator names or OS versions are not installed.

## Test Coverage

Current tests focus on domain and persistence behavior:

- Star Point, Advantage, and Golden Point game resolution
- Star Point differs from Golden Point at 40-40
- Advantage can continue beyond two deuces
- Undo, reset, game, and set behavior
- Player name normalization and fallback names
- Active match restore and clear
- Completed match saving and duplicate protection
- Settings persistence and legacy migration
- Corrupted active match, completed match, and settings recovery

## Product Principles

- Fast scoring during a real match
- Large watchOS tap targets
- Minimal text
- Clear points, games, and sets
- Easy undo
- Protected reset/end actions
- Business logic outside SwiftUI
