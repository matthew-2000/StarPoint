import XCTest

final class SyncEvolutionTests: XCTestCase {
    private var directories: [URL] = []
    override func tearDown() {
        directories.forEach { try? FileManager.default.removeItem(at: $0) }
        directories = []
        super.tearDown()
    }
    private func store() -> LocalMatchStore {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent("StarPointSync-\(UUID())")
        directories.append(directory)
        return LocalMatchStore(directoryURL: directory, legacyDefaults: nil)
    }
    private func match() -> CompletedMatch {
        CompletedMatch(teamAName: "A", teamBName: "B", teamASets: 2, teamBSets: 1, teamAGames: 0, teamBGames: 0, scoringMode: .starPoint)
    }

    func testOutboxSurvivesRestartAndRepeatedEnqueueIsIdempotent() {
        let storage = store()
        let record = match()
        let first = MatchTransferQueue(store: storage)
        XCTAssertTrue(first.enqueue(record))
        XCTAssertTrue(first.enqueue(record))
        let next = MatchTransferQueue(store: LocalMatchStore(directoryURL: storage.directoryURL, legacyDefaults: nil))
        XCTAssertEqual(next.pending, [record])
    }

    func testOnlyDurableAcknowledgementRemovesPendingTransfer() {
        let storage = store()
        let queue = MatchTransferQueue(store: storage)
        let record = match()
        XCTAssertTrue(queue.enqueue(record))
        // Disconnection and transport success do not change the durable ledger.
        XCTAssertEqual(queue.pending, [record])
        XCTAssertFalse(queue.acknowledge(id: UUID()))
        XCTAssertEqual(queue.pending, [record])
        XCTAssertTrue(queue.acknowledge(id: record.id))
        XCTAssertTrue(queue.pending.isEmpty)
        let reopened = MatchTransferQueue(store: storage)
        XCTAssertTrue(reopened.enqueue(record))
        XCTAssertTrue(reopened.pending.isEmpty)
    }

    func testReceiverDeduplicatesRetriesAndAcknowledgesDeletedMatch() {
        let storage = store()
        let receiver = MatchTransferQueue(store: storage)
        let record = match()
        XCTAssertTrue(receiver.receive(record))
        XCTAssertTrue(receiver.receive(record))
        XCTAssertEqual(storage.loadCompletedMatches(), [record])
        XCTAssertTrue(storage.deleteCompletedMatch(id: record.id))
        XCTAssertTrue(receiver.receive(record))
        XCTAssertTrue(storage.loadCompletedMatches().isEmpty)
    }

    func testReceiverRejectsInvalidRecordWithoutGivingReceipt() {
        let storage = store()
        let queue = MatchTransferQueue(store: storage)
        var record = match()
        record.teamASets = -1
        XCTAssertFalse(queue.receive(record))
        XCTAssertTrue(storage.loadCompletedMatches().isEmpty)
    }

    func testWatchResultUpgradesPreparedMatchWithSameIdentity() {
        let storage = store()
        let id = UUID()
        var planned = match()
        planned.id = id
        planned.status = .planned
        planned.teamASets = 0
        planned.teamBSets = 0
        XCTAssertTrue(storage.upsertCompletedMatch(planned))
        var active = Match.new()
        active.id = id
        ScoreEngine.addPoint(to: .teamA, in: &active)
        let recorded = CompletedMatch(match: active)
        let queue = MatchTransferQueue(store: storage)
        XCTAssertTrue(queue.receive(recorded))
        XCTAssertEqual(storage.loadCompletedMatches(), [recorded])
        XCTAssertTrue(queue.receive(recorded))
        XCTAssertEqual(storage.loadCompletedMatches().count, 1)
    }

    func testReconciliationClosesCrashBetweenArchivingAndEnqueuing() {
        let storage = store()
        let record = match()
        XCTAssertTrue(storage.persistCompletedMatch(record))
        let queue = MatchTransferQueue(store: storage)
        XCTAssertTrue(queue.pending.isEmpty)
        queue.reconcileSavedMatches()
        XCTAssertEqual(queue.pending, [record])
        XCTAssertTrue(queue.acknowledge(id: record.id))
        queue.reconcileSavedMatches()
        XCTAssertTrue(queue.pending.isEmpty)
        XCTAssertEqual(storage.loadCompletedMatches(), [record])
    }
}
