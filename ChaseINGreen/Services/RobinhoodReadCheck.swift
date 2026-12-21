#if DEBUG
import Foundation

/// Explicit development launch only. Uses the app session and reports comparisons,
/// never credentials, account identifiers, quantities, balances or response bodies.
@MainActor
enum RobinhoodReadCheck {
    private static var attempted = false

    static func run(token: String) async {
        guard ProcessInfo.processInfo.environment["CIG_VERIFY_ROBINHOOD_READ"] == "1", !attempted else { return }
        attempted = true
        let session = AuthSessionCoordinator.shared
        let generation = session.sessionGeneration
        let api = APIService.shared
        let coordinator = AppRefreshCoordinator.shared
        var stage = "access"
        defer { print("[RHCheck] complete") }
        do {
            let profile = try await api.fetchCurrentUser(accessToken: token, forceRefresh: true).sessionCapabilityProfile
            guard session.isCurrentSession(generation), BrokerRoomAccessPolicy.permits(profile) else {
                print("[RHCheck] access unavailable")
                return
            }
            stage = "roster"
            let roster = try await coordinator.brokerAccounts(accessToken: token, force: true)
            let accounts = roster.filter { $0.isRobinhoodCrypto && $0.isActive && $0.normalizedParticipationState == "active" }
            guard accounts.count == 1, let account = accounts.first,
                  let raw = account.brokerConnectionId, let connection = UUID(uuidString: raw),
                  session.isCurrentSession(generation), !Task.isCancelled else {
                print("[RHCheck] single active binding unavailable")
                return
            }
            let key = "\(raw):\(account.id)"
            guard coordinator.beginProviderRefresh(provider: "robinhood", connectionID: key, accessToken: token,
                maximumAge: 60, failureCooldown: 120, owner: "BrokerRoom", reason: "internal-read",
                scope: .provider("robinhood"), force: false) else {
                print("[RHCheck] cooldown")
                return
            }
            var success = false
            defer {
                coordinator.finishProviderRefresh(provider: "robinhood", connectionID: key, accessToken: token,
                    success: success, owner: "BrokerRoom", reason: "internal-read")
            }
            stage = "refresh"
            let start = ContinuousClock.now
            let fresh = try await api.robinhoodTruth(account, token: token, generation: generation, refresh: true)
            let elapsed = start.duration(to: .now).components
            guard let item = account.robinhoodItem(fresh), let receipt = item.receipt else { throw RHReadFailure.binding }
            success = true
            print("[RHCheck] authenticated ms=\(elapsed.seconds * 1000 + elapsed.attoseconds / 1_000_000_000_000_000)")
            stage = "readback"
            let saved = try await api.robinhoodTruth(account, token: token, generation: generation, refresh: false)
            guard let check = account.robinhoodItem(saved), check.current(saved.connection, now: Date()),
                  check.receipt == receipt else { throw RHReadFailure.stale }
            let power = item.snapshot.account.buying_power
            let balancesMatch = power != nil && check.snapshot.account.buying_power == power
            let positions = item.verifiedHoldings
            let holdingsMatch = positions != nil && positions?.map(\.quantity) == check.verifiedHoldings?.map(\.quantity)
                && positions?.map(\.identity.instrument_id) == check.verifiedHoldings?.map(\.identity.instrument_id)
            let ordersMatch = item.verifiedCounts != nil && item.verifiedCounts == check.verifiedCounts
            print("[RHCheck] sameReceipt=true power=\(balancesMatch) holdings=\(holdingsMatch) orders=\(ordersMatch)")
            do {
                let market = try await api.scopedMarket(RHMarketRead.self, account: account.id,
                    connection: connection, token: token, session: generation)
                let now = Date()
                let bound = market.matches(account: account.id, connection: connection, receipt: receipt, now: now)
                let quotes = market.marketData?.contains { $0.fresh(at: now.timeIntervalSince1970, receipt: receipt.timeIntervalSince1970) } == true
                print("[RHCheck] marketBound=\(bound) freshBook=\(bound && quotes) feeTier=\(bound && market.intelligence?.feeRatio != nil)")
            } catch { print("[RHCheck] market unavailable") }
            if profile.isAdmin && session.isCurrentSession(generation) {
                stage = "operations"
                _ = try await api.fetchAdminOperations(accessToken: token)
                print("[RHCheck] operations available")
            }
        } catch {
            print("[RHCheck] \(stage) \(RHReadFailure.message(error))")
        }
    }
}
#endif
