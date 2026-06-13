# StarPoint

StarPoint is a minimal padel scorekeeper designed primarily for Apple Watch.

The goal is simple: while playing padel, the user should be able to record points quickly from the wrist, without touching the iPhone and without being distracted.

The app must feel fast, clear, and reliable during a real match.

## Product Vision

StarPoint is not a statistics-heavy sports app.

It is a lightweight match companion for casual padel games:

- Open the app
- Start or resume a match
- Tap the team that won the point
- See points, games, and sets update automatically
- Undo mistakes quickly
- Finish the match
- Optionally review the result later on iPhone

No backend.
No login.
No social features.
No subscriptions in the MVP.
No advanced analytics in the MVP.

## Platform Strategy

The app is Watch-first.

The Apple Watch app is the main experience and must work independently during a match.

The iPhone app is optional and secondary. It can be used for:

- Match setup
- Team names
- Scoring preferences
- Match history
- Reviewing completed matches

The Apple Watch app must not depend on the iPhone during an active match.

## MVP Scope

The first usable version must include:

### Apple Watch

- Start a new match
- Resume an active match
- Add point for Team A
- Add point for Team B
- Undo last action
- Show current points
- Show current games
- Show current sets
- Show match status clearly
- Reset or end match
- Save the active match locally

### iPhone

The iPhone app can be very simple in the first version.

It should eventually support:

- Editing team names
- Choosing scoring mode
- Viewing match history
- Reviewing completed matches

However, the first development milestone should focus on the Apple Watch experience.

## Scoring

The default scoring mode is Star Point.

The app should support these scoring modes:

- Star Point
- Advantage
- Golden Point

## Core User Experience

The match screen must be optimized for use during a real padel game.

Important principles:

- Very large tap targets
- Minimal text
- High readability
- No complex navigation during a match
- Undo must be easy to reach
- The current score must be immediately understandable
- The app must tolerate accidental taps
- The user should never lose the current match state accidentally

The main Watch screen should prioritize:

1. Team A point button
2. Team B point button
3. Current score
4. Games and sets
5. Undo
6. End/reset match

## Architecture

Keep business logic independent from SwiftUI.

The domain layer should be usable by both the Watch app and the iPhone app.

## Persistence

The active match is saved locally.

Current implementation uses Codable + UserDefaults for:

- The active match
- Completed matches after the user ends a match with score history
- Local match settings: team names and scoring mode

Keep persistence simple and local until there is a clear product reason to change it.

Do not add SwiftData, CloudKit, backend storage, or cloud sync in the MVP unless explicitly requested for a later sprint.

## Sync

Basic WatchConnectivity sync exists and must stay lightweight.

Current sync scope:

- iPhone sends local team names and scoring mode to Apple Watch when connectivity is available
- Apple Watch saves received settings locally and uses them for future new matches
- Apple Watch can send completed match summaries back to iPhone

The Watch app must still work alone. The iPhone must not be required during an active match and must not become the required source of truth for active scoring.

Keep clear separation between:

- Local Watch active match state
- Local iPhone settings and history
- WatchConnectivity transport

Do not add CloudKit, backend sync, or cloud storage in the MVP.

## Development Priorities

Build in small increments.

Current status:

- Domain model and score engine exist
- Minimal Watch match screen exists
- Local active match persistence exists
- Basic match lifecycle exists: start, resume, reset, end
- Basic iPhone companion exists
- Local iPhone settings exist for team names and scoring mode
- Local completed match history exists
- Basic Watch/iPhone sync exists for settings and completed match summaries

Recommended next order:

1. Polish
2. Improve match history review
3. Add advanced rules only if needed

Do not build advanced features before the core match flow works well.

## Non-Goals for MVP

Do not implement these in the MVP:

- User accounts
- Backend
- Online multiplayer
- Club management
- Player rankings
- Advanced stats
- Shot tracking
- HealthKit
- Live Activities
- Widgets
- Apple Watch complications
- Monetization
- Cloud sync
- Social sharing

## Coding Style

Use SwiftUI.

Prefer simple, readable code.

Keep views small.

Keep scoring and match state logic out of the views.

Use clear models and enums.

Add tests for important domain behavior.

Every meaningful change should build successfully.
