# StarPoint

**Effortless during play. Insightful after play.**

StarPoint is a native, personal padel companion for iPhone and Apple Watch. The Watch records points independently during play; iPhone manages the player registry, match journal and performance analysis. Everything is stored locally. No account, backend, cloud synchronization or subscription is required.

## The product

The iPhone app has four main areas:

- **Home:** owner setup, personal results, recent form, recent played matches, the next planned match and access to competitive estimates and balancing.
- **Matches:** chronological searchable archive, period/player/partner/opponent/outcome/scoring filters, manual entry, preparation for Watch, review, corrections and confirmed deletion.
- **Players:** stable identities, owner selection, names/nickname, initials avatar, preferred playing side, notes, search, editing and archival. Profiles lead with recorded results and link to filtered analysis, internal rating uncertainty, sequential evidence charts and source matches. An empty Statistics tab leads directly to profile creation instead of presenting empty selectors. The directory shows activity counts rather than isolated rating numbers.
- **Statistics:** three task paths: **Results**, **Estimates** and **Prepare**. Results starts with a selected player, win fraction, explicit outcome denominator and recent matches; dedicated destinations cover monthly evidence, partners, opponents, score coverage and player/pair comparisons. Period, partner, opponent, scoring mode, source and detail filters apply to observed results only, remain visible and can be cleared. Estimates and preparation explicitly use the whole eligible archive.

Match entry supports a quick explicit outcome, per-set results, interrupted games and planned configurations. Unknown participants can remain guests and be associated with player profiles later. The actual side and historical name belong to each match participant; changing a player profile does not rewrite previous matches. Profiles with matching names remain distinct.

Point histories captured on Watch support result review, score progression and decisive-point context. Metadata and player associations can be corrected independently. Replacing an event-recorded result manually requires explicit conversion and removes the incompatible point timeline.

The interface follows a "night court" identity: ink/teal night panels with faint court markings, lime for Team A, wins and primary actions, coral for Team B and losses, and wide scoreboard numerals. Night panels stay dark in both appearances while page surfaces adapt to light/dark; navigation stays native and copy is English/Italian. Statistics show win rates with explicit denominators, win/loss split bars, monthly win/loss charts and rating intervals on a shared scale. Controls expose accessibility labels and use text/symbols alongside outcome colors.

## Apple Watch

The Watch works without a reachable iPhone:

1. Start a quick match using locally saved defaults, choose players/rules locally, or start an iPhone-prepared match.
2. Tap either large team button to add a point. A second point tap within 0.4 s is ignored as an accidental double touch.
3. Undo a mistake, including the final winning point. Undo has its own haptic, distinct from a point.
4. End and save the match; an early stop is marked interrupted with no inferred winner. Once the winning point is scored, the scoreboard points at the winning side and the actions button becomes a direct "Save" (still confirmed). A finished match's duration ends on its winning point, not when it is saved.
5. Review the saved result and pending-transfer status.

Each accepted point is saved before the displayed state advances. The active match restores after app termination and reopens straight on the scoreboard. In Always On (wrist down) the point buttons become team-coloured outlines instead of bright fills. On 40 mm, when a status line is shown, the action row gives up a few points so it stays on screen. Reset and end actions require confirmation. Preparing another match never replaces active scoring. Scored matches remain stored on Watch while awaiting a durable iPhone receipt.

## Widgets, Live Activity and sharing

- **Watch workout:** with "Record workout" on (default), starting a match also starts a HealthKit tennis workout, so watchOS keeps StarPoint in the foreground on wrist raise and Fitness records heart rate and active energy. Saving or clearing the match ends and saves the workout; an interrupted app reattaches to the running workout. Denied permission or unavailable HealthKit never blocks scoring. Only one workout runs at a time, so the separate Workout app is no longer needed.
- **Watch complication:** the "Quick match" complication (circular, corner, rectangular, inline) opens StarPoint and starts a quick match with the saved players and rules. It never replaces a match already being scored.
- **iPhone widget and Live Activity:** while the Watch scores, every change is sent to iPhone as a display-only `LiveMatchSnapshot` (immediate message when reachable, latest application context otherwise). iPhone stores it in the App Group `group.com.matthew.StarPoint` for the "Match in progress" widget (home and lock screen) and shows a Live Activity with points, games, completed sets and Dynamic Island. iOS only lets the app start a Live Activity while it is in the foreground, so it starts when iPhone receives a live score while open or the next time StarPoint is opened during the match; afterwards it updates in the background while the Watch is in range. Snapshots older than three hours are not presented as current. The archive still changes only through the durable completed-result transfer.
- **Head to head:** Statistics › Explore and player profiles compare two players by stable ID: direct record, set/game totals with coverage, latest five meetings and results as partners.
- **Share result:** a completed or interrupted match can be shared as a 4:5 night-court scoreboard image through the share sheet. Planned and cancelled entries are not shareable.

## Scoring and formats

The three established game modes are preserved:

- **Advantage:** after deuce, win two consecutive points; further deuces are unlimited.
- **Golden Point:** the next point at 40–40 wins the game.
- **Star Point:** first advantage, return to deuce if lost, second advantage, and if lost again a deciding Star Point.

The shared engine resolves games, sets, tie-breaks with a two-point margin, and match victory. Rules describe games per set, sets to win, tie-break threshold and target. The UI offers four- or six-game sets and one to three sets to win. Ordinary defaults are six games, a tie-break at 6–6 to seven points, and two sets to win.

A manual nonstandard result can be explicitly identified. Interrupted, planned and cancelled matches never acquire an automatic winner. Super tie-break match formats and service rotation are not implemented.

## Data and architecture

- `Shared/Domain`: players, participant snapshots, match rules, point events, match lifecycle, legacy-compatible records, score engine and validation.
- `Shared/Analytics`: deterministic aggregations, reconstructed score timelines and the centralized competitive model, independent of SwiftUI.
- `Shared/Import`: validated portable JSON/CSV and source-history codecs, independent of presentation.
- `Shared/Sync`: WatchConnectivity transport and persistent transfer queue.
- `Shared/Design`: shared bilingual copy boundary and `Theme`, the single source of colours, scoreboard type, radii, spacing and night-court surfaces for iPhone and Watch.
- `StarPoint`: observable library model, visual components and focused iPhone feature views.
- `StarPoint Watch App`: scoring, local setup and saved-result views.
- `StarPoint Widgets` / `StarPoint Watch Widgets`: WidgetKit extensions for the iPhone widget and Live Activity, and the Watch complication. They compile only the Shared files listed in the project's membership exceptions; `Config` holds their Info.plist and the App Group entitlements.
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

The interface presents the principal metrics and their source matches; not every engine metric has a separate visualization. Win rate uses completed records with known outcomes, including explicit draws in its denominator. Missing denominators display as unavailable. Interrupted matches contribute recorded activity and scores but no win/loss. Descriptive standings order by wins and then win rate and show sample sizes. The separate competitive view estimates skill using the model below.

Monthly comparisons exclude imported chronology awaiting confirmation, while overall observed totals retain those records. Corrections are deduplicated before chronology exclusion so an old confirmed version cannot reappear. Each month links to its source matches and displays wins over known outcomes. The chart shows activity volume; changes in opponents, partners and sample size prevent interpreting it alone as improvement.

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

## Local historical import and export

Open **Settings → Import & export history**. Select a local JSON or CSV file, review the original scores and warnings, and explicitly associate each proposed identity with a local player or create a distinct profile. Source names and short aliases never establish a shared global identity. A portable StarPoint file retains its stable UUIDs; existing profiles and archive corrections take priority. Owner identity follows the reviewed file marker. Unused and archived roster entries survive portable exports and imports.

Supported inputs are the version 1 `starpoint_legacy_import_proposal` JSON schema and version 1 `starpoint_history` portable JSON, plus StarPoint's UTF-8 CSV. CSV uses RFC 4180 quoting with columns `record_type,id,name,date,team_a,team_b,outcome,sets,payload_json`. Scalar columns aid inspection; `payload_json` is authoritative for lossless reimport. Editing only the scalar columns does not change the imported result. Arbitrary third-party CSV layouts need conversion to this documented format. Files larger than 20 MB and invalid schemas are rejected before mutation.

The merge uses the existing recovery copy and restart journal. UUIDs, source keys and canonical content fingerprints prevent repeat delivery; durable deletion keys prevent resurrection. Weak legacy summaries rely on their UUIDs because incomplete identities and fallback dates cannot prove that two records are the same match. Match/source UUIDs are preserved across repeat imports, while source player proposals require explicit mapping when adding new records. The archive's existing result always wins over an imported duplicate.

Source provenance includes original JSON, source key, image filenames, external level snapshots, displayed booking intervals, assumed timezone, review flags and year confirmation. External levels never enter internal ratings. Actual duration, points, playing side and scoring mode stay unavailable when absent. The mandatory legacy scoring field is a compatibility value only; imported unknown modes are labeled unknown and excluded from mode-specific filters. Reported nonstandard set scores and explicit source outcomes are preserved, including disagreements flagged for review. They contribute reported set/game totals without inferring tie-breaks or a standard best-of format.

In **Match review → Source & date verification**, inspect the original record and confirm an assumed year or a conflicting chronology only after checking the source and making necessary date corrections. Local corrections retain the original source record. Imported result scores remain protected in the editor until explicit manual conversion. Personal history is loaded through local persistence and is never included in distributed resources, production sample data or permanent test fixtures.

## Competitive methodology

The **Estimates** path in Statistics and the rating link on Home show local internal strength estimates with match counts and approximate 95% intervals. Estimates are explicitly separate from recorded win percentages, Playtomic levels and future win probabilities. Player and pair lists are ordered by estimate without claiming an established hierarchy. Player detail shows the evolution of evidence, not an asserted improvement in skill. Pair detail separates observed decisive results, strength expected from the individual players and the uncertain specific pair effect; source matches remain reachable. Comparison, interpretation and predictive checks are dedicated destinations. Historical prediction errors include a constant-50% baseline and sample sizes, with links to date review.

**Prepare → Choose players** compares all three partitions of four selected players. The four selectors remain visible, prevent repeated identities and reset the chosen formation when the group changes. The closest-to-50% option is identified; tapping another formation updates the court and probabilities together. Forecasts use all eligible history, display uncertainty and each player's evidence count. The planned-match action remains above the tab bar. It opens an editor with the selected participants; the entry becomes played activity only after a result is saved. Watch scoring remains autonomous.

The centralized native Swift engine fits a regularized Bayesian [Bradley–Terry model](https://doi.org/10.1093/biomet/39.3-4.324):

```text
logit P(A wins) = mean(theta in A) - mean(theta in B) + gamma(A) - gamma(B)
theta(player) ~ Normal(0, 1)
gamma(pair)   ~ Normal(0, 0.35²)
rating       = 1500 + (400 / ln(10)) × latent strength
```

A pair's expected rating uses its players' mean strength. Its pair rating adds the strongly regularized pair effect; chemistry is that residual effect, accompanied by its own interval. The full inverse posterior Hessian retains covariance between individual and pair parameters. Newton fitting and Laplace posterior approximation are deterministic. Predictions integrate the logistic function over uncertainty using numerical quadrature, with approximate 95% posterior intervals for latent win probability. Unseen pairs retain prior interaction uncertainty. The player prior standard deviation is about 174 rating points; pair effect SD is about 61. These are explicit conservative assumptions, not hyperparameters calibrated from the user's archive.

Every complete, decisive result with four distinct known participant UUIDs contributes exactly one Bernoulli observation. Interrupted, planned, cancelled, drawn, invalid and unidentified doubles results are excluded from the binary skill likelihood. Draws remain in descriptive statistics. Set and game totals are preserved descriptively; treating match, set and game wins as independent observations would double-count related evidence, while heterogeneous source formats and missing service information do not support a reliable generative game model.

The alternatives considered were pair-adapted Elo and [TrueSkill](https://proceedings.neurips.cc/paper/2006/file/f44ee263952e65b3610b8ba51229d1f9-Paper.pdf). Basic Elo would need additional uncertainty machinery and a chosen learning-rate schedule. TrueSkill supplies principled team uncertainty but adds expectation-propagation machinery and does not by itself identify a specific pair interaction. Regularized Bradley–Terry provides an interpretable convex likelihood, a small native implementation and full covariance for this local archive. The decomposition of individual ability and pair interaction is prior-dependent, even with many repeated partnerships. A chemistry interval including zero means insufficient evidence, and an interval excluding zero is conditional model evidence, not causality. Rankings with overlapping intervals do not establish a reliable hierarchy.

Current estimates use all eligible results in a stationary model. Temporal charts refit only confirmed prefixes; they show evolution of evidence rather than an assumed continuous skill drift. Historical predictions train only on earlier results available before the target start, holding simultaneous observations out together. Imported booking times are not actual end times, so any import in a historical comparison requires training on a strictly earlier source-calendar day. Assumed years and unresolved overlaps are excluded from temporal analysis while remaining available to the current stationary estimate. No future outcome smooths past ratings.

The prediction reliability destination reports prequential sample size, Brier score and log loss alongside the baseline; lower error is better. A constant 50% prediction has Brier 0.25 and log loss ln(2). Fitted expected wins remain an engine-level in-sample descriptive baseline, not predictive validation; they are not promoted as a main interface metric. Sparse, selected personal groups cannot demonstrate external calibration or a universal padel level; intervals are conditional on model, priors and stationary-skill assumptions. Provisional labels use sample size and interval width as presentation thresholds, never as extra evidence weights.

## Verification of this evolution

The interface review began on the existing app in an iPhone 17 Pro simulator (iOS 26.2), using a local copy of the existing simulator archive. Personal history and screenshot evidence remain outside tracked sources, resources and test fixtures. The original history simulator was left untouched. No release, publication or remote push is performed.

Both iPhone and Watch schemes build successfully with signing disabled. All **141 tests pass with zero failures, skipped tests or test-runtime warnings**, including new checks for confirmed monthly chronology, overlap review, corrected duplicate exclusion and exact rating evidence IDs. Rating source navigation consumes those IDs from the central engine rather than duplicating eligibility rules in views. Existing scoring, migration, integrity, analytics and synchronization tests remain included. Xcode emits its App Intents metadata-extraction warning because these targets do not use AppIntents; there are no Swift compilation errors.

Interactive verification used iPhone 17 Pro (iOS 26.2), a temporary empty iPhone 16e (iOS 26.2) and compact Apple Watch SE 3 (40 mm, watchOS 26.2). Checks cover result filters and visible scope, switch to unfiltered estimates, pair result/rating/effect interpretation and exact source sample, uncertain chronology with date-review action, preparation into the correctly prefilled planned editor (cancelled without saving), light/dark appearance, Italian/English and accessibility-extra-large text. A period-picker overlap found at enlarged text was corrected and rechecked. Watch quick start, point increment and undo were checked interactively. The original archive remains untouched; the QA match file is byte-identical and the QA roster semantically identical to its source.

Physical-device background transfers, haptic perception, full VoiceOver traversal and broad hardware accessibility coverage remain unverified. Monthly charts with fully confirmed histories and every comparison/filter permutation are covered at the data/test boundary but were not all exercised interactively in this revision.
