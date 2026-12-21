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
             market, quotes, feeTier, operations, hasAccount, hasActiveAccount, uniqueActiveAccount,
             hasConnection, uniqueConnection, savedAccount, currentSavedAccount, authentication, transport, decoding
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
            if profile.isAdmin && session.isCurrentSession(generation) {
                do {
                    _ = try await api.fetchAdminOperations(accessToken: token)
                    report(.operations, true)
                } catch { report(.operations, false, error: error) }
            }
            stage = .roster
            let roster = try await coordinator.brokerAccounts(accessToken: token, force: true)
            let accounts = roster.filter { $0.isRobinhoodCrypto && $0.isActive && $0.normalizedParticipationState == "active" }
            guard accounts.count == 1, let account = accounts.first,
                  let raw = account.brokerConnectionId, let connection = UUID(uuidString: raw),
                  session.isCurrentSession(generation), !Task.isCancelled else {
                report(.roster, false)
                report(.hasAccount, roster.contains { $0.isRobinhoodCrypto })
                report(.hasActiveAccount, !accounts.isEmpty)
                report(.uniqueActiveAccount, accounts.count == 1)
                stage = .hasConnection
                let data = try await api.sendRequest(path: "/crypto-brokers/robinhood/connections", method: "GET",
                    accessToken: token, label: "Robinhood saved connections", expectedAuthGeneration: generation)
                let list = try JSONDecoder().decode(RHConnections.self, from: data).connections
                report(.hasConnection, !list.isEmpty)
                report(.uniqueConnection, list.count == 1)
                guard list.count == 1, let cid = list.first?.id, UUID(uuidString: cid) != nil else { return }
                stage = .savedAccount
                let retained = try await api.sendRequest(path: "/crypto-brokers/robinhood/connections/\(cid)/truth",
                    method: "GET", accessToken: token, label: "Robinhood retained evidence", expectedAuthGeneration: generation)
                let truth = try JSONDecoder().decode(RHTruth.self, from: retained)
                let matches = truth.accounts.filter {
                    let id = $0.snapshot.account.identity
                    return id.connection_id == cid && truth.connection.id == cid && id.provider == "robinhood" &&
                        id.broker == "robinhood" && APIRefreshKey.ownerScope(accessToken: id.owner) == APIRefreshKey.ownerScope(accessToken: token)
                }
                report(.savedAccount, !matches.isEmpty)
                report(.currentSavedAccount, matches.contains { $0.current(truth.connection, now: Date()) })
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
            let fresh: RHTruth
            do {
                fresh = try await api.robinhoodTruth(account, token: token, generation: generation, refresh: true)
            } catch {
                report(.refresh, false, error: error)
                if case RHReadFailure.authentication = error { report(.authentication, false) }
                if error is URLError { report(.transport, false) }
                if error is DecodingError { report(.decoding, false) }
                stage = .savedAccount
                let prior = try await api.robinhoodTruth(account, token: token, generation: generation, refresh: false)
                report(.savedAccount, account.robinhoodItem(prior) != nil)
                report(.currentSavedAccount, account.robinhoodItem(prior)?.current(prior.connection, now: Date()) == true)
                return
            }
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
                let direct = fresh.book(for: item, now: now)
                let readback = saved.book(for: check, now: now)
                let sameBook = !direct.isEmpty && direct.count == readback.count && zip(direct, readback).allSatisfy {
                    $0.native == $1.native && $0.bid == $1.bid && $0.ask == $1.ask && $0.observed == $1.observed
                }
                report(.quotes, (bound && quotes) || sameBook)
                report(.feeTier, bound && market.intelligence?.feeRatio != nil)
            } catch { report(.market, false, error: error) }
        } catch {
            report(stage, false, error: error)
        }
    }
}
#endif
