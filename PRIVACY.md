# Privacy

StarPoint MVP is local-first.

## Data Stored Locally

- Active match state
- Completed match summaries
- Team names
- Scoring mode

Current persistence uses `Codable` and `UserDefaults`.

## Sync

StarPoint uses lightweight WatchConnectivity only for:

- Sending local iPhone settings to Apple Watch when available
- Sending completed match summaries from Apple Watch back to iPhone

Apple Watch scoring works without iPhone during an active match.

## Not Included In MVP

- User accounts
- Backend storage
- Cloud sync
- Analytics
- Advertising
- Social sharing
- HealthKit
- Location tracking

