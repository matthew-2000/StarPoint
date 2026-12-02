# StarPoint

StarPoint is a personal, offline padel companion for iPhone and Apple Watch.
**Effortless during play. Insightful after play.**

## Product and platforms

Apple Watch owns active scoring and must work without iPhone. iPhone manages the local player roster, owner identity, match archive, preparation, corrections and analytics. Preserve the name StarPoint and the Star Point, Advantage and Golden Point modes.

The iOS product has four main areas: Home, Matches, Players and Statistics. Support quick outcomes, manual set results and Watch point histories. Missing information remains missing. Interrupted matches have no inferred winner. Planned and cancelled matches do not count as played results.

Players have stable UUIDs independent of names. Never merge profiles based on names. Archive players without damaging historical matches. Match participants contain identity references plus historical name and playing-side snapshots; subsequent roster edits must not rewrite history.

## Architecture

Use native SwiftUI with small views and explicit state ownership. Shared domain, scoring, statistics and validation remain independent of SwiftUI. Persistence and WatchConnectivity transport remain separate from domain and presentation. Avoid dependencies or speculative frameworks.

Keep authoritative point events for new scored matches; snapshots are derived and support legacy recovery. Undo, replay, game/set boundaries, tie-breaks and match completion must agree. Preserve the tested Star Point sequence: two failed advantages, then next point wins. Distinguish manual outcomes from results derived from rules. Manual score replacement explicitly removes incompatible point history.

Derive analytics from stored matches using stable participant IDs. Show sample sizes and metric coverage; percentages require explicit denominators. Never infer serving, break points, missing games or missing points. Statistics must recalculate after edits and deletions. Do not seed production with demonstration data.

## Local persistence and synchronization

Use the existing Codable JSON files in Application Support, with safe atomic writes, schema versions, validation and migration from legacy JSON/UserDefaults. Keep recoverable originals on decoding or migration failure. Surface storage errors. Save completed results durably before clearing the active match. Preserve existing history without manufacturing player identities or missing detail.

Use WatchConnectivity for roster, settings, prepared matches and completed results. iPhone owns consolidated archive corrections; Watch owns live scoring. Receiving configuration must never replace an active match. Persist pending transfers, acknowledge only durable saves, retry after reconnection, deduplicate by UUID and retain deletion tombstones to prevent resurrection. Sending does not mean receiving.

## Design and accessibility

Use a coherent sporting identity: ink/teal surfaces, lime accents, strong numeric hierarchy and restrained court geometry. Take colours, scoreboard fonts, radii and surfaces from `Shared/Design/Theme.swift`; do not hard-code new colours in views. Adapt to light/dark appearances and platform conventions. Watch needs large point targets, immediate readable scores, reachable undo, protected destructive actions and useful haptics. Preserve compact-watch layouts and suppress redundant scoring-mode pills during ordinary play.

Support Dynamic Type, VoiceOver, Reduce Motion and adequate contrast. Wins and losses require text or symbols as well as color. New and changed UI supports Italian and English consistently. Empty and error states must be useful; no placeholder screens, simulated statistics or inactive buttons.

## Scope boundaries

No accounts, authentication, remote backend/database, cloud sync, public sharing, social features, online multiplayer, clubs/tournaments, subscriptions or monetization. HealthKit is limited to the Watch workout session that keeps StarPoint in the foreground during an active match (tennis activity type, heart rate and active energy); it never gates scoring and its data does not enter the archive. The iPhone widget and Live Activity and the Watch quick-match complication are display and launch surfaces only: Watch live scores reach them as best-effort, display-only snapshots that never enter the archive. Match result images are shared only through the system share sheet at the user's request. Local player comparisons, rankings, history and analytics are in scope.

## Development and verification

Read README and actual code before changes. Preserve user modifications; do not reset the repository. Keep bundle identifiers, signing, entitlements and deployment targets unchanged unless technically necessary. Never publish, release or push without explicit authorization.

Coordinate independent agent work with explicit contracts and file ownership; the lead integrates and verifies all contributions. Build both platforms and extend meaningful scoring, migration, integrity, analytics and sync tests. Use available simulators for functional and visual checks; state precisely which hardware checks remain unverified.

Keep AGENTS.md operational and README.md faithful to implemented behavior. Do not add redundant planning documents. Deliver coherent compiling increments and report incomplete requirements honestly.

## Historical import and competitive estimates

Keep personal import files outside tracked sources, resources and permanent fixtures. Source aliases and names are proposals, never global player identities; map explicitly to existing UUIDs. Portable exports retain UUIDs, unused and archived players. Reimports keep archive corrections and deletion/source fingerprints. Preview anomalies; preserve raw source scores and provenance independently of later local corrections. Booking intervals never supply actual duration, scoring mode or court side. Unconfirmed years and unresolved overlaps cannot train historical forecasts.

`CompetitiveEngine` is the single rating/prediction/balancing boundary. Rebuild its report after library mutations. Preserve one Bernoulli observation per completed, decisive, fully identified doubles match. Sets/games are descriptive, not additional independent evidence. Maintain full posterior covariance and expose sample sizes and approximate intervals. Player/pair decomposition depends on explicit priors; do not present chemistry as causal or statistically established when its interval includes zero. Temporal estimates use prefixes, and imported unknown end times require prior-day training. Synthetic tests must cover identity preservation, deduplication, nonstandard scores and predictive leakage.

Keep interface copy task-focused: one heading per section, explicit match counts, visible picker labels, and progressive disclosure for model diagnostics. Preserve uncertainty and provenance while avoiding repeated explanatory blocks. The match balancer must prevent repeated participants, reset the selected pairing when the group changes, and keep planned-match creation reachable with Dynamic Type.
