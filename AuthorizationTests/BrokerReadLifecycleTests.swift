import XCTest
@testable import ChaseINGreenAuthorization

@MainActor
final class BrokerReadLifecycleTests: XCTestCase {
    func testTwentyRapidNavigationCyclesCancelAllScreenOwnedReads() async throws {
        let store = RetainedSnapshotStore<Int>()
        var requests = 0; var active = 0; var peak = 0; var cancelled = 0
        for i in 0..<20 {
            let task = Task {
                try await store.load("owner:ibkr:account\(i % 2)", force: true) {
                    requests += 1; active += 1; peak = max(peak, active)
                    defer { active -= 1 }
                    do { try await Task.sleep(for: .seconds(2)) }
                    catch { cancelled += 1; throw error }
                    return i
                }
            }
            while active == 0 { await Task.yield() }
            task.cancel()
            do { _ = try await task.value; XCTFail("Cancelled navigation published a result") } catch is CancellationError {} catch { XCTFail("\(error)") }
            while active > 0 { await Task.yield() }
            XCTAssertEqual(store.activeRequestCount, 0)
            XCTAssertEqual(store.waitingConsumerCount, 0)
        }
        XCTAssertEqual(requests, 20); XCTAssertEqual(cancelled, 20); XCTAssertEqual(peak, 1)
        print("LIFECYCLE cycles=20 requests=\(requests) cancelled=\(cancelled) peak=\(peak) outstanding=\(active)")
    }

    func testTwentyCancelledCreatorsPreserveOtherConsumersAndCompletedCache() async throws {
        let store = RetainedSnapshotStore<Int>(); var requests = 0
        for i in 0..<20 {
            let key = "owner:ibkr:account\(i)"
            let first = Task { try await store.load(key) { requests += 1; try await Task.sleep(for: .milliseconds(15)); return i } }
            while store.activeRequestCount == 0 { await Task.yield() }
            let second = Task { try await store.load(key) { XCTFail("Duplicate fetch"); return -1 } }
            while store.waitingConsumerCount < 2 { await Task.yield() }
            first.cancel()
            _ = try? await first.value
            let result = try await second.value; XCTAssertEqual(result, i)
            let retained = try await store.load(key) { requests += 1; return -1 }
            XCTAssertEqual(retained, i)
        }
        XCTAssertEqual(requests, 20)
        print("COALESCING repaired cycles=20 backend_requests=\(requests) outstanding=\(store.activeRequestCount)")
    }

    func testFrozenBaselineCancelledCreatorLosesCompletedCache() async throws {
        let store = LegacySnapshotStore<Int>(); var requests = 0
        for i in 0..<20 {
            let key = "owner:ibkr:account\(i)"
            let first = Task { try await store.load(key) { requests += 1; try await Task.sleep(for: .milliseconds(25)); return i } }
            try await Task.sleep(for: .milliseconds(2))
            let second = Task { try await store.load(key) { requests += 1; return i } }
            try await Task.sleep(for: .milliseconds(2))
            first.cancel(); _ = try? await first.value; _ = try await second.value
            _ = try await store.load(key) { requests += 1; return i }
        }
        XCTAssertEqual(requests, 40)
        print("COALESCING frozen_baseline cycles=20 backend_requests=\(requests)")
    }

    func testInvalidationFencesLateCompletionAndDoesNotEraseNewFlight() async throws {
        let store = RetainedSnapshotStore<Int>()
        var release: CheckedContinuation<Void, Never>?
        let first = Task { try await store.load("owner:ibkr:account") { await withCheckedContinuation { release = $0 }; return 1 } }
        while release == nil { await Task.yield() }
        store.clear()
        let second = Task { try await store.load("owner:ibkr:account") { try await Task.sleep(for: .milliseconds(10)); return 2 } }
        release?.resume()
        do { _ = try await first.value; XCTFail("Invalidated response accepted") } catch {}
        let value = try await second.value; XCTAssertEqual(value, 2)
        XCTAssertEqual(store.cached("owner:ibkr:account"), 2)
    }

    func testProviderOwnerAccountIsolationAndBackgroundCancellation() async throws {
        let store = RetainedSnapshotStore<Int>()
        for (i,key) in ["ownerA:ibkr:1", "ownerA:aqua:1", "ownerA:kraken:1", "ownerB:ibkr:1"].enumerated() {
            let value = try await store.load(key) { i }; XCTAssertEqual(value, i)
        }
        let task = Task { try await store.load("ownerA:ibkr:2") { try await Task.sleep(for: .seconds(2)); return 99 } }
        while store.activeRequestCount == 0 { await Task.yield() }
        store.cancelPending()
        do { _ = try await task.value; XCTFail("Background read accepted") } catch {}
        XCTAssertEqual(store.cached("ownerA:ibkr:1"), 0)
        XCTAssertNil(store.cached("ownerA:ibkr:2"))
        XCTAssertEqual(store.waitingConsumerCount, 0)
    }
}
