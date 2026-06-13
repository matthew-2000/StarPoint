# StarPoint

StarPoint is a minimal padel scorekeeper designed primarily for Apple Watch.

The Apple Watch app is the main experience: start or resume a match, tap the team that won the point, undo mistakes, and keep playing. The iPhone app is a small companion for local settings and match review.

## MVP Scope

- Watch-first scoring experience
- Local-only active match persistence
- Local completed match history
- Team names and scoring mode settings
- Lightweight WatchConnectivity sync
- No backend, login, cloud sync, subscriptions, analytics, HealthKit, widgets, or complications

## Scoring Modes

- Star Point, default
- Advantage
- Golden Point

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
xcodebuild build -project StarPoint.xcodeproj -scheme 'StarPoint Watch App' -destination 'platform=watchOS Simulator,name=Apple Watch Series 11 (46mm),OS=26.2'
xcodebuild test -project StarPoint.xcodeproj -scheme StarPointTests -destination 'platform=iOS Simulator,name=iPhone 17,OS=26.2'
```

Use destinations available on your machine if these simulator names or OS versions are not installed.

## Product Principles

- Fast scoring during a real match
- Large watchOS tap targets
- Minimal text
- Clear points, games, and sets
- Easy undo
- Protected reset/end actions
- Business logic outside SwiftUI

