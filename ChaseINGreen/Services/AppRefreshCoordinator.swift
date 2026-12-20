import Foundation

/// Owns authentication-profile revalidation for the whole application.
/// A valid credential and a resolved profile are intentionally separate:
/// transient network failures may stale the profile, but never manufacture
/// Free/non-admin entitlements.
@MainActor
final class AppRefreshCoordinator {
    static let shared = AppRefreshCoordinator()
    private var valuationGeneration = 0

    private struct PersistedProfile: Codable {
        let ownerScope: String
        let profile: APIService.CurrentUserResponse
        let savedAt: Date
    }

    private let profileKey = "chaseingreen.current-user.last-known-good.v1"
    private let foregroundFreshness: TimeInterval = 30
    private let runtimeInactivityLimit: TimeInterval = 45 * 60
    private var persistedProfile: PersistedProfile?
    private var profileTaskGeneration: UInt64?
    private var profileTask: Task<APIService.CurrentUserResponse, Error>?
    private var lastForegroundCompletion: Date?
    private var runtimeEntered = false
    private var backgroundedAt: Date?
    private var openTradesCache: (
        owner: String,
        value: [LoggedTradeResponse],
        savedAt: Date
    )?
    private var openTradesTask: (
        owner: String,
        task: Task<[LoggedTradeResponse], Error>
    )?
    private let accountSnapshots = RetainedSnapshotStore<[BrokerAccountResponse]>()
    private var aquaHistoryTask: (
        owner: String,
        task: Task<Void, Error>
    )?
    private var aquaHistoryRetryAfter: [String: Date] = [:]
    private var watchlistsCache: (
        owner: String,
        value: [WatchlistResponse],
        savedAt: Date
    )?
    private var watchlistsTask: (
        owner: String,
        task: Task<[WatchlistResponse], Error>
    )?
    private var aquaPositionSyncTasks: [
        String: Task<BrokerSyncResponse, Error>
    ] = [:]
    private var portfolioMarksCache: (
        owner: String,
        value: PortfolioMarkToMarketResponse,
        savedAt: Date
    )?
    private var portfolioMarksTask: (
        owner: String,
        task: Task<PortfolioMarkToMarketResponse, Error>
    )?
    private var providerRefreshCompletedAt: [String: Date] = [:]
    private var providerRefreshFailedAt: [String: Date] = [:]
    private var providerRefreshInFlight = Set<String>()
    private var krakenInstrumentCache: (
        value: KrakenInstrumentUniverseResponse,
        savedAt: Date
    )?
    private var krakenInstrumentTask: Task<KrakenInstrumentUniverseResponse, Error>?
    private var ibkrHealthCache: (owner: String, value: IBKRHealthResponse, savedAt: Date)?
    private var ibkrHealthTask: (owner: String, task: Task<IBKRHealthResponse, Error>)?

    func ibkrHealth(accessToken: String, force: Bool = false) async throws -> IBKRHealthResponse {
        let owner = APIRefreshKey.ownerScope(accessToken: accessToken)
        if let running = ibkrHealthTask, running.owner == owner {
            return try await running.task.value
        }
        if !force, let cached = ibkrHealthCache, cached.owner == owner,
           Date().timeIntervalSince(cached.savedAt) < 30 {
            return cached.value
        }
        ibkrHealthTask?.task.cancel()
        let task = Task { try await APIService.shared.fetchIBKRHealth(accessToken: accessToken) }
        ibkrHealthTask = (owner, task)
        do {
            let result = try await task.value
            try Task.checkCancellation()
            if ibkrHealthTask?.owner == owner {
                ibkrHealthCache = (owner, result, Date())
                ibkrHealthTask = nil
            }
            return result
        } catch {
            if ibkrHealthTask?.owner == owner { ibkrHealthTask = nil }
            throw error
        }
    }

    private let portfolioFreshness: TimeInterval = 15
    private let aquaHistoryFailureCooldown: TimeInterval = 120
    private let watchlistFreshness: TimeInterval = 30
    private let krakenInstrumentFreshness: TimeInterval = 60 * 60

    func invalidateLedgerTruth() {
        RetainedAccountSnapshot.clear()
        openTradesTask?.task.cancel(); openTradesTask = nil; openTradesCache = nil
        accountSnapshots.clear()
        portfolioMarksTask?.task.cancel(); portfolioMarksTask = nil; portfolioMarksCache = nil
    }

    private init() {
        if let data = UserDefaults.standard.data(forKey: profileKey) {
            persistedProfile = try? JSONDecoder().decode(
                PersistedProfile.self,
                from: data
            )
        }
    }

    func diagnosticActiveWorkSummary() -> String {
        let owners = [
            profileTask != nil ? "profile" : nil,
            openTradesTask != nil ? "open_trades" : nil,
            aquaHistoryTask != nil ? "aqua_history" : nil,
            watchlistsTask != nil ? "watchlists" : nil,
            portfolioMarksTask != nil ? "portfolio_marks" : nil,
            krakenInstrumentTask != nil ? "kraken_instruments" : nil,
            ibkrHealthTask != nil ? "ibkr_health" : nil,
        ].compactMap { $0 }
        let providerOwners = providerRefreshInFlight.isEmpty
            ? [] : ["provider_refreshes=\(providerRefreshInFlight.count)"]
        let positionOwners = aquaPositionSyncTasks.isEmpty
            ? [] : ["position_syncs=\(aquaPositionSyncTasks.count)"]
        let active = owners + providerOwners + positionOwners
        return active.isEmpty ? "none" : active.joined(separator: ",")
    }

    func cachedProfile(
        accessToken: String
    ) -> APIService.CurrentUserResponse? {
        let scope = APIRefreshKey.ownerScope(accessToken: accessToken)
        guard persistedProfile?.ownerScope == scope else { return nil }
        if let profile = persistedProfile?.profile {
            return profile
        }
        return nil
    }

    func freshCachedProfile(
        accessToken: String,
        maximumAge: TimeInterval = 30
    ) -> APIService.CurrentUserResponse? {
        let scope = APIRefreshKey.ownerScope(accessToken: accessToken)
        guard let persistedProfile,
              persistedProfile.ownerScope == scope,
              Date().timeIntervalSince(persistedProfile.savedAt) < maximumAge else {
            return nil
        }
        return persistedProfile.profile
    }

    func revalidateProfile(
        accessToken: String,
        trigger: String
    ) async throws -> APIService.CurrentUserResponse {
        let generation = AuthSessionCoordinator.shared.sessionGeneration
        if let profileTask, profileTaskGeneration == generation {
            print(
                "[AuthState] credentialState=valid profileState=revalidating "
                + "profileSource=cache profileFreshness=stale "
                + "reason=coalesced-\(trigger)"
            )
            let profile = try await profileTask.value
            guard AuthSessionCoordinator.shared.isCurrentSession(generation) else { throw CancellationError() }
            return profile
        }

        let startedAt = Date()
        print(
            "[AuthState] credentialState=valid profileState=revalidating "
            + "profileSource=network profileFreshness=pending "
            + "reason=\(trigger)"
        )
        let task = Task {
            try await APIService.shared.fetchCurrentUser(
                accessToken: accessToken,
                forceRefresh: true
            )
        }
        profileTask = task
        profileTaskGeneration = generation

        do {
            let profile = try await task.value
            guard AuthSessionCoordinator.shared.isCurrentSession(generation) else { throw CancellationError() }
            profileTask = nil
            save(profile, accessToken: accessToken, generation: generation)
            print(
                "[AuthState] credentialState=valid profileState=resolved "
                + "profileSource=network profileFreshness=fresh "
                + "reason=complete-\(trigger) elapsedMs="
                + "\(Int(Date().timeIntervalSince(startedAt) * 1000))"
            )
            return profile
        } catch {
            if profileTaskGeneration == generation { profileTask = nil }
            print(
                "[AuthState] credentialState=valid profileState=stale "
                + "profileSource=cache profileFreshness=stale "
                + "reason=failed-\(trigger) elapsedMs="
                + "\(Int(Date().timeIntervalSince(startedAt) * 1000))"
            )
            throw error
        }
    }

    func foregroundProfile(
        accessToken: String
    ) async throws -> APIService.CurrentUserResponse {
        if profileTask != nil {
            print("[RefreshCoordinator] event=foreground action=coalesced")
            return try await revalidateProfile(
                accessToken: accessToken,
                trigger: "foreground"
            )
        }

        if let lastForegroundCompletion,
           Date().timeIntervalSince(lastForegroundCompletion)
            < foregroundFreshness,
           let cached = cachedProfile(accessToken: accessToken) {
            print("[RefreshCoordinator] event=foreground action=skipped-fresh")
            return cached
        }

        print("[RefreshCoordinator] event=foreground action=start")
        let profile = try await revalidateProfile(
            accessToken: accessToken,
            trigger: "foreground"
        )
        lastForegroundCompletion = Date()
        print("[RefreshCoordinator] event=foreground action=complete")
        return profile
    }

    func openTrades(
        accessToken: String,
        force: Bool = false
    ) async throws -> [LoggedTradeResponse] {
        let revision = LedgerTruthRevision.current
        let generation = valuationGeneration
        let owner = APIRefreshKey.ownerScope(accessToken: accessToken)
        if !force,
           let cached = openTradesCache,
           cached.owner == owner,
           Date().timeIntervalSince(cached.savedAt) < portfolioFreshness {
            return cached.value
        }
        if let inFlight = openTradesTask,
           inFlight.owner == owner {
            let value = try await inFlight.task.value
            try Task.checkCancellation()
            guard revision == LedgerTruthRevision.current, generation == valuationGeneration else { throw CancellationError() }
            return value
        }
        openTradesTask?.task.cancel()
        let task = Task {
            try await APIService.shared.fetchOpenTrades(accessToken: accessToken)
        }
        openTradesTask = (owner, task)
        do {
            let value = try await task.value
            try Task.checkCancellation()
            guard revision == LedgerTruthRevision.current, generation == valuationGeneration else { throw CancellationError() }
            if openTradesTask?.owner == owner {
                openTradesTask = nil
            }
            openTradesCache = (owner, value, Date())
            return value
        } catch {
            guard revision == LedgerTruthRevision.current, generation == valuationGeneration else { throw CancellationError() }
            if openTradesTask?.owner == owner {
                openTradesTask = nil
            }
            throw error
        }
    }

    func cachedBrokerAccounts(accessToken: String, includeInactive: Bool = false) -> [BrokerAccountResponse]? {
        let owner = APIRefreshKey.ownerScope(accessToken: accessToken)
        return (accountSnapshots.cached("\(owner):inactive=\(includeInactive)")
            ?? RetainedAccountSnapshot.read(owner: owner, historical: includeInactive))?.filter { !$0.retiredFundedAccount }
    }

    func brokerAccounts(accessToken: String, force: Bool = false,
                        includeInactive: Bool = false) async throws -> [BrokerAccountResponse] {
        let key = "\(APIRefreshKey.ownerScope(accessToken: accessToken)):inactive=\(includeInactive)"
        return try await accountSnapshots.load(key, force: force, allowRetainedOnFailure: false) {
            let value = try await APIService.shared.fetchBrokerAccounts(accessToken: accessToken, includeInactive: includeInactive).filter { !$0.retiredFundedAccount }
            try Task.checkCancellation()
            RetainedAccountSnapshot.save(value, owner: APIRefreshKey.ownerScope(accessToken: accessToken), historical: includeInactive)
            return value
        }
    }

    func reconcileAquaClosedHistory(
        accessToken: String
    ) async -> Bool {
        let owner = APIRefreshKey.ownerScope(accessToken: accessToken)
        if let retryAfter = aquaHistoryRetryAfter[owner], retryAfter > Date() {
            print("[CalendarHistory] owner=\(owner) action=cooldown")
            return false
        }
        if let inFlight = aquaHistoryTask, inFlight.owner == owner {
            print("[CalendarHistory] owner=\(owner) action=coalesced")
            do {
                try await inFlight.task.value
                return true
            } catch {
                return false
            }
        }

        aquaHistoryTask?.task.cancel()
        let task = Task {
            try await APIService.shared.syncAquaClosedHistory(
                accessToken: accessToken
            )
        }
        aquaHistoryTask = (owner, task)
        print("[CalendarHistory] owner=\(owner) action=start")
        do {
            try await task.value
            if aquaHistoryTask?.owner == owner {
                aquaHistoryTask = nil
            }
            // The same timestamp gate is used as a success cooldown so
            // repeated view/provider refreshes cannot fan out history calls.
            aquaHistoryRetryAfter[owner] = Date().addingTimeInterval(
                aquaHistoryFailureCooldown
            )
            print("[CalendarHistory] owner=\(owner) action=complete")
            return true
        } catch {
            if aquaHistoryTask?.owner == owner {
                aquaHistoryTask = nil
            }
            aquaHistoryRetryAfter[owner] = Date().addingTimeInterval(
                aquaHistoryFailureCooldown
            )
            print(
                "[CalendarHistory] owner=\(owner) action=failed "
                + "cooldownSeconds=\(Int(aquaHistoryFailureCooldown))"
            )
            return false
        }
    }

    func watchlists(
        accessToken: String,
        force: Bool = false
    ) async throws -> [WatchlistResponse] {
        let owner = APIRefreshKey.ownerScope(accessToken: accessToken)
        if !force,
           let cached = watchlistsCache,
           cached.owner == owner,
           Date().timeIntervalSince(cached.savedAt) < watchlistFreshness {
            return cached.value
        }
        if let inFlight = watchlistsTask, inFlight.owner == owner {
            return try await inFlight.task.value
        }
        watchlistsTask?.task.cancel()
        let task = Task {
            try await APIService.shared.fetchWatchlists(accessToken: accessToken)
        }
        watchlistsTask = (owner, task)
        do {
            let value = try await task.value
            try Task.checkCancellation()
            if watchlistsTask?.owner == owner { watchlistsTask = nil }
            watchlistsCache = (owner, value, Date())
            return value
        } catch {
            if watchlistsTask?.owner == owner { watchlistsTask = nil }
            throw error
        }
    }

    private var fullAquaSyncTasks: [String: Task<BrokerSyncResponse, Error>] = [:]
    private var fullAquaSyncGeneration: UInt64 = 0

    func syncAquaAccount(_ payload: MatchTraderSyncRequest, accessToken: String) async throws -> BrokerSyncResponse {
        let owner = APIRefreshKey.ownerScope(accessToken: accessToken)
        let key = "\(owner):\(payload.canonicalAccountId?.uuidString ?? "-"):\(payload.connectionId?.uuidString ?? "-"):\(payload.accountId?.lowercased() ?? "unscoped"):\(payload.broker):\(payload.symbols.sorted().joined(separator: ",")):\(payload.includeEmptyAccounts)"
        let generation = fullAquaSyncGeneration
        if let running = fullAquaSyncTasks[key] {
            let value = try await running.value
            guard generation == fullAquaSyncGeneration else { throw CancellationError() }
            return value
        }
        guard fullAquaSyncTasks.count < 8 else { throw URLError(.resourceUnavailable) }
        let task = Task { try await APIService.shared.performFullSyncMatchTrader(payload, accessToken: accessToken) }
        fullAquaSyncTasks[key] = task
        defer { if generation == fullAquaSyncGeneration { fullAquaSyncTasks.removeValue(forKey: key) } }
        let value = try await task.value
        guard generation == fullAquaSyncGeneration else { throw CancellationError() }
        return value
    }

    func syncAquaPositions(
        _ payload: MatchTraderSyncRequest,
        accessToken: String
    ) async throws -> BrokerSyncResponse {
        let owner = APIRefreshKey.ownerScope(accessToken: accessToken)
        let account = payload.accountId?.lowercased() ?? "portfolio"
        let key = "\(owner):\(account)"
        if let inFlight = aquaPositionSyncTasks[key] {
            print("[AquaPositionSync] scope=\(account) action=coalesced")
            return try await inFlight.value
        }
        let task = Task {
            try await APIService.shared.syncMatchTraderPositions(
                payload,
                accessToken: accessToken
            )
        }
        aquaPositionSyncTasks[key] = task
        do {
            let value = try await task.value
            aquaPositionSyncTasks.removeValue(forKey: key)
            // Closed-history reconciliation has one process-wide owner and
            // never delays the live position response.
            Task { @MainActor [weak self] in
                _ = await self?.reconcileAquaClosedHistory(
                    accessToken: accessToken
                )
            }
            return value
        } catch {
            aquaPositionSyncTasks.removeValue(forKey: key)
            throw error
        }
    }

    func portfolioMarks(
        accessToken: String,
        force: Bool = false
    ) async throws -> PortfolioMarkToMarketResponse {
        let revision = LedgerTruthRevision.current
        let owner = APIRefreshKey.ownerScope(accessToken: accessToken)
        if !force,
           let cached = portfolioMarksCache,
           cached.owner == owner,
           Date().timeIntervalSince(cached.savedAt) < portfolioFreshness {
            print("[MarketMarks] action=cache-hit")
            return cached.value
        }
        if let inFlight = portfolioMarksTask, inFlight.owner == owner {
            print("[MarketMarks] action=coalesced")
            let value = try await inFlight.task.value
            try Task.checkCancellation()
            guard revision == LedgerTruthRevision.current else { throw CancellationError() }
            return value
        }
        let task = Task {
            try await APIService.shared.markOpenTradesToMarket(
                accessToken: accessToken
            )
        }
        portfolioMarksTask = (owner, task)
        do {
            let value = try await task.value
            try Task.checkCancellation()
            guard revision == LedgerTruthRevision.current else { throw CancellationError() }
            if portfolioMarksTask?.owner == owner {
                portfolioMarksTask = nil
            }
            valuationGeneration += 1
            openTradesTask?.task.cancel()
            openTradesTask = nil
            openTradesCache = nil
            portfolioMarksCache = (owner, value, Date())
            return value
        } catch {
            guard revision == LedgerTruthRevision.current else { throw CancellationError() }
            if portfolioMarksTask?.owner == owner {
                portfolioMarksTask = nil
            }
            throw error
        }
    }

    func providerRefreshStatus(provider: String, connectionID: String, accessToken: String,
                               maximumAge: TimeInterval = 90, failureCooldown: TimeInterval = 120) -> String {
        let key = providerRefreshKey(provider: provider, connectionID: connectionID, accessToken: accessToken)
        let success = providerRefreshCompletedAt[key]
        let last = success.map { "Last completed refresh " + $0.formatted(date: .omitted, time: .standard) + ". " } ?? "No completed refresh in this app session. "
        if providerRefreshInFlight.contains(key) { return "Refreshing this account… " + last }
        let next = [success?.addingTimeInterval(maximumAge), providerRefreshFailedAt[key]?.addingTimeInterval(failureCooldown)].compactMap { $0 }.max()
        if let next, next > Date() {
            return last + "Next automatic refresh eligible at " + next.formatted(date: .omitted, time: .standard) + ". Provider observation time is shown above."
        }
        return last + "Ready for refresh. Provider observation time is shown above."
    }

    func beginProviderRefresh(
        provider: String,
        connectionID: String,
        accessToken: String,
        maximumAge: TimeInterval,
        failureCooldown: TimeInterval = 300,
        owner: String,
        reason: String,
        scope: ProviderRefreshScope,
        force: Bool = false
    ) -> Bool {
        let key = providerRefreshKey(
            provider: provider,
            connectionID: connectionID,
            accessToken: accessToken
        )
        let decision = ProviderRefreshPolicy.decision(
            provider: provider,
            scope: scope,
            isInFlight: providerRefreshInFlight.contains(key),
            lastSuccess: providerRefreshCompletedAt[key],
            lastFailure: providerRefreshFailedAt[key],
            maximumAge: maximumAge,
            failureCooldown: failureCooldown,
            force: force
        )
        guard decision == .start else {
            print(
                "[ProviderRefresh] provider=\(provider) "
                + "connection=\(connectionID) owner=\(owner) "
                + "reason=\(reason) action=skipped "
                + "decision=\(String(describing: decision))"
            )
            return false
        }
        providerRefreshInFlight.insert(key)
        print(
            "[ProviderRefresh] provider=\(provider) "
            + "connection=\(connectionID) owner=\(owner) "
            + "reason=\(reason) action=start"
        )
        return true
    }

    func krakenInstruments(
        accessToken: String,
        force: Bool = false
    ) async throws -> KrakenInstrumentUniverseResponse {
        if !force,
           let cached = krakenInstrumentCache,
           Date().timeIntervalSince(cached.savedAt) < krakenInstrumentFreshness {
            print("[InstrumentUniverse] provider=kraken action=cache-hit")
            return cached.value
        }
        if let krakenInstrumentTask {
            print("[InstrumentUniverse] provider=kraken action=coalesced")
            return try await krakenInstrumentTask.value
        }
        let task = Task {
            try await APIService.shared.fetchKrakenInstruments(
                accessToken: accessToken
            )
        }
        krakenInstrumentTask = task
        do {
            let value = try await task.value
            try Task.checkCancellation()
            krakenInstrumentTask = nil
            krakenInstrumentCache = (value, Date())
            return value
        } catch {
            krakenInstrumentTask = nil
            if let cached = krakenInstrumentCache {
                print("[InstrumentUniverse] provider=kraken action=stale-preserved")
                return cached.value
            }
            throw error
        }
    }

    func finishProviderRefresh(
        provider: String,
        connectionID: String,
        accessToken: String,
        success: Bool,
        owner: String,
        reason: String
    ) {
        let key = providerRefreshKey(
            provider: provider,
            connectionID: connectionID,
            accessToken: accessToken
        )
        providerRefreshInFlight.remove(key)
        if success {
            providerRefreshCompletedAt[key] = Date()
            providerRefreshFailedAt.removeValue(forKey: key)
        } else {
            providerRefreshFailedAt[key] = Date()
        }
        print(
            "[ProviderRefresh] provider=\(provider) "
            + "connection=\(connectionID) owner=\(owner) "
            + "reason=\(reason) action="
            + (success ? "complete" : "failed-preserved")
        )
    }

    /// Runtime entry is process-scoped on purpose. It survives SwiftUI root
    /// reconstruction and short backgrounding, but a genuine cold launch
    /// creates a new coordinator and therefore still requires explicit entry.
    func enterRuntime() {
        runtimeEntered = true
        backgroundedAt = nil
    }

    func recordBackground(at date: Date = Date()) {
        guard runtimeEntered else { return }
        backgroundedAt = date
        suspendUIWorkForBackground()
    }

    /// Cancels request work owned by foreground UI surfaces while preserving
    /// last-known-good caches and broker state for a controlled resume.
    /// Explicit broker synchronization is not started or reconfigured here.
    private func suspendUIWorkForBackground() {
        profileTask?.cancel()
        profileTask = nil
        profileTaskGeneration = nil
        openTradesTask?.task.cancel()
        openTradesTask = nil
        watchlistsTask?.task.cancel()
        watchlistsTask = nil
        portfolioMarksTask?.task.cancel()
        portfolioMarksTask = nil
        krakenInstrumentTask?.cancel()
        krakenInstrumentTask = nil
        ibkrHealthTask?.task.cancel()
        ibkrHealthTask = nil
        valuationGeneration += 1
        print("[RefreshCoordinator] event=background action=cancel-ui-work")
    }

    func shouldResumeRuntime(at date: Date = Date()) -> Bool {
        guard runtimeEntered else { return false }
        guard let backgroundedAt else { return true }
        if date.timeIntervalSince(backgroundedAt) <= runtimeInactivityLimit {
            self.backgroundedAt = nil
            return true
        }
        runtimeEntered = false
        self.backgroundedAt = nil
        return false
    }

    func leaveRuntime() {
        runtimeEntered = false
        backgroundedAt = nil
    }

    func clear() {
        fullAquaSyncGeneration &+= 1
        fullAquaSyncTasks.values.forEach { $0.cancel() }
        fullAquaSyncTasks.removeAll()
        RetainedAccountSnapshot.clear()
        ibkrHealthTask?.task.cancel()
        ibkrHealthTask = nil
        ibkrHealthCache = nil
        profileTask?.cancel()
        profileTask = nil
        persistedProfile = nil
        lastForegroundCompletion = nil
        openTradesTask?.task.cancel()
        aquaHistoryTask?.task.cancel()
        watchlistsTask?.task.cancel()
        portfolioMarksTask?.task.cancel()
        krakenInstrumentTask?.cancel()
        for task in aquaPositionSyncTasks.values { task.cancel() }
        openTradesTask = nil
        aquaHistoryTask = nil
        watchlistsTask = nil
        portfolioMarksTask = nil
        krakenInstrumentTask = nil
        krakenInstrumentCache = nil
        openTradesCache = nil
        accountSnapshots.clear()
        aquaHistoryRetryAfter.removeAll()
        watchlistsCache = nil
        portfolioMarksCache = nil
        aquaPositionSyncTasks.removeAll()
        providerRefreshCompletedAt.removeAll()
        providerRefreshFailedAt.removeAll()
        providerRefreshInFlight.removeAll()
        leaveRuntime()
        UserDefaults.standard.removeObject(forKey: profileKey)
    }

    private func save(
        _ profile: APIService.CurrentUserResponse,
        accessToken: String,
        generation: UInt64
    ) {
        let value = PersistedProfile(
            ownerScope: APIRefreshKey.ownerScope(accessToken: accessToken),
            profile: profile,
            savedAt: Date()
        )
        persistedProfile = value
        AuthSessionCoordinator.shared.publishCapabilityProfile(profile, generation: generation)
        if let data = try? JSONEncoder().encode(value) {
            UserDefaults.standard.set(data, forKey: profileKey)
        }
    }

    private func providerRefreshKey(
        provider: String,
        connectionID: String,
        accessToken: String
    ) -> String {
        let owner = APIRefreshKey.ownerScope(accessToken: accessToken)
        return "\(owner):\(provider.lowercased()):\(connectionID.lowercased())"
    }
}
