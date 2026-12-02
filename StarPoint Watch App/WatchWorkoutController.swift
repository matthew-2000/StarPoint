import Foundation
import HealthKit
import Observation

/// Runs a HealthKit workout while a match is active, so watchOS keeps StarPoint
/// in the foreground on wrist raise and Fitness records heart rate and energy.
/// Scoring never depends on it: if HealthKit is unavailable or denied, play goes on.
@MainActor @Observable
final class WatchWorkoutController: NSObject {
    static let enabledKey = "StarPoint.recordsWorkout"

    private(set) var isRunning = false
    private(set) var heartRate: Double?
    private(set) var activeEnergy: Double?
    private(set) var unavailableReason: String?

    var isEnabled: Bool = UserDefaults.standard.object(forKey: WatchWorkoutController.enabledKey) as? Bool ?? true {
        didSet { UserDefaults.standard.set(isEnabled, forKey: Self.enabledKey) }
    }

    private let store = HKHealthStore()
    private var session: HKWorkoutSession?
    private var builder: HKLiveWorkoutBuilder?
    private var isTransitioning = false
    private var didAttemptRecovery = false
    private var pendingActive: Bool?

    private var shareTypes: Set<HKSampleType> { [HKObjectType.workoutType(), HKQuantityType(.activeEnergyBurned)] }
    private var readTypes: Set<HKObjectType> {
        [HKQuantityType(.heartRate), HKQuantityType(.activeEnergyBurned), HKObjectType.workoutType()]
    }

    /// Brings the workout in line with the scoring state: running while a match is active.
    func sync(matchIsActive: Bool) async {
        guard !isTransitioning else { pendingActive = matchIsActive; return }
        isTransitioning = true
        if !didAttemptRecovery {
            didAttemptRecovery = true
            await recover()
        }
        if matchIsActive, isEnabled, session == nil { await start() }
        else if !matchIsActive || !isEnabled, session != nil { await finish() }
        isTransitioning = false
        if let pending = pendingActive {
            pendingActive = nil
            await sync(matchIsActive: pending)
        }
    }

    private func start() async {
        guard HKHealthStore.isHealthDataAvailable() else {
            unavailableReason = L10n.text("Health data is not available on this Watch.", "I dati Salute non sono disponibili su questo Watch.")
            return
        }
        do {
            try await store.requestAuthorization(toShare: shareTypes, read: readTypes)
        } catch {
            unavailableReason = L10n.text("Workout permission was not granted.", "Permesso allenamento non concesso.")
            return
        }
        guard store.authorizationStatus(for: HKObjectType.workoutType()) == .sharingAuthorized else {
            unavailableReason = L10n.text("Allow StarPoint to save workouts in Settings › Health.", "Consenti a StarPoint di salvare allenamenti in Impostazioni › Salute.")
            return
        }
        let configuration = HKWorkoutConfiguration()
        // HealthKit has no padel type; tennis is the closest racket sport and matches Fitness.
        configuration.activityType = .tennis
        configuration.locationType = .unknown
        do {
            let session = try HKWorkoutSession(healthStore: store, configuration: configuration)
            let builder = session.associatedWorkoutBuilder()
            builder.dataSource = HKLiveWorkoutDataSource(healthStore: store, workoutConfiguration: configuration)
            attach(session, builder)
            let now = Date()
            session.startActivity(with: now)
            try await builder.beginCollection(at: now)
            unavailableReason = nil
        } catch {
            session?.end()
            detach()
            unavailableReason = L10n.text("The workout could not start. Scoring continues.", "L'allenamento non è partito. Il punteggio continua.")
        }
    }

    /// After a crash or relaunch, watchOS keeps the workout running; reattach to it.
    private func recover() async {
        guard HKHealthStore.isHealthDataAvailable(),
              let recovered = try? await store.recoverActiveWorkoutSession() else { return }
        attach(recovered, recovered.associatedWorkoutBuilder())
    }

    private func finish() async {
        guard let session, let builder else { detach(); return }
        let end = Date()
        session.end()
        do {
            try await builder.endCollection(at: end)
            _ = try await builder.finishWorkout()
        } catch {
            builder.discardWorkout()
        }
        detach()
    }

    private func attach(_ session: HKWorkoutSession, _ builder: HKLiveWorkoutBuilder) {
        self.session = session
        self.builder = builder
        session.delegate = self
        builder.delegate = self
        isRunning = true
    }

    private func detach() {
        session = nil
        builder = nil
        isRunning = false
        heartRate = nil
        activeEnergy = nil
    }

    fileprivate func update(_ statistics: HKStatistics) {
        switch statistics.quantityType {
        case HKQuantityType(.heartRate):
            heartRate = statistics.mostRecentQuantity()?.doubleValue(for: .count().unitDivided(by: .minute()))
        case HKQuantityType(.activeEnergyBurned):
            activeEnergy = statistics.sumQuantity()?.doubleValue(for: .kilocalorie())
        default: break
        }
    }

    fileprivate func sessionEndedElsewhere() {
        // Another workout app or the system ended ours; scoring is unaffected.
        guard !isTransitioning, session != nil else { return }
        detach()
    }
}

extension WatchWorkoutController: HKWorkoutSessionDelegate, HKLiveWorkoutBuilderDelegate {
    nonisolated func workoutSession(_ workoutSession: HKWorkoutSession, didChangeTo toState: HKWorkoutSessionState, from fromState: HKWorkoutSessionState, date: Date) {
        guard toState == .ended || toState == .stopped else { return }
        Task { @MainActor in self.sessionEndedElsewhere() }
    }

    nonisolated func workoutSession(_ workoutSession: HKWorkoutSession, didFailWithError error: Error) {
        Task { @MainActor in self.sessionEndedElsewhere() }
    }

    nonisolated func workoutBuilderDidCollectEvent(_ workoutBuilder: HKLiveWorkoutBuilder) { }

    nonisolated func workoutBuilder(_ workoutBuilder: HKLiveWorkoutBuilder, didCollectDataOf collectedTypes: Set<HKSampleType>) {
        let statistics = collectedTypes.compactMap { $0 as? HKQuantityType }.compactMap { workoutBuilder.statistics(for: $0) }
        Task { @MainActor in statistics.forEach(self.update) }
    }
}
