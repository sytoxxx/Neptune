import XCTest
@testable import NeptuneCore

final class TransferTests: XCTestCase {
    func testMissingCallbacksAndRejectionsExhaustPersistentBudget() throws {
        var state = LibraryState()
        let id = UUID()
        let now = Date()
        for index in 0..<3 {
            var attempt = state.transfers?[id] ?? TransferAttempt()
            let submission = now.addingTimeInterval(Double(index * 601))
            XCTAssertEqual(attempt.decision(at: submission), .submit)
            attempt.submitted(at: submission)
            XCTAssertEqual(attempt.decision(at: submission), .wait)
            if index == 1 { attempt.awaitUntil = nil } // Watch rejected this attempt.
            state.recordAttempt(attempt, for: id)
            state = try JSONDecoder().decode(LibraryState.self, from: JSONEncoder().encode(state))
        }
        XCTAssertEqual(state.transfers?[id]?.decision(at: now.addingTimeInterval(1802)), .stopped)
    }

    func testOldPhoneStateAndOutOfOrderCallbacks() throws {
        let old = try JSONEncoder().encode(LibraryState())
        var state = try JSONDecoder().decode(LibraryState.self, from: old)
        XCTAssertNil(state.transfers)
        let doc = Document(name: "Fixture", ext: "pdf", revision: 6)
        state.pending = [doc]
        XCTAssertFalse(state.pendingRevision(doc.id, 5))
        XCTAssertTrue(state.pendingRevision(doc.id, 6))
        state.watch = [doc]
        state.recordAttempt(TransferAttempt(count: 2), for: doc.id)
        XCTAssertEqual(state.cancelPending(doc.id), doc)
        XCTAssertNil(state.transfers?[doc.id])
        XCTAssertEqual(state.watch, [doc])
        XCTAssertTrue(state.removals.isEmpty)
        XCTAssertFalse(state.pendingRevision(doc.id, 6))
    }

    func testRemovalWinsRaceAndOnlyExactDuplicatesAreAcknowledged() {
        XCTAssertEqual(WatchRevisionDecision.evaluate(incoming: 5, tombstone: 5, current: nil), .reject)
        XCTAssertEqual(WatchRevisionDecision.evaluate(incoming: 5, tombstone: nil, current: 6), .reject)
        XCTAssertEqual(WatchRevisionDecision.evaluate(incoming: 6, tombstone: 5, current: 6), .duplicate)
        XCTAssertEqual(WatchRevisionDecision.evaluate(incoming: 7, tombstone: 5, current: 6), .install)
    }
}
