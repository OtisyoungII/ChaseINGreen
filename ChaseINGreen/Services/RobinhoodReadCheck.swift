#if DEBUG
import Foundation

/// Explicit development launch only. Uses the app session and reports comparisons,
/// never credentials, account identifiers, quantities, balances or response bodies.
@MainActor
enum RobinhoodReadCheck {
    private static var attempted = false

    // Report only the check number, outcome, duration and HTTP code through
    // the existing ReleaseHealth allowlist. Unknown failures have no status code.
    enum Check: Int {
        case session, access, roster, admission, refresh, receipt, power, holdings, orders,
             market, quotes, feeTier, operations
    }

    static func report(_ check: Check, _ passed: Bool, ms: Int64? = nil, error: Error? = nil) {
        guard ProcessInfo.processInfo.environment["CIG_VERIFY_ROBINHOOD_READ"] == "1" else { return }
        var line = "[ReleaseHealth] action=complete count=\(check.rawValue) success=\(passed)"
        if let ms { line += " elapsedMs=\(ms)" }
        if let e = error as NSError?, e.domain == "APIService", (400...599).contains(e.code) {
            line += " statusCode=\(e.code)"
        }
        print(line)
        fflush(stdout)
    }

    static func run(token: String) async {
        guard ProcessInfo.processInfo.environment["CIG_VERIFY_ROBINHOOD_READ"] == "1", !attempted else { return }
        attempted = true
        let session = AuthSessionCoordinator.shared
        let generation = session.sessionGeneration
        let api = APIService.shared
        let coordinator = AppRefreshCoordinator.shared
        var stage = Check.access
        report(.session, true)
        defer { print("[ReleaseHealth] action=complete complete=true"); fflush(stdout) }
        do {
            let profile = try await api.fetchCurrentUser(accessToken: token, forceRefresh: true).sessionCapabilityProfile
            guard session.isCurrentSession(generation), BrokerRoomAccessPolicy.permits(profile) else {
                report(.access, false)
                return
            }
            report(.access, true)
            stage = .roster
            let roster = try await coordinator.brokerAccounts(accessToken: token, force: true)
            let accounts = roster.filter { $0.isRobinhoodCrypto && $0.isActive && $0.normalizedParticipationState == "active" }
            guard accounts.count == 1, let account = accounts.first,
                  let raw = account.brokerConnectionId, let connection = UUID(uuidString: raw),
                  session.isCurrentSession(generation), !Task.isCancelled else {
                report(.roster, false)
                return
            }
            report(.roster, true)
            let key = "\(raw):\(account.id)"
            guard coordinator.beginProviderRefresh(provider: "robinhood", connectionID: key, accessToken: token,
                maximumAge: 60, failureCooldown: 120, owner: "BrokerRoom", reason: "internal-read",
                scope: .provider("robinhood"), force: false) else {
                report(.admission, false)
                return
            }
            var success = false
            defer {
                coordinator.finishProviderRefresh(provider: "robinhood", connectionID: key, accessToken: token,
                    success: success, owner: "BrokerRoom", reason: "internal-read")
            }
            report(.admission, true)
            stage = .refresh
            let start = ContinuousClock.now
            let fresh = try await api.robinhoodTruth(account, token: token, generation: generation, refresh: true)
            let elapsed = start.duration(to: .now).components
            guard let item = account.robinhoodItem(fresh), let receipt = item.receipt else { throw RHReadFailure.binding }
            success = true
            report(.refresh, true, ms: elapsed.seconds * 1000 + elapsed.attoseconds / 1_000_000_000_000_000)
            stage = .receipt
            let saved = try await api.robinhoodTruth(account, token: token, generation: generation, refresh: false)
            guard let check = account.robinhoodItem(saved), check.current(saved.connection, now: Date()),
                  check.receipt == receipt else { throw RHReadFailure.stale }
            let power = item.snapshot.account.buying_power
            let balancesMatch = power != nil && check.snapshot.account.buying_power == power
            let positions = item.verifiedHoldings
            let holdingsMatch = positions != nil && positions?.map(\.quantity) == check.verifiedHoldings?.map(\.quantity)
                && positions?.map(\.identity.instrument_id) == check.verifiedHoldings?.map(\.identity.instrument_id)
            let ordersMatch = item.verifiedCounts != nil && item.verifiedCounts == check.verifiedCounts
            report(.receipt, true)
            report(.power, balancesMatch)
            report(.holdings, holdingsMatch)
            report(.orders, ordersMatch)
            do {
                let market = try await api.scopedMarket(RHMarketRead.self, account: account.id,
                    connection: connection, token: token, session: generation)
                let now = Date()
                let bound = market.matches(account: account.id, connection: connection, receipt: receipt, now: now)
                let quotes = market.marketData?.contains { $0.fresh(at: now.timeIntervalSince1970, receipt: receipt.timeIntervalSince1970) } == true
                report(.market, bound)
                report(.quotes, bound && quotes)
                report(.feeTier, bound && market.intelligence?.feeRatio != nil)
            } catch { report(.market, false, error: error) }
            if profile.isAdmin && session.isCurrentSession(generation) {
                stage = .operations
                _ = try await api.fetchAdminOperations(accessToken: token)
                report(.operations, true)
            }
        } catch {
            report(stage, false, error: error)
        }
    }
}
#endif
