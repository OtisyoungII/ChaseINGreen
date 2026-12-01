import Foundation

enum ProviderRefreshScope: Equatable {
    case globalPortfolio
    case provider(String)
    case presentation

    func allows(_ provider: String) -> Bool {
        switch self {
        case .globalPortfolio:
            return true
        case .provider(let selected):
            return ProviderRefreshPolicy.identity(selected)
                == ProviderRefreshPolicy.identity(provider)
        case .presentation:
            return false
        }
    }
}

enum ProviderRefreshDecision: Equatable {
    case start
    case coalesced
    case unrelatedProvider
    case presentationOnly
    case fresh
    case failureCooldown
}

enum ProviderRefreshPolicy {
    static func decision(
        provider: String,
        scope: ProviderRefreshScope,
        isInFlight: Bool,
        lastSuccess: Date?,
        lastFailure: Date?,
        now: Date = Date(),
        maximumAge: TimeInterval,
        failureCooldown: TimeInterval,
        force: Bool
    ) -> ProviderRefreshDecision {
        if case .presentation = scope { return .presentationOnly }
        guard scope.allows(provider) else { return .unrelatedProvider }
        if isInFlight { return .coalesced }
        if force { return .start }
        if let lastSuccess,
           now.timeIntervalSince(lastSuccess) < maximumAge {
            return .fresh
        }
        if let lastFailure,
           now.timeIntervalSince(lastFailure) < failureCooldown {
            return .failureCooldown
        }
        return .start
    }

    static func identity(_ value: String) -> String {
        let compact = value.lowercased().filter(\.isLetter)
        if compact.contains("aqua") || compact.contains("matchtrader") {
            return "aqua"
        }
        if compact.contains("kraken") { return "kraken" }
        if compact == "ibkr" || compact.contains("interactivebrokers") {
            return "ibkr"
        }
        return compact
    }
}

/// Process-local, owner-scoped retained snapshots. Cache receipt never renews
/// provider evidence timestamps. Failed refreshes preserve the last snapshot.
@MainActor
final class RetainedSnapshotStore<Value> {
    private struct Entry { let value: Value; let receivedAt: Date }
    @MainActor private final class Snapshot {
        let value: Value
        init(_ value: Value) { self.value = value }
    }
    private final class Flight {
        let id = UUID()
        var task: Task<Void, Never>?
        var waiters: [UUID: CheckedContinuation<Snapshot, Error>] = [:]
    }
    private var entries: [String: Entry] = [:]
    private var flights: [String: Flight] = [:]
    private var generation = UUID()
    var activeRequestCount: Int { flights.count }
    var waitingConsumerCount: Int { flights.values.reduce(0) { $0 + $1.waiters.count } }

    func cached(_ key: String) -> Value? { entries[key]?.value }

    func cancelPending() {
        generation = UUID()
        let pending = Array(flights.values)
        flights.removeAll()
        for flight in pending {
            flight.task?.cancel()
            for waiter in flight.waiters.values { waiter.resume(throwing: CancellationError()) }
            flight.waiters.removeAll()
        }
    }

    func clear() { cancelPending(); entries.removeAll() }

    private func cancelWaiter(_ id: UUID, key: String, epoch: UUID) {
        guard epoch == generation, let flight = flights[key],
              let waiter = flight.waiters.removeValue(forKey: id) else { return }
        waiter.resume(throwing: CancellationError())
        if flight.waiters.isEmpty {
            flights[key] = nil
            flight.task?.cancel()
        }
    }

    private func finish(_ key: String, id: UUID, epoch: UUID, result: Result<Snapshot, Error>) {
        guard epoch == generation, let flight = flights[key], flight.id == id else { return }
        flights[key] = nil
        if case .success(let snapshot) = result {
            entries[key] = Entry(value: snapshot.value, receivedAt: Date())
            if entries.count > 8, let oldest = entries.min(by: { $0.value.receivedAt < $1.value.receivedAt })?.key {
                entries[oldest] = nil
            }
        }
        for waiter in flight.waiters.values { waiter.resume(with: result) }
        flight.waiters.removeAll()
    }

    func load(_ key: String, force: Bool = false, maxAge: TimeInterval = 15,
              allowRetainedOnFailure: Bool = true,
              now: Date = Date(), fetch: @escaping @MainActor () async throws -> Value) async throws -> Value {
        try Task.checkCancellation()
        let epoch = generation
        if flights[key] == nil, !force, let entry = entries[key], now.timeIntervalSince(entry.receivedAt) < maxAge {
            return entry.value
        }
        let waiterID = UUID()
        do {
            let snapshot: Snapshot = try await withTaskCancellationHandler {
                try await withCheckedThrowingContinuation { continuation in
                    guard !Task.isCancelled else { continuation.resume(throwing: CancellationError()); return }
                    if let flight = flights[key] { flight.waiters[waiterID] = continuation; return }
                    let flight = Flight()
                    flight.waiters[waiterID] = continuation
                    flights[key] = flight
                    let id = flight.id
                    flight.task = Task { [weak self] in
                        do {
                            let value = try await fetch()
                            try Task.checkCancellation()
                            self?.finish(key, id: id, epoch: epoch, result: .success(Snapshot(value)))
                        } catch {
                            self?.finish(key, id: id, epoch: epoch, result: .failure(error))
                        }
                    }
                }
            } onCancel: {
                Task { @MainActor [weak self] in self?.cancelWaiter(waiterID, key: key, epoch: epoch) }
            }
            try Task.checkCancellation()
            guard epoch == generation else { throw CancellationError() }
            return snapshot.value
        } catch {
            try Task.checkCancellation()
            guard epoch == generation else { throw CancellationError() }
            if allowRetainedOnFailure, !(error is CancellationError), let retained = entries[key] { return retained.value }
            throw error
        }
    }
}

/// One recovery per failed chart streak; never shorten a provider cooldown.
enum MarketReadRecoveryPolicy {
    static func permits(active: Bool, failed: Bool, attempts: Int) -> Bool {
        active && failed && attempts == 0
    }
    static func delay(providerDelay: TimeInterval?) -> TimeInterval {
        guard let value = providerDelay, value.isFinite, value >= 0 else { return 60 }
        return max(60, value)
    }
    static func retryAfter(_ raw: String?, now: Date = Date()) -> TimeInterval? {
        guard let raw else { return nil }
        if let seconds = Double(raw), seconds.isFinite, seconds >= 0 { return seconds }
        let format = DateFormatter()
        format.locale = Locale(identifier: "en_US_POSIX")
        format.timeZone = TimeZone(secondsFromGMT: 0)
        format.dateFormat = "EEE, dd MMM yyyy HH:mm:ss zzz"
        return format.date(from: raw).map { max(0, $0.timeIntervalSince(now)) }
    }
}
