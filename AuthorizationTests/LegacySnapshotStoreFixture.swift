// Frozen pre-repair fixture; test-only, never shipped.
import Foundation
@MainActor
final class LegacySnapshotStore<Value> {
    private struct Entry { let value: Value; let receivedAt: Date }
    @MainActor private final class Snapshot {
        let value: Value
        init(_ value: Value) { self.value = value }
    }
    private struct Flight { let id: UUID; let task: Task<Snapshot, Error> }
    private var entries: [String: Entry] = [:]
    private var flights: [String: Flight] = [:]
    private var generation = UUID()

    func cached(_ key: String) -> Value? { entries[key]?.value }

    func clear() {
        generation = UUID()
        flights.values.forEach { $0.task.cancel() }
        flights.removeAll()
        entries.removeAll()
    }

    func load(_ key: String, force: Bool = false, maxAge: TimeInterval = 15,
              allowRetainedOnFailure: Bool = true,
              now: Date = Date(), fetch: @escaping @MainActor () async throws -> Value) async throws -> Value {
        let epoch = generation
        if let running = flights[key] {
            let value = try await running.task.value.value
            guard epoch == generation else { throw CancellationError() }
            return value
        }
        if !force, let entry = entries[key], now.timeIntervalSince(entry.receivedAt) < maxAge {
            return entry.value
        }
        let id = UUID()
        let task = Task { Snapshot(try await fetch()) }
        flights[key] = Flight(id: id, task: task)
        do {
            let value = try await task.value.value
            try Task.checkCancellation()
            guard epoch == generation else { throw CancellationError() }
            if flights[key]?.id == id { flights[key] = nil }
            entries[key] = Entry(value: value, receivedAt: Date())
            if entries.count > 8, let oldest = entries.min(by: { $0.value.receivedAt < $1.value.receivedAt })?.key {
                entries[oldest] = nil
            }
            return value
        } catch {
            guard epoch == generation else { throw CancellationError() }
            if flights[key]?.id == id { flights[key] = nil }
            if allowRetainedOnFailure, !(error is CancellationError), let retained = entries[key] { return retained.value }
            throw error
        }
    }
}

