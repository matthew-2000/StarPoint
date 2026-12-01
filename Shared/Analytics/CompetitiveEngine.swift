import Foundation

struct RatingHistoryPoint: Identifiable {
    var date: Date
    var rating: Double
    var lower: Double
    var upper: Double
    var id: Date { date }
}

struct CompetitivePlayerRating: Identifiable {
    var id: UUID
    var rating: Double
    var lower: Double
    var upper: Double
    var matches: Int
    var provisional: Bool
    var history: [RatingHistoryPoint] = []
}

struct CompetitivePairRating: Identifiable {
    var playerIDs: [UUID]
    var expectedRating: Double
    var rating: Double
    var lower: Double
    var upper: Double
    var matches: Int
    var wins: Int
    /// Fitted additive-model expected wins; descriptive, not out-of-sample accuracy.
    var expectedWins: Double
    var chemistry: Double
    var chemistryLower: Double
    var chemistryUpper: Double
    /// A posterior interval excluding zero is evidence under this model, not causality.
    var chemistryIdentified: Bool
    var id: String { CompetitiveEngine.pairKey(playerIDs) }
}

struct MatchPrediction {
    /// Posterior predictive mean, integrating skill uncertainty.
    var probability: Double
    /// 95% approximate posterior interval for the latent win probability.
    var lower: Double
    var upper: Double
    var provisional: Bool
}

struct BalancedMatch: Identifiable {
    var teamA: [UUID]
    var teamB: [UUID]
    var prediction: MatchPrediction
    var id: String { CompetitiveEngine.pairKey(teamA) + "/" + CompetitiveEngine.pairKey(teamB) }
}

struct CompetitiveValidation {
    var matches = 0
    var brierScore: Double?
    var logLoss: Double?
    var baselineBrier: Double?
    var baselineLogLoss: Double?
    var chronologyExcluded = 0
}

struct CompetitiveReport {
    var players: [CompetitivePlayerRating]
    var pairs: [CompetitivePairRating]
    var eligibleMatches: Int
    var eligibleMatchIDs: [UUID]
    var excludedMatches: Int
    var validation: CompetitiveValidation
    fileprivate var posterior: CompetitiveEngine.Posterior

    func player(_ id: UUID) -> CompetitivePlayerRating? { players.first { $0.id == id } }

    func predict(teamA: [UUID], teamB: [UUID]) -> MatchPrediction? {
        guard teamA.count == 2, teamB.count == 2, Set(teamA + teamB).count == 4,
              (teamA + teamB).allSatisfy({ posterior.playerIndex[$0] != nil }) else { return nil }
        let estimate = posterior.contrast(teamA: teamA, teamB: teamB)
        return MatchPrediction(probability: CompetitiveEngine.integratedLogistic(mean: estimate.0, variance: estimate.1),
            lower: CompetitiveEngine.logistic(estimate.0 - 1.96 * sqrt(estimate.1)),
            upper: CompetitiveEngine.logistic(estimate.0 + 1.96 * sqrt(estimate.1)),
            provisional: (teamA + teamB).contains { player($0)?.provisional != false })
    }

    func balance(players ids: [UUID]) -> [BalancedMatch] {
        guard ids.count == 4, Set(ids).count == 4 else { return [] }
        let ids = ids.sorted { $0.uuidString < $1.uuidString }
        return (1...3).compactMap { index in
            let a = [ids[0], ids[index]]
            let b = ids.filter { !a.contains($0) }
            return predict(teamA: a, teamB: b).map { BalancedMatch(teamA: a, teamB: b, prediction: $0) }
        }.sorted {
            let lhs = abs($0.prediction.probability - 0.5)
            let rhs = abs($1.prediction.probability - 0.5)
            return abs(lhs - rhs) < 1e-12 ? $0.id < $1.id : lhs < rhs
        }
    }
}

/// Bayesian, regularized Bradley–Terry for doubles, fitted by Newton / Laplace.
/// logit P(A wins) = mean(theta_A) - mean(theta_B) + gamma_A - gamma_B.
/// Independent priors: theta ~ N(0, 1), gamma ~ N(0, 0.35²). These are fixed,
/// conservative modelling assumptions, not parameters calibrated to this local archive.
/// Rating = 1500 + 400/log(10) * theta. Full inverse Hessian preserves confounding.
/// Each match contributes exactly one Bernoulli observation; scores are not repeated evidence.
/// This is a stationary skill model. Prefix refits show evidence evolution, not a fitted
/// time-varying skill process. Unconfirmed chronology never enters historical validation.
/// References: Bradley & Terry (1952), doi:10.1093/biomet/39.3-4.324;
/// Herbrich, Minka & Graepel (2006), neurips.cc/paper/2006/hash/f44ee263952e65b3610b8ba51229d1f9-Abstract.html.
enum CompetitiveEngine {
    static let ratingScale = 400 / log(10.0)
    static let interactionSD = 0.35

    fileprivate struct Observation {
        var match: CompletedMatch
        var a: [UUID]
        var b: [UUID]
        var y: Double { match.outcome == .teamA ? 1 : 0 }
    }

    fileprivate struct Posterior {
        var playerIndex: [UUID: Int]
        var pairIndex: [String: Int]
        var mean: [Double]
        var covariance: [[Double]]

        func linear(_ weights: [Double], extraVariance: Double = 0) -> (Double, Double) {
            let value = zip(weights, mean).reduce(0) { $0 + $1.0 * $1.1 }
            var variance = extraVariance
            for i in weights.indices where weights[i] != 0 {
                for j in weights.indices where weights[j] != 0 { variance += weights[i] * covariance[i][j] * weights[j] }
            }
            return (value, max(0, variance))
        }

        func pair(_ ids: [UUID], interaction: Bool) -> (Double, Double) {
            var weights = Array(repeating: 0.0, count: mean.count)
            for id in ids { if let index = playerIndex[id] { weights[index] += 0.5 } }
            var extra = 0.0
            if interaction {
                if let index = pairIndex[CompetitiveEngine.pairKey(ids)] { weights[index] = 1 }
                else { extra = CompetitiveEngine.interactionSD * CompetitiveEngine.interactionSD }
            }
            return linear(weights, extraVariance: extra)
        }

        func contrast(teamA: [UUID], teamB: [UUID], interaction: Bool = true) -> (Double, Double) {
            var weights = Array(repeating: 0.0, count: mean.count)
            var extra = 0.0
            for (ids, sign) in [(teamA, 1.0), (teamB, -1.0)] {
                for id in ids { if let index = playerIndex[id] { weights[index] += sign * 0.5 } }
                if interaction {
                    if let index = pairIndex[CompetitiveEngine.pairKey(ids)] { weights[index] = sign }
                    else { extra += CompetitiveEngine.interactionSD * CompetitiveEngine.interactionSD }
                }
            }
            return linear(weights, extraVariance: extra)
        }
    }

    static func pairKey(_ ids: [UUID]) -> String { ids.map(\.uuidString).sorted().joined(separator: ":") }

    static func analyze(players roster: [Player], matches: [CompletedMatch]) -> CompetitiveReport {
        let unique = StatisticsEngine.uniqueMatches(matches)
        let observations: [Observation] = unique.compactMap { match in
            guard match.status == .complete, match.outcome == .teamA || match.outcome == .teamB,
                  match.validationErrors.isEmpty, match.participants.count == 4 else { return nil }
            let a = match.participants.filter { $0.team == .teamA }.compactMap(\.playerID)
            let b = match.participants.filter { $0.team == .teamB }.compactMap(\.playerID)
            guard a.count == 2, b.count == 2, Set(a + b).count == 4 else { return nil }
            return Observation(match: match, a: a, b: b)
        }
        let ids = Set(roster.map(\.id) + observations.flatMap { $0.a + $0.b }).sorted { $0.uuidString < $1.uuidString }
        let posterior = fit(observations, ids: ids)
        var playerRatings = ids.map { id -> CompetitivePlayerRating in
            let index = posterior.playerIndex[id]!
            let value = posterior.mean[index]
            let sd = sqrt(posterior.covariance[index][index])
            let count = observations.filter { ($0.a + $0.b).contains(id) }.count
            return CompetitivePlayerRating(id: id, rating: 1500 + ratingScale * value,
                lower: 1500 + ratingScale * (value - 1.96 * sd), upper: 1500 + ratingScale * (value + 1.96 * sd),
                matches: count, provisional: count < 8 || 1.96 * sd * ratingScale > 150)
        }
        var pairIDs: [String: [UUID]] = [:]
        for observation in observations {
            pairIDs[pairKey(observation.a)] = observation.a
            pairIDs[pairKey(observation.b)] = observation.b
        }
        var pairRatings: [CompetitivePairRating] = []
        for pair in pairIDs.values {
            pairRatings.append(makePairRating(pair, posterior: posterior, observations: observations))
        }
        pairRatings.sort { lhs, rhs in
            lhs.rating == rhs.rating ? lhs.id < rhs.id : lhs.rating > rhs.rating
        }

        let chronological = observations.filter { chronologyIsConfirmed($0.match) }
        var validation = CompetitiveValidation(chronologyExcluded: observations.count - chronological.count)
        var squaredErrors = 0.0
        var logLoss = 0.0
        // A prediction only sees matches completed strictly before its recorded start.
        // Unknown starts use the recorded result date; equal-time records are held out together.
        for record in chronological {
            let earlier = chronological.filter { isEarlier($0.match, than: record.match) }
            let before = fit(earlier, ids: ids)
            let estimate = before.contrast(teamA: record.a, teamB: record.b)
            let p = min(1 - 1e-12, max(1e-12, integratedLogistic(mean: estimate.0, variance: estimate.1)))
            squaredErrors += (p - record.y) * (p - record.y)
            logLoss -= record.y * log(p) + (1 - record.y) * log(1 - p)
            validation.matches += 1
        }
        if validation.matches > 0 {
            validation.brierScore = squaredErrors / Double(validation.matches)
            validation.logLoss = logLoss / Double(validation.matches)
            validation.baselineBrier = 0.25
            validation.baselineLogLoss = log(2)
        }
        for date in Set(chronological.map { historyDate($0.match) }).sorted() {
            let prefix = chronological.filter { historyDate($0.match) <= date }
            let snapshot = fit(prefix, ids: ids)
            for index in playerRatings.indices {
                let id = playerRatings[index].id
                guard chronological.contains(where: { historyDate($0.match) == date && ($0.a + $0.b).contains(id) }) else { continue }
                let playerIndex = snapshot.playerIndex[id]!
                let theta = snapshot.mean[playerIndex]
                let sd = sqrt(snapshot.covariance[playerIndex][playerIndex])
                playerRatings[index].history.append(RatingHistoryPoint(date: date, rating: 1500 + ratingScale * theta,
                    lower: 1500 + ratingScale * (theta - 1.96 * sd), upper: 1500 + ratingScale * (theta + 1.96 * sd)))
            }
        }
        playerRatings.sort { $0.rating == $1.rating ? $0.id.uuidString < $1.id.uuidString : $0.rating > $1.rating }
        return CompetitiveReport(players: playerRatings, pairs: pairRatings, eligibleMatches: observations.count, eligibleMatchIDs: observations.map { $0.match.id },
            excludedMatches: unique.count - observations.count, validation: validation, posterior: posterior)
    }

    private static func makePairRating(_ pair: [UUID], posterior: Posterior, observations: [Observation]) -> CompetitivePairRating {
        let key = pairKey(pair)
        let expected = posterior.pair(pair, interaction: false)
        let actual = posterior.pair(pair, interaction: true)
        let index = posterior.pairIndex[key]!
        let gamma = posterior.mean[index]
        let gammaSD = sqrt(posterior.covariance[index][index])
        let records = observations.filter { pairKey($0.a) == key || pairKey($0.b) == key }
        let wins = records.filter { (pairKey($0.a) == key) == ($0.y == 1) }.count
        var expectedWins = 0.0
        for record in records {
            let estimate = posterior.contrast(teamA: record.a, teamB: record.b, interaction: false)
            let probability = integratedLogistic(mean: estimate.0, variance: estimate.1)
            expectedWins += pairKey(record.a) == key ? probability : 1 - probability
        }
        let sortedIDs = pair.sorted { $0.uuidString < $1.uuidString }
        let expectedRating = 1500 + ratingScale * expected.0
        let rating = 1500 + ratingScale * actual.0
        let radius = ratingScale * 1.96 * sqrt(actual.1)
        let chemistry = ratingScale * gamma
        let chemistryRadius = ratingScale * 1.96 * gammaSD
        return CompetitivePairRating(playerIDs: sortedIDs, expectedRating: expectedRating, rating: rating,
            lower: rating - radius, upper: rating + radius, matches: records.count, wins: wins, expectedWins: expectedWins,
            chemistry: chemistry, chemistryLower: chemistry - chemistryRadius, chemistryUpper: chemistry + chemistryRadius,
            chemistryIdentified: abs(chemistry) > chemistryRadius)
    }

    private static func calendar(for match: CompletedMatch) -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = match.importMetadata?.timezone.flatMap(TimeZone.init(identifier:)) ?? TimeZone(secondsFromGMT: 0)!
        return calendar
    }

    private static func isEarlier(_ candidate: CompletedMatch, than target: CompletedMatch) -> Bool {
        // A displayed booking start is not an actual completion timestamp. Its result
        // cannot train any same-day prediction, even after the year has been confirmed.
        if candidate.importMetadata != nil || target.importMetadata != nil {
            let reference = target.importMetadata != nil ? target : candidate
            let startOfTargetDay = calendar(for: reference).startOfDay(for: target.completedAt)
            return candidate.completedAt < startOfTargetDay
        }
        return candidate.completedAt < (target.startedAt ?? target.completedAt)
    }

    private static func historyDate(_ match: CompletedMatch) -> Date {
        guard match.importMetadata != nil else { return match.completedAt }
        let calendar = calendar(for: match)
        // Label imported snapshots at day end: the snapshot includes the whole day,
        // and must never look like a forecast available at the displayed booking start.
        return calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: match.completedAt))!.addingTimeInterval(-0.001)
    }

    static func chronologyIsConfirmed(_ match: CompletedMatch) -> Bool {
        guard let metadata = match.importMetadata else { return true }
        return !metadata.chronologyUncertain
    }

    fileprivate static func logistic(_ value: Double) -> Double {
        value >= 0 ? 1 / (1 + exp(-value)) : exp(value) / (1 + exp(value))
    }

    /// Deterministic Simpson quadrature over standard normal, ±8 SD.
    fileprivate static func integratedLogistic(mean: Double, variance: Double) -> Double {
        guard variance > 1e-12 else { return logistic(mean) }
        let steps = 160
        let step = 16.0 / Double(steps)
        let sd = sqrt(variance)
        var integral = 0.0
        for index in 0...steps {
            let z = -8 + Double(index) * step
            let weight = index == 0 || index == steps ? 1.0 : index.isMultiple(of: 2) ? 2.0 : 4.0
            integral += weight * logistic(mean + sd * z) * exp(-z * z / 2) / sqrt(2 * .pi)
        }
        return min(1, max(0, integral * step / 3))
    }

    private static func fit(_ observations: [Observation], ids: [UUID]) -> Posterior {
        let playerIndex = Dictionary(uniqueKeysWithValues: ids.enumerated().map { ($0.element, $0.offset) })
        let keys = Set(observations.flatMap { [pairKey($0.a), pairKey($0.b)] }).sorted()
        let pairIndex = Dictionary(uniqueKeysWithValues: keys.enumerated().map { ($0.element, ids.count + $0.offset) })
        let size = ids.count + keys.count
        guard size > 0 else { return Posterior(playerIndex: [:], pairIndex: [:], mean: [], covariance: []) }
        let precision = Array(repeating: 1.0, count: ids.count) + Array(repeating: 1 / (interactionSD * interactionSD), count: keys.count)
        let rows: [([Double], Double)] = observations.map { observation in
            var row = Array(repeating: 0.0, count: size)
            for id in observation.a { row[playerIndex[id]!] = 0.5 }
            for id in observation.b { row[playerIndex[id]!] = -0.5 }
            row[pairIndex[pairKey(observation.a)]!] = 1
            row[pairIndex[pairKey(observation.b)]!] = -1
            return (row, observation.y)
        }
        func derivatives(_ theta: [Double]) -> (Double, [Double], [[Double]]) {
            var objective = 0.0
            var gradient = Array(repeating: 0.0, count: size)
            var hessian = Array(repeating: Array(repeating: 0.0, count: size), count: size)
            for index in 0..<size {
                objective += precision[index] * theta[index] * theta[index] / 2
                gradient[index] = precision[index] * theta[index]
                hessian[index][index] = precision[index]
            }
            for (row, y) in rows {
                let eta = zip(row, theta).reduce(0) { $0 + $1.0 * $1.1 }
                objective += max(eta, 0) + log1p(exp(-abs(eta))) - y * eta
                let p = logistic(eta)
                let nonzero = row.indices.filter { row[$0] != 0 }
                for i in nonzero {
                    gradient[i] += row[i] * (p - y)
                    for j in nonzero { hessian[i][j] += row[i] * row[j] * p * (1 - p) }
                }
            }
            return (objective, gradient, hessian)
        }
        var mean = Array(repeating: 0.0, count: size)
        for _ in 0..<40 {
            let current = derivatives(mean)
            let factor = cholesky(current.2)
            let direction = solve(factor, rhs: current.1)
            if (direction.map({ abs($0) }).max() ?? 0) < 1e-9 { break }
            var step = 1.0
            var candidate = zip(mean, direction).map { $0 - step * $1 }
            while derivatives(candidate).0 > current.0 && step > 1e-6 {
                step /= 2
                candidate = zip(mean, direction).map { $0 - step * $1 }
            }
            mean = candidate
        }
        let factor = cholesky(derivatives(mean).2)
        var covariance = Array(repeating: Array(repeating: 0.0, count: size), count: size)
        for column in 0..<size {
            var unit = Array(repeating: 0.0, count: size)
            unit[column] = 1
            let solution = solve(factor, rhs: unit)
            for row in 0..<size { covariance[row][column] = solution[row] }
        }
        return Posterior(playerIndex: playerIndex, pairIndex: pairIndex, mean: mean, covariance: covariance)
    }

    private static func cholesky(_ matrix: [[Double]]) -> [[Double]] {
        let n = matrix.count
        var result = Array(repeating: Array(repeating: 0.0, count: n), count: n)
        for i in 0..<n {
            for j in 0...i {
                var value = matrix[i][j]
                for k in 0..<j { value -= result[i][k] * result[j][k] }
                result[i][j] = i == j ? sqrt(max(value, 1e-14)) : value / result[j][j]
            }
        }
        return result
    }

    private static func solve(_ factor: [[Double]], rhs: [Double]) -> [Double] {
        let n = rhs.count
        var result = rhs
        for i in 0..<n {
            for j in 0..<i { result[i] -= factor[i][j] * result[j] }
            result[i] /= factor[i][i]
        }
        for i in (0..<n).reversed() {
            for j in (i + 1)..<n { result[i] -= factor[j][i] * result[j] }
            result[i] /= factor[i][i]
        }
        return result
    }
}
