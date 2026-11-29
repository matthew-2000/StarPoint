# StarPoint

**Effortless during play. Insightful after play.**

StarPoint is a native, personal padel companion for iPhone and Apple Watch. The Watch records points independently during play; iPhone manages the player registry, match journal and performance analysis. Everything is stored locally. No account, backend, cloud synchronization or subscription is required.

## The product

The iPhone app has four main areas:

- **Home:** owner setup, personal results, recent form, streaks, recent matches and the next planned match.
- **Matches:** chronological searchable archive, period/player/partner/opponent/outcome/scoring filters, manual entry, preparation for Watch, review, corrections and confirmed deletion.
- **Players:** stable identities, owner selection, names/nickname, initials avatar, preferred playing side, notes, search, editing and archival. Profiles connect performance and source matches.
- **Statistics:** player summaries, monthly activity, comparisons, partners and opponents, local player standings, pair performance and pair head-to-head review. Filters include period, partner, opponent, scoring mode, source and detail level.

Match entry supports a quick explicit outcome, per-set results, interrupted games and planned configurations. Unknown participants can remain guests and be associated with player profiles later. The actual side and historical name belong to each match participant; changing a player profile does not rewrite previous matches. Profiles with matching names remain distinct.

Point histories captured on Watch support result review, score progression and decisive-point context. Metadata and player associations can be corrected independently. Replacing an event-recorded result manually requires explicit conversion and removes the incompatible point timeline.

The interface uses ink/teal, lime accents, strong score typography and restrained court geometry, with native navigation, light/dark appearance and English/Italian copy. Controls expose accessibility labels and use text/symbols alongside outcome colors.

## Apple Watch

The Watch works without a reachable iPhone:

1. Start a quick match using locally saved defaults, choose players/rules locally, or start an iPhone-prepared match.
2. Tap either large team button to add a point.
3. Undo a mistake, including the final winning point.
4. End and save the match; an early stop is marked interrupted with no inferred winner.
5. Review the saved result and pending-transfer status.

Each accepted point is saved before the displayed state advances. The active match restores after app termination. Reset and end actions require confirmation. Preparing another match never replaces active scoring. Scored matches remain stored on Watch while awaiting a durable iPhone receipt.

## Scoring and formats

The three established game modes are preserved:

- **Advantage:** after deuce, win two consecutive points; further deuces are unlimited.
- **Golden Point:** the next point at 40–40 wins the game.
- **Star Point:** first advantage, return to deuce if lost, second advantage, and if lost again a deciding Star Point.

The shared engine resolves games, sets, tie-breaks with a two-point margin, and match victory. Rules describe games per set, sets to win, tie-break threshold and target. The UI offers four- or six-game sets and one to three sets to win. Ordinary defaults are six games, a tie-break at 6–6 to seven points, and two sets to win.

A manual nonstandard result can be explicitly identified. Interrupted, planned and cancelled matches never acquire an automatic winner. Super tie-break match formats and service rotation are not implemented.

## Data and architecture

- `Shared/Domain`: players, participant snapshots, match rules, point events, match lifecycle, legacy-compatible records, score engine and validation.
- `Shared/Analytics`: deterministic aggregations and reconstructed score timelines, independent of SwiftUI.
- `Shared/Sync`: WatchConnectivity transport and persistent transfer queue.
- `Shared/Design`: shared bilingual copy boundary.
- `StarPoint`: observable library model, visual components and focused iPhone feature views.
- `StarPoint Watch App`: scoring, local setup and saved-result views.
- `StarPointTests`: scoring, lifecycle, migration, integrity, analytics and transfer tests.

The active `Match` has a stable UUID, rule and participant snapshots and point events. New event histories are authoritative: loading reconstructs the score and undo cache, and validates ordering/context. Historical `CompletedMatch` records also represent planned, interrupted and cancelled entries. They carry provenance and granularity so an outcome-only entry does not pretend to contain points or complete game totals.

## Persistence, migration and recovery

Persistence remains Codable JSON under the app's Application Support/StarPoint directory. There is no SwiftData or Core Data dependency.

- Schema-versioned envelopes and atomic file replacements.
- Migration from existing bare JSON files and legacy UserDefaults.
- Recovery copies of original migrated/corrupt data; unreadable data is not silently destroyed.
- Unknown future schemas are protected against overwrite.
- Stable IDs, explicit checked writes and deletion tombstones.
- Local JSON backup export/import from Settings. Imports validate before applying and retain a pre-import recovery copy. A journal completes interrupted imports after restart.

Old summaries keep their recorded names and score aggregates without manufacturing player profiles, point events, duration or a winner. Associate legacy participants with profiles to make available data contribute to individual analysis. Legacy current-game aggregates are not misrepresented as complete match game totals.

Recovery copies remain in the local `Recovery` directory; the app does not currently offer a browser for individual recovery files. Backup files are not encrypted by the app and should be stored in a location chosen by the user.

## Synchronization responsibilities

The iPhone owns the roster, defaults, prepared matches and consolidated archive corrections. Watch owns its active match.

Settings, player registry and the latest prepared configuration use versioned application context, with immediate messages as an optimization. Completed results use a persistent outbox, background user-info transfers and explicit acknowledgements. Receipt is acknowledged only after local persistence succeeds or a durable deletion tombstone confirms the result should stay deleted.

Repeated deliveries are idempotent. An existing planned match is upgraded with the Watch result using the same UUID; retransmissions cannot overwrite a corrected final result. Watch keeps archived records after acknowledgement, and reconciles unacknowledged records after restart. Deleting a prepared match also revokes its future configuration without disturbing active play.

The paired simulators were verified transferring the player registry and a saved Watch match to iPhone, followed by a durable acknowledgement and an empty Watch outbox. Background execution and long disconnections still require physical-device verification.

## Analytics and missing data

All statistics derive from stored records and recalculate after corrections or deletion. No independent accumulating counters or production sample data are used.

The shared engine calculates:

- Played/completed/interrupted counts, explicit wins/losses/draws and win rate.
- Set/game/point totals, differences through totals, percentages and separate coverage counts.
- Recent form, current/best win runs, best loss/point runs.
- Known total/average/minimum/maximum duration.
- First-set results, wins after losing the first completed set, straight-set wins and known tie-break results.
- Deciding-point results when captured in an event history.
- Monthly activity, partner/opponent summaries, exact pair head-to-head and local standings.

The interface presents the principal metrics and their source matches; not every engine metric has a separate visualization. Win rate uses completed records with known outcomes, including explicit draws in its denominator. Missing denominators display as unavailable. Interrupted matches contribute recorded activity and scores but no win/loss. Rankings order by wins and then win rate and show sample sizes; they are descriptive local results, not a skill rating.

Serving, holds, breaks, break points, shots and fitness statistics are unavailable because those inputs are not recorded. No metrics infer them from point winners.

## Build and tests

Open `StarPoint.xcodeproj`. Existing schemes, bundle identifiers, signing settings and deployment targets (iOS/watchOS 26) are retained.

```sh
xcodebuild build -project StarPoint.xcodeproj -scheme StarPoint \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro,OS=26.2' CODE_SIGNING_ALLOWED=NO

xcodebuild build -project StarPoint.xcodeproj -scheme 'StarPoint Watch App' \
  -destination 'platform=watchOS Simulator,name=Apple Watch SE 3 (40mm),OS=26.2' CODE_SIGNING_ALLOWED=NO

xcodebuild test -project StarPoint.xcodeproj -scheme StarPointTests \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro,OS=26.2' CODE_SIGNING_ALLOWED=NO
```

Use destinations installed on your machine. The shared test target runs without an app host. Test coverage includes established scoring modes, configured formats, tie-break/final-point undo and replay, failed saves/cleanup, legacy migration, corrupt/future data, backup integrity, tombstones, planned-result upgrades, restart/retry/ACK behavior, missing-data denominators, filters, pair identities and timeline boundaries.

No release, publication or remote push is part of this change. HealthKit, widgets, complications, Live Activities, social features and remote infrastructure remain outside the product scope.

## Verification of this evolution

All **107 tests pass with zero failures**, including the original 46 tests and new scoring, lifecycle, storage, analytics and sync coverage. Both simulator schemes build with signing disabled. Dedicated iPhone 17 Pro and Apple Watch SE 3 (40 mm) simulators were used without inserting sample records into existing user data.

Verified interactively: owner creation, outcome-only manual match entry, dashboard/statistics updates with honest missing-data coverage, archive/detail navigation, iPhone light/dark appearance, larger accessibility text, Watch scoring/undo, force-termination and resume, local early-end saving, and roster/result transfer with receipt acknowledgement. Compact Watch labels and undo layout were corrected after visual inspection.

Full VoiceOver navigation, haptic perception, extended hardware/background/disconnection behavior and a broader matrix of physical screen sizes have not been verified. The project contains domain and persistence tests; there is no separate XCUITest target. Tests do not establish performance claims or complete accessibility certification.
