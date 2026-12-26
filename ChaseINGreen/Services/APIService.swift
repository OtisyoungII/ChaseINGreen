//
//  APIService.swift
//  ChaseINGreen
//  by: Otis Young
//

import Foundation
import OSLog

final class APIService {
    static let shared = APIService()

    // Share the authentication and retry path below, without queuing market
    // snapshots behind account requests or persisting private catalog data.
    private static let movementSession: URLSession = {
        let config = URLSessionConfiguration.ephemeral
        config.urlCache = nil
        config.httpCookieStorage = nil
        config.httpMaximumConnectionsPerHost = 4
        return URLSession(configuration: config)
    }()
    
    func runTraderOS(
        symbol: String,
        direction: String? = nil,
        broker: String? = nil,
        accountKey: String? = nil,
        connectionID: String? = nil,
        providerSymbol: String? = nil,
        currentBrokerPrice: Double? = nil,
        useIBKRQuote: Bool = false,
        useMatchTraderQuote: Bool = false,
        ibkrBaseURL: String? = nil,
        includeMatchTraderTimeframes: Bool = true,
        matchTraderConnectionID: String? = nil,
        matchTraderAccountID: String? = nil,
        startingBalance: Double? = nil,
        currentBalance: Double? = nil,
        targetBalance: Double? = nil,
        averageDailyProfit: Double? = nil,
        
        accessToken: String
    ) async throws -> TraderOSResponse {
        let payload = TraderOSRequest(
            symbol: symbol,
            direction: direction,
            broker: broker,
            accountKey: accountKey,
            connectionID: connectionID,
            providerSymbol: providerSymbol,
            currentBrokerPrice: currentBrokerPrice,
            useIbkrQuote: useIBKRQuote,
            useMatchTraderQuote: useMatchTraderQuote,
            ibkrBaseUrl: ibkrBaseURL,
            matchTraderConnectionId: matchTraderConnectionID,
            matchTraderAccountId: matchTraderAccountID,
            includeMatchTraderTimeframes: includeMatchTraderTimeframes,
            startingBalance: startingBalance,
            currentBalance: currentBalance,
            targetBalance: targetBalance,
            averageDailyProfit: averageDailyProfit
        )

        let body = try encoder.encode(payload)

        let data = try await sendRequest(
            path: "/trader-os/run",
            method: "POST",
            accessToken: accessToken,
            body: body,
            label: "runTraderOS"
        )

        return try decoder.decode(TraderOSResponse.self, from: data)
    }
    
    func fetchPositionSize(
        symbol: String,
        broker: String? = nil,
        accountKey: String? = nil,

        accountBalance: Double? = nil,
        accountEquity: Double? = nil,
        buyingPower: Double? = nil,

        bestProbability: Int? = nil,
        riskScore: Int? = nil,
        sizeProfile: String? = nil,

        pdtSensitive: Bool = false,
        propFirm: Bool = false,
        side: String? = nil,
        currentPrice: Double? = nil,
        entryPrice: Double? = nil,
        stopPrice: Double? = nil,
        targetPrice: Double? = nil,
        existingPositionSize: Double? = nil,
        existingPositionValue: Double? = nil,
        currentOpenPnl: Double? = nil,

        accessToken: String
    ) async throws -> PositionSizeResponse {

        let payload = PositionSizeRequest(
            symbol: symbol,
            broker: broker,
            accountKey: accountKey,
            accountBalance: accountBalance,
            accountEquity: accountEquity,
            buyingPower: buyingPower,
            bestProbability: bestProbability,
            riskScore: riskScore,
            sizeProfile: sizeProfile,
            pdtSensitive: pdtSensitive,
            propFirm: propFirm,
            side: side,
            currentPrice: currentPrice,
            entryPrice: entryPrice,
            stopPrice: stopPrice,
            targetPrice: targetPrice,
            existingPositionSize: existingPositionSize,
            existingPositionValue: existingPositionValue,
            currentOpenPnl: currentOpenPnl
        )

        let body = try encoder.encode(payload)

        let data = try await sendRequest(
            path: "/position-size/recommend",
            method: "POST",
            accessToken: accessToken,
            body: body,
            label: "fetchPositionSize"
        )
        if let json = String(data: data, encoding: .utf8) {
            print("📦 Position Size JSON")
            print(json)
        }

        return try decoder.decode(PositionSizeResponse.self, from: data)
    }
    func fetchTradingWorkspace(
        symbol: String,
        direction: String? = nil,
        broker: String? = nil,
        accountKey: String? = nil,
        connectionID: String? = nil,
        providerSymbol: String? = nil,
        currentBrokerPrice: Double? = nil,
        useIBKRQuote: Bool = false,
        useMatchTraderQuote: Bool = false,
        ibkrBaseURL: String? = nil,
        includeMatchTraderTimeframes: Bool = true,
        matchTraderConnectionID: String? = nil,
        matchTraderAccountID: String? = nil,
        startingBalance: Double? = nil,
        currentBalance: Double? = nil,
        targetBalance: Double? = nil,
        averageDailyProfit: Double? = nil,
        accessToken: String
    ) async throws -> TradingWorkspaceResponse {
        let traderOS = try await runTraderOS(
            symbol: symbol,
            direction: direction,
            broker: broker,
            accountKey: accountKey,
            connectionID: connectionID,
            providerSymbol: providerSymbol,
            currentBrokerPrice: currentBrokerPrice,
            useIBKRQuote: useIBKRQuote,
            useMatchTraderQuote: useMatchTraderQuote,
            ibkrBaseURL: ibkrBaseURL,
            includeMatchTraderTimeframes: includeMatchTraderTimeframes,
            matchTraderConnectionID: matchTraderConnectionID,
            matchTraderAccountID: matchTraderAccountID,
            startingBalance: startingBalance,
            currentBalance: currentBalance,
            targetBalance: targetBalance,
            averageDailyProfit: averageDailyProfit,
            accessToken: accessToken
        )

        return TradingWorkspaceResponse(
            traderOS: traderOS,
            calendar: nil,
            openTrades: nil,
            brokerAccounts: nil,
            tradeStats: nil,
            status: traderOS.status,
            tone: traderOS.tone,
            headline: traderOS.headline,
            summary: traderOS.summary
        )
    }

    func analyzeTradeReview(
        tradeId: UUID,
        accessToken: String
    ) async throws -> TradeReviewAnalyzeResponse {
        let body = try encoder.encode(
            TradeReviewAnalyzeRequest(
                tradeId: tradeId.uuidString,
                accountKey: nil
            ))

        let data = try await sendRequest(
            path: "/trade-review/analyze",
            method: "POST",
            accessToken: accessToken,
            body: body,
            label: "analyzeTradeReview"
        )

        return try decoder.decode(TradeReviewAnalyzeResponse.self, from: data)
    }
    func fetchMLInsights(
        accountKey: String? = nil,
        broker: String? = nil,
        symbol: String? = nil,
        accessToken: String
    ) async throws -> MLInsightsResponse {
        let body = try encoder.encode(
            MLInsightsRequest(
                accountKey: accountKey,
                broker: broker,
                symbol: symbol,
                scope: accountKey == nil ? "all" : "account"
            )
        )

        let data = try await sendRequest(
            path: "/ml-insights/analyze",
            method: "POST",
            accessToken: accessToken,
            body: body,
            label: "fetchMLInsights"
        )

        return try decoder.decode(MLInsightsResponse.self, from: data)
    }

    func fetchTradingCalendar(
        startDate: String? = nil,
        endDate: String? = nil,
        accountKey: String? = nil,
        timezone: String = TimeZone.autoupdatingCurrent.identifier,
        accessToken: String
    ) async throws -> TradingCalendarResponse {
        var components = URLComponents()
        components.queryItems = [
            URLQueryItem(name: "timezone", value: timezone),
            startDate.map {
                URLQueryItem(name: "start_date", value: $0)
            },
            endDate.map {
                URLQueryItem(name: "end_date", value: $0)
            },
            accountKey.map {
                URLQueryItem(name: "account_key", value: $0)
            }
        ]
        .compactMap { $0 }

        let query = components.percentEncodedQuery
        let path = query.map {
            "/trading-calendar?\($0)"
        } ?? "/trading-calendar"

        let data = try await sendRequest(
            path: path,
            method: "GET",
            accessToken: accessToken,
            label: "fetchTradingCalendar"
        )

        do {
            return try decoder.decode(TradingCalendarResponse.self, from: data)
        } catch {
            #if DEBUG
            print("[Calendar] stage=decode scope=summary error=\(error)")
            #endif
            throw error
        }
    }

    func syncAquaClosedHistory(
        accessToken: String
    ) async throws {
        let body = try JSONSerialization.data(
            withJSONObject: [
                "broker": "Aqua Funding"
            ]
        )

        _ = try await sendRequest(
            path: "/match-trader/history/sync",
            method: "POST",
            accessToken: accessToken,
            body: body,
            label: "syncAquaClosedHistory"
        )
    }

    func fetchTradeJournals(accessToken: String) async throws -> [TradeJournalResponse] {
        let data = try await sendRequest(
            path: "/trade-journal",
            method: "GET",
            accessToken: accessToken,
            label: "fetchTradeJournals"
        )

        return try decoder.decode([TradeJournalResponse].self, from: data)
    }

    func createTradeJournal(
        _ payload: TradeJournalCreateRequest,
        accessToken: String
    ) async throws -> TradeJournalResponse {
        let body = try encoder.encode(payload)

        let data = try await sendRequest(
            path: "/trade-journal",
            method: "POST",
            accessToken: accessToken,
            body: body,
            label: "createTradeJournal"
        )

        return try decoder.decode(TradeJournalResponse.self, from: data)
    }

    func updateTradeJournal(
        id: UUID,
        notes: String?,
        accessToken: String
    ) async throws -> TradeJournalResponse {
        let body = try encoder.encode(
            TradeJournalUpdateRequest(notes: notes)
        )

        let data = try await sendRequest(
            path: "/trade-journal/\(id.uuidString)",
            method: "PATCH",
            accessToken: accessToken,
            body: body,
            label: "updateTradeJournal"
        )

        return try decoder.decode(TradeJournalResponse.self, from: data)
    }
    func fetchTradingCalendarDay(
        tradeDate: String,
        accountKey: String? = nil,
        timezone: String = TimeZone.autoupdatingCurrent.identifier,
        accessToken: String
    ) async throws -> TradingCalendarDayDetailResponse {
        let encodedDate = tradeDate.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? tradeDate

        var query = URLComponents()
        query.queryItems = [URLQueryItem(name: "timezone", value: timezone)]
            + (accountKey.map { [URLQueryItem(name: "account_key", value: $0)] } ?? [])
        let suffix = query.percentEncodedQuery.map { "?" + $0 } ?? ""
        let data = try await sendRequest(
            path: "/trading-calendar/day/\(encodedDate)\(suffix)",
            method: "GET",
            accessToken: accessToken,
            label: "fetchTradingCalendarDay"
        )

        do {
            return try decoder.decode(TradingCalendarDayDetailResponse.self, from: data)
        } catch {
            #if DEBUG
            print("[Calendar] stage=decode scope=day date=\(tradeDate) error=\(error)")
            #endif
            throw error
        }
    }
    func fetchTradeOpportunity(
        symbol: String,
        direction: String? = nil,
        broker: String? = nil,
        accountKey: String? = nil,
        connectionID: String? = nil,
        providerSymbol: String? = nil,
        startingBalance: Double? = nil,
        currentBalance: Double? = nil,
        targetBalance: Double? = nil,
        averageDailyProfit: Double? = nil,
        accessToken: String
    ) async throws -> TradeOpportunityResponse {
        let payload = TradeOpportunityRequest(
            symbol: symbol,
            direction: direction,
            broker: broker,
            accountKey: accountKey,
            connectionID: connectionID,
            providerSymbol: providerSymbol,
            startingBalance: startingBalance,
            currentBalance: currentBalance,
            targetBalance: targetBalance,
            averageDailyProfit: averageDailyProfit
        )

        let body = try encoder.encode(payload)

        let data = try await sendRequest(
            path: "/trade-opportunities/analyze",
            method: "POST",
            accessToken: accessToken,
            body: body,
            label: "fetchTradeOpportunity"
        )

        let decoded = try decoder.decode(TradeOpportunityAPIResponse.self, from: data)
        return decoded.opportunity
    }

    private let baseURL: String
    private let decoder = JSONDecoder()
    private let encoder = JSONEncoder()


    private var quoteCache: [String: CachedQuote] = [:]
    private let quoteCacheLock = NSLock()
    private var quoteRequestsInFlight: [String: InFlightQuoteRequest] = [:]
    private let quoteCacheSeconds: TimeInterval = 15
    private let quoteCacheLimit = 256
    private var candleCache: [String: CachedCandles] = [:]
    private let candleCacheLock = NSLock()
    private let candleCacheSeconds: TimeInterval = 30
    private let candleCacheLimit = 192
    private var currentUserCache: CachedCurrentUser?
    private let currentUserCacheLock = NSLock()
    private let currentUserCacheSeconds: TimeInterval = 5

    private init() {
        guard let url = Bundle.main.object(forInfoDictionaryKey: "APIBaseURL") as? String,
              !url.isEmpty else {
            fatalError("Missing APIBaseURL in Info.plist")
        }

        self.baseURL = url.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        print("🛰️ APIService baseURL = \(baseURL)")
    }

    func fetchAdminDashboard(accessToken: String) async throws -> AdminDashboardResponse {
        let data = try await sendRequest(
            path: "/admin/dashboard",
            method: "GET",
            accessToken: accessToken,
            label: "fetchAdminDashboard"
        )

        return try decoder.decode(AdminDashboardResponse.self, from: data)
    }

    func fetchAdminUsers(accessToken: String) async throws -> [AdminUserResponse] {
        let data = try await sendRequest(
            path: "/admin/users",
            method: "GET",
            accessToken: accessToken,
            label: "fetchAdminUsers"
        )

        return try decoder.decode([AdminUserResponse].self, from: data)
    }
    func fetchCurrentUser(
        accessToken: String,
        forceRefresh: Bool = false
    ) async throws -> CurrentUserResponse {
        if !forceRefresh,
           let cached = currentUserCacheLock.withLock({ currentUserCache }),
           cached.accessToken == accessToken,
           Date().timeIntervalSince(cached.savedAt) < currentUserCacheSeconds {
            return cached.user
        }

        let data = try await sendRequest(
            path: "/me",
            method: "GET",
            accessToken: accessToken,
            label: "fetchCurrentUser"
        )

        let user = try decoder.decode(CurrentUserResponse.self, from: data)
        currentUserCacheLock.withLock {
            currentUserCache = CachedCurrentUser(
                accessToken: accessToken,
                user: user,
                savedAt: Date()
            )
        }
        return user
    }

    func deleteCurrentUserAccount(
        accessToken: String
    ) async throws -> AccountDeletionResponse {
        let data = try await sendRequest(
            path: "/me",
            method: "DELETE",
            accessToken: accessToken,
            label: "deleteCurrentUserAccount"
        )
        return try decoder.decode(AccountDeletionResponse.self, from: data)
    }

    func adminAccessHistory(userId: UUID, accessToken: String) async throws -> AdminAccessHistory {
        let data = try await sendRequest(path: "/admin/users/\(userId.uuidString)/access-history",
            method: "GET", accessToken: accessToken, label: "adminAccessHistory")
        return try decoder.decode(AdminAccessHistory.self, from: data)
    }

    func updateAdminUser(
        userId: UUID,
        payload: AdminUserUpdateRequest,
        accessToken: String
    ) async throws -> AdminUserResponse {
        let body = try encoder.encode(payload)

        let data = try await sendRequest(
            path: "/admin/users/\(userId.uuidString)",
            method: "PATCH",
            accessToken: accessToken,
            body: body,
            label: "updateAdminUser"
        )

        return try decoder.decode(AdminUserResponse.self, from: data)
    }
    func updateWatchlist(
        watchlistId: UUID,
        payload: WatchlistUpdateRequest,
        accessToken: String
    ) async throws -> WatchlistResponse {
        let body = try encoder.encode(payload)

        let data = try await sendRequest(
            path: "/watchlists/\(watchlistId.uuidString)",
            method: "PATCH",
            accessToken: accessToken,
            body: body,
            label: "updateWatchlist"
        )

        return try decoder.decode(WatchlistResponse.self, from: data)
    }

    func fetchWatchlists(accessToken: String) async throws -> [WatchlistResponse] {
        let data = try await sendRequest(
            path: "/watchlists",
            method: "GET",
            accessToken: accessToken,
            label: "fetchWatchlists"
        )

        return try decoder.decode([WatchlistResponse].self, from: data)
    }

    func createWatchlist(
        _ payload: WatchlistCreateRequest,
        accessToken: String
    ) async throws -> WatchlistResponse {
        let body = try encoder.encode(payload)

        let data = try await sendRequest(
            path: "/watchlists",
            method: "POST",
            accessToken: accessToken,
            body: body,
            label: "createWatchlist"
        )

        return try decoder.decode(WatchlistResponse.self, from: data)
    }
    
    
    func deleteWatchlist(
        watchlistId: UUID,
        accessToken: String
    ) async throws {
        _ = try await sendRequest(
            path: "/watchlists/\(watchlistId.uuidString.lowercased())",
            method: "DELETE",
            accessToken: accessToken,
            label: "deleteWatchlist"
        )
    }
    
    
    func fetchHealth(accessToken: String? = nil) async throws -> SetupHealthResponse {
        let data = try await sendRequest(path: "/health", method: "GET", accessToken: accessToken, label: "fetchHealth")
        return try decoder.decode(SetupHealthResponse.self, from: data)
    }

    func fetchSetup(for ticker: String, accessToken: String? = nil) async throws -> SetupResponse {
        let data = try await sendRequest(path: "/setups/\(ticker.uppercased())", method: "GET", accessToken: accessToken, label: "fetchSetup")
        return try decoder.decode(SetupResponse.self, from: data)
    }

    func updateTrade(
        tradeId: UUID,
        symbol: String? = nil,
        direction: String? = nil,
        entryPrice: Double? = nil,
        openedAt: String? = nil,
        currentPrice: Double? = nil,
        stopLoss: Double? = nil,
        clearStopLoss: Bool = false,
        takeProfit: Double? = nil,
        clearTakeProfit: Bool = false,
        quantity: Double? = nil,
        accountSize: Double? = nil,
        platform: String? = nil,
        brokerAccountId: String? = nil,
        brokerAccountName: String? = nil,
        brokerAccountNumberLast4: String? = nil,
        accountGroupKey: String? = nil,
        parentTradeGroupId: String? = nil,
        maxDailyLossAllowed: Double? = nil,
        maxTotalLossAllowed: Double? = nil,
        payoutTarget: Double? = nil,
        notes: String? = nil,
        accessToken: String? = nil
    ) async throws -> LoggedTradeResponse {
        let payload = LoggedTradeUpdateRequest(
            symbol: symbol,
            direction: direction,
            entryPrice: entryPrice,
            openedAt: openedAt,
            currentPrice: currentPrice,
            stopLoss: stopLoss,
            clearStopLoss: clearStopLoss,
            takeProfit: takeProfit,
            clearTakeProfit: clearTakeProfit,
            quantity: quantity,
            accountSize: accountSize,
            platform: platform,
            brokerAccountId: brokerAccountId,
            brokerAccountName: brokerAccountName,
            brokerAccountNumberLast4: brokerAccountNumberLast4,
            accountGroupKey: accountGroupKey,
            parentTradeGroupId: parentTradeGroupId,
            maxDailyLossAllowed: maxDailyLossAllowed,
            maxTotalLossAllowed: maxTotalLossAllowed,
            payoutTarget: payoutTarget,
            notes: notes
        )

        let body = try encoder.encode(payload)

        let data = try await sendRequest(
            path: "/trades/\(tradeId.uuidString)",
            method: "PATCH",
            accessToken: accessToken,
            body: body,
            label: "updateTrade"
        )

        return try decoder.decode(LoggedTradeResponse.self, from: data)
    }
    
    
    func fetchMarketCandles(
        for symbol: String,
        timeframe: String,
        provider: String? = nil,
        accountId: String? = nil,
        connectionID: String? = nil,
        instrumentID: String? = nil,
        accessToken: String
    ) async throws -> [MarketCandle] {
        let canonicalSymbol = instrumentID ?? (accountId != nil ? symbol : WatchSymbol.marketIdentity(
            symbol: symbol,
            provider: provider,
            accountId: accountId
        ).canonicalSymbol)
        let providerKey = provider?.lowercased() ?? "public"
        let accountKey = accountId?.lowercased() ?? "global"
        let timeframeKey = timeframe.lowercased()
        let owner = APIRefreshKey.ownerScope(accessToken: accessToken)
        let scope = "\(owner)|\(connectionID ?? "")|\(instrumentID ?? "")"
        let cacheKey = "\(scope)|\(providerKey)|\(accountKey)|\(timeframeKey)|\(canonicalSymbol)"
        if let cached = candleCacheLock.withLock({ candleCache[cacheKey] }),
           Date().timeIntervalSince(cached.savedAt) < candleCacheSeconds {
            #if DEBUG
            print(
                "[MarketCandles] canonical=\(canonicalSymbol) timeframe=\(timeframeKey) "
                + "decodedCount=\(cached.candles.count) cache=true"
            )
            #endif
            return cached.candles
        }

        let encodedSymbol = canonicalSymbol.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? canonicalSymbol
        let encodedTimeframe = timeframe.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? timeframe

        var query = ["timeframe=\(encodedTimeframe)"]
        for (key, value) in [("connection_id", connectionID), ("instrument_id", instrumentID)] {
            if let value, let encoded = value.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) {
                query.append("\(key)=\(encoded)")
            }
        }
        if let provider,
           let encoded = provider.addingPercentEncoding(
               withAllowedCharacters: .urlQueryAllowed
           ) {
            query.append("provider=\(encoded)")
        }
        if let accountId,
           let encoded = accountId.addingPercentEncoding(
               withAllowedCharacters: .urlQueryAllowed
           ) {
            query.append("account_id=\(encoded)")
        }

        let data = try await sendRequest(
            path: "/market/candles/\(encodedSymbol)?\(query.joined(separator: "&"))",
            method: "GET",
            accessToken: accessToken,
            label: "fetchMarketCandles"
        )

        do {
            let candles = try decoder.decode([MarketCandle].self, from: data)
            candleCacheLock.withLock {
                candleCache[cacheKey] = CachedCandles(candles: candles, savedAt: Date())
                let overflow = candleCache.count - candleCacheLimit
                if overflow > 0 {
                    for key in candleCache
                        .sorted(by: { $0.value.savedAt < $1.value.savedAt })
                        .prefix(overflow)
                        .map(\.key) {
                        candleCache.removeValue(forKey: key)
                    }
                }
            }
            #if DEBUG
            print(
                "[MarketCandles] canonical=\(canonicalSymbol) timeframe=\(timeframeKey) "
                + "decodedCount=\(candles.count) cache=false"
            )
            #endif
            return candles
        } catch {
            #if DEBUG
            print("[MarketData] stage=decode type=candles symbol=\(canonicalSymbol) timeframe=\(timeframeKey) error=\(error)")
            #endif
            throw error
        }
    }
    
    func fetchPreTradeContext(
        _ payload: PreTradeContextRequest,
        accessToken: String
    ) async throws -> PreTradeContextResponse {
        let body = try encoder.encode(payload)

        let data = try await sendRequest(
            path: "/pre-trade/context",
            method: "POST",
            accessToken: accessToken,
            body: body,
            label: "fetchPreTradeContext"
        )

        return try decoder.decode(PreTradeContextResponse.self, from: data)
    }
    
    func updateBrokerPrice(
        tradeId: UUID,
        currentPrice: Double,
        notes: String? = nil,
        accessToken: String? = nil
    ) async throws -> LoggedTradeResponse {
        let body = try encoder.encode(
            BrokerPriceUpdateRequest(
                currentPrice: currentPrice,
                notes: notes
            )
        )

        let data = try await sendRequest(
            path: "/trades/\(tradeId.uuidString)/broker-price",
            method: "POST",
            accessToken: accessToken,
            body: body,
            label: "updateBrokerPrice"
        )

        return try decoder.decode(LoggedTradeResponse.self, from: data)
    }
    func fetchBrokerAccounts(
        accessToken: String,
        includeInactive: Bool = false
    ) async throws -> [BrokerAccountResponse] {
        let data = try await sendRequest(
            path: "/broker-accounts?include_inactive=\(includeInactive)",
            method: "GET",
            accessToken: accessToken,
            label: "fetchBrokerAccounts"
        )

        return try decoder.decode([BrokerAccountResponse].self, from: data)
    }

    func associateManualTrade(tradeId: UUID, accountId: UUID, accessToken: String) async throws -> LoggedTradeResponse {
        let body = try encoder.encode(["canonical_account_id": accountId.uuidString.lowercased()])
        let data = try await sendRequest(path: "/trades/\(tradeId.uuidString)", method: "PATCH",
                                         accessToken: accessToken, body: body, label: "associateManualTrade")
        return try decoder.decode(LoggedTradeResponse.self, from: data)
    }

    func manualSyncBrokerAccount(
        _ payload: BrokerAccountUpsertRequest,
        accessToken: String
    ) async throws -> BrokerAccountResponse {
        let body = try encoder.encode(payload)

        let data = try await sendRequest(
            path: "/broker-accounts/manual-sync",
            method: "POST",
            accessToken: accessToken,
            body: body,
            label: "manualSyncBrokerAccount"
        )

        return try decoder.decode(BrokerAccountResponse.self, from: data)
    }

    func deleteBrokerAccount(
        accountId: UUID,
        accessToken: String
    ) async throws {
        _ = try await sendRequest(
            path: "/broker-accounts/\(accountId.uuidString)",
            method: "DELETE",
            accessToken: accessToken,
            label: "deleteBrokerAccount"
        )
    }

    func updateBrokerAccountParticipation(
        accountId: UUID,
        state: String,
        accessToken: String
    ) async throws -> BrokerAccountResponse {
        let body = try encoder.encode(["participation_state": state])
        let data = try await sendRequest(
            path: "/broker-accounts/\(accountId.uuidString)/participation",
            method: "PATCH",
            accessToken: accessToken,
            body: body,
            label: "updateBrokerAccountParticipation"
        )
        return try decoder.decode(BrokerAccountResponse.self, from: data)
    }

    struct ManualExitPreview: Decodable {
        let quantity: Double
        let exit_price: Double
        let gross_pnl: Double?
        let known_costs: Double
        let net_pnl: Double?
    }

    func previewManualExit(tradeId: UUID, price: Double, quantity: Double?, accessToken: String) async throws -> ManualExitPreview {
        var values = ["exit_price": price]
        if let quantity { values["quantity"] = quantity }
        let data = try await sendRequest(path: "/trades/\(tradeId.uuidString)/exit-preview", method: "POST", accessToken: accessToken, body: try encoder.encode(values), label: "previewManualExit")
        return try decoder.decode(ManualExitPreview.self, from: data)
    }

    func confirmHistoricalExit(tradeId: UUID, price: Double, accountId: UUID?, accessToken: String) async throws {
        struct Confirmation: Encodable { let exit_price: Double; let canonical_account_id: UUID?; let exit_price_confirmed = true }
        _ = try await sendRequest(path: "/trades/\(tradeId.uuidString)/correction", method: "PATCH", accessToken: accessToken, body: try encoder.encode(Confirmation(exit_price: price, canonical_account_id: accountId)), label: "confirmHistoricalExit")
    }

    func reduceTrade(
        tradeId: UUID,
        newQuantity: Double,
        exitPriceConfirmed: Bool = false,
        currentPrice: Double? = nil,
        notes: String? = nil,
        accessToken: String? = nil
    ) async throws -> LoggedTradeResponse {
        let body = try encoder.encode(
            TradeReduceRequest(
                exitPriceConfirmed: exitPriceConfirmed,
                newQuantity: newQuantity,
                currentPrice: currentPrice,
                notes: notes
            )
        )

        let data = try await sendRequest(
            path: "/trades/\(tradeId.uuidString)/reduce",
            method: "POST",
            accessToken: accessToken,
            body: body,
            label: "reduceTrade"
        )

        return try decoder.decode(LoggedTradeResponse.self, from: data)
    }

    func addToTrade(
        tradeId: UUID,
        addQuantity: Double,
        currentPrice: Double? = nil,
        notes: String? = nil,
        accessToken: String? = nil
    ) async throws -> LoggedTradeResponse {
        let body = try encoder.encode(
            TradeAddRequest(
                addQuantity: addQuantity,
                currentPrice: currentPrice,
                notes: notes
            )
        )

        let data = try await sendRequest(
            path: "/trades/\(tradeId.uuidString)/add",
            method: "POST",
            accessToken: accessToken,
            body: body,
            label: "addToTrade"
        )

        return try decoder.decode(LoggedTradeResponse.self, from: data)
    }

    func closeTrade(
        tradeId: UUID,
        exitPrice: Double?,
        closeReason: String? = "manual_close",
        notes: String? = nil,
        exitPriceConfirmed: Bool = false,
        closeSource: String? = "user",
        closeConfidence: String? = "unconfirmed",
        accessToken: String? = nil
    ) async throws -> LoggedTradeResponse {
        let body = try encoder.encode(
            TradeCloseRequest(
                exitPrice: exitPrice,
                closeReason: closeReason,
                closeSource: closeSource,
                closeConfidence: closeConfidence,
                exitPriceConfirmed: exitPriceConfirmed,
                notes: notes
            )
        )

        let data = try await sendRequest(
            path: "/trades/\(tradeId.uuidString)/close",
            method: "POST",
            accessToken: accessToken,
            body: body,
            label: "closeTrade"
        )

        return try decoder.decode(LoggedTradeResponse.self, from: data)
    }
    func createTrade(_ payload: LoggedTradeCreateRequest, accessToken: String? = nil) async throws -> LoggedTradeResponse {
        let body = try encoder.encode(payload)
        let data = try await sendRequest(path: "/trades", method: "POST", accessToken: accessToken, body: body, label: "createTrade")
        return try decoder.decode(LoggedTradeResponse.self, from: data)
    }

    func createTradeLog(_ payload: TradeLogCreateRequest, accessToken: String? = nil) async throws -> TradeToolsLogResponse {
        let body = try encoder.encode(payload)
        let data = try await sendRequest(path: "/trade-tools/log", method: "POST", accessToken: accessToken, body: body, label: "createTradeLog")
        return try decoder.decode(TradeToolsLogResponse.self, from: data)
    }

    func fetchOpenTrades(accessToken: String? = nil) async throws -> [LoggedTradeResponse] {
        let data = try await sendRequest(path: "/trades/open", method: "GET", accessToken: accessToken, label: "fetchOpenTrades")
        return try decoder.decode([LoggedTradeResponse].self, from: data)
    }

    func markOpenTradesToMarket(
        accessToken: String
    ) async throws -> PortfolioMarkToMarketResponse {
        let data = try await sendRequest(
            path: "/trades/open/marks",
            method: "POST",
            accessToken: accessToken,
            label: "markOpenTradesToMarket"
        )
        return try decoder.decode(
            PortfolioMarkToMarketResponse.self,
            from: data
        )
    }

    func fetchRecentTrades(limit: Int = 50, accessToken: String? = nil) async throws -> [LoggedTradeResponse] {
        let safeLimit = max(1, min(limit, 250))
        let data = try await sendRequest(path: "/trades/recent?limit=\(safeLimit)", method: "GET", accessToken: accessToken, label: "fetchRecentTrades")
        return try decoder.decode([LoggedTradeResponse].self, from: data)
    }

    func fetchClosedTrades(limit: Int = 50, accessToken: String? = nil) async throws -> [LoggedTradeResponse] {
        let safeLimit = max(1, min(limit, 250))
        let data = try await sendRequest(path: "/trades/closed?limit=\(safeLimit)", method: "GET", accessToken: accessToken, label: "fetchClosedTrades")
        return try decoder.decode([LoggedTradeResponse].self, from: data)
    }

    func fetchTradeStats(accessToken: String? = nil) async throws -> TradeStatsSummaryResponse {
        let data = try await sendRequest(
            path: "/trade-stats/summary",
            method: "GET",
            accessToken: accessToken,
            label: "fetchTradeStats"
        )

        return try decoder.decode(TradeStatsSummaryResponse.self, from: data)
    }
    
    

    func fetchQuote(
        for symbol: String,
        provider: String? = nil,
        accountId: String? = nil,
        connectionID: String? = nil,
        instrumentID: String? = nil,
        accessToken: String? = nil,
        freshness: String = "normal",
        forceRefresh: Bool = false
    ) async throws -> QuoteResponse {
        let cleanedSymbol = symbol
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .uppercased()
        let requestSymbol = instrumentID ?? (accountId != nil ? cleanedSymbol : WatchSymbol.marketIdentity(
            symbol: cleanedSymbol,
            provider: provider,
            accountId: accountId
        ).canonicalSymbol)
        let providerKey = provider?
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased() ?? "public"
        let accountKey = accountId?
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased() ?? "global"
        let freshnessKey = freshness.lowercased()
        let owner = APIRefreshKey.ownerScope(accessToken: accessToken ?? "")
        let scope = "\(owner)|\(connectionID ?? "")|\(instrumentID ?? "")"
        let cacheKey = "\(scope)|\(providerKey)|\(accountKey)|\(freshnessKey)|\(requestSymbol)"
        let cacheTTL: TimeInterval = switch freshnessKey {
        case "active": 5
        case "background": 45
        default: quoteCacheSeconds
        }

        if !forceRefresh {
            let cached = quoteCacheLock.withLock {
                quoteCache[cacheKey]
            }

            if let cached,
               Date().timeIntervalSince(cached.savedAt) < cacheTTL {
                let age = Int(Date().timeIntervalSince(cached.savedAt))
                print(
                    "[Refresh] source=quote symbol=\(requestSymbol) " +
                    "cache=hit ageSeconds=\(age)"
                )
                #if DEBUG
                let debugPrice = cached.quote.price.map { String($0) } ?? "nil"
                let debugProvider = cached.quote.provider ?? "unknown"
                print(
                    "[MarketData] canonical=\(requestSymbol) quoteDecoded=true "
                    + "price=\(debugPrice) provider=\(debugProvider) "
                    + "age=\(age) cache=true"
                )
                #endif
                return cached.quote
            }
        }

        let encodedSymbol = requestSymbol.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? requestSymbol

        var query: [String] = []
        for (key, value) in [("connection_id", connectionID), ("instrument_id", instrumentID)] {
            if let value, let encoded = value.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) {
                query.append("\(key)=\(encoded)")
            }
        }
        if let provider,
           let encoded = provider.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) {
            query.append("provider=\(encoded)")
        }
        if let accountId,
           let encoded = accountId.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) {
            query.append("account_id=\(encoded)")
        }
        query.append("freshness=\(freshnessKey)")
        let querySuffix = query.isEmpty ? "" : "?" + query.joined(separator: "&")

        let requestPath = "/quotes/\(encodedSymbol)\(querySuffix)"
        let inFlight = quoteCacheLock.withLock { () -> InFlightQuoteRequest in
            if let existing = quoteRequestsInFlight[cacheKey] {
                #if DEBUG
                print("[MarketData] canonical=\(requestSymbol) request=coalesced")
                #endif
                return existing
            }
            let request = InFlightQuoteRequest(
                id: UUID(),
                task: Task {
                    try await self.sendRequest(
                        path: requestPath,
                        method: "GET",
                        accessToken: accessToken,
                        label: "fetchQuote"
                    )
                }
            )
            quoteRequestsInFlight[cacheKey] = request
            return request
        }

        let data: Data
        do {
            data = try await inFlight.task.value
        } catch {
            quoteCacheLock.withLock {
                if quoteRequestsInFlight[cacheKey]?.id == inFlight.id {
                    quoteRequestsInFlight.removeValue(forKey: cacheKey)
                }
            }
            throw error
        }
        quoteCacheLock.withLock {
            if quoteRequestsInFlight[cacheKey]?.id == inFlight.id {
                quoteRequestsInFlight.removeValue(forKey: cacheKey)
            }
        }

        let quote: QuoteResponse
        do {
            quote = try decoder.decode(QuoteResponse.self, from: data)
        } catch {
            #if DEBUG
            print("[MarketData] stage=decode type=quote symbol=\(requestSymbol) error=\(error)")
            #endif
            throw error
        }

        let replacement = quoteCacheLock.withLock { () -> QuoteCacheReplacement in
            let existing = quoteCache[cacheKey]
            let decision = quoteCacheReplacement(
                existing: existing,
                incoming: quote,
                receivedAt: Date()
            )
            quoteCache[cacheKey] = decision.cached
            let overflow = quoteCache.count - quoteCacheLimit
            if overflow > 0 {
                for key in quoteCache
                    .sorted(by: { $0.value.savedAt < $1.value.savedAt })
                    .prefix(overflow)
                    .map(\.key) {
                    quoteCache.removeValue(forKey: key)
                }
            }
            return decision
        }

        #if DEBUG
        let debugPrice = replacement.cached.quote.price.map { String($0) } ?? "nil"
        let debugProvider = replacement.cached.quote.provider ?? "unknown"
        let debugAge = Int(Date().timeIntervalSince(replacement.cached.savedAt))
        print(
            "[MarketData] canonical=\(requestSymbol) quoteDecoded=true "
            + "price=\(debugPrice) provider=\(debugProvider) age=\(debugAge) "
            + "cache=false retainedLastKnownGood=\(replacement.retainedExisting) "
            + "reason=\(replacement.reason)"
        )
        #endif

        return replacement.cached.quote
    }

    func fetchTradeAlert(_ payload: TradeAlertRequest, accessToken: String? = nil) async throws -> TradeAlertResponse {
        let body = try encoder.encode(payload)
        let data = try await sendRequest(path: "/trade-alerts/", method: "POST", accessToken: accessToken, body: body, label: "fetchTradeAlert")
        return try decoder.decode(TradeAlertResponse.self, from: data)
    }

    private func makeURL(path: String) throws -> URL {
        guard let url = URL(string: "\(baseURL)\(path)") else {
            throw URLError(.badURL)
        }
        return url
    }
    
    private struct CachedQuote {
        let quote: QuoteResponse
        let savedAt: Date
    }

    private struct InFlightQuoteRequest {
        let id: UUID
        let task: Task<Data, Error>
    }

    private struct QuoteCacheReplacement {
        let cached: CachedQuote
        let retainedExisting: Bool
        let reason: String
    }

    private func quoteCacheReplacement(
        existing: CachedQuote?,
        incoming: QuoteResponse,
        receivedAt: Date
    ) -> QuoteCacheReplacement {
        let decision = MarketQuoteCacheReplacementPolicy.decision(
            existingPrice: existing?.quote.price,
            existingObservedAt: existing.flatMap { quoteObservationDate($0.quote) },
            incomingPrice: incoming.price,
            incomingObservedAt: quoteObservationDate(incoming)
        )

        switch decision {
        case .retainExistingUnavailable:
            if let existing {
                return QuoteCacheReplacement(
                    cached: existing,
                    retainedExisting: true,
                    reason: "incoming-price-unavailable"
                )
            }
        case .retainExistingNewer:
            if let existing {
                return QuoteCacheReplacement(
                    cached: existing,
                    retainedExisting: true,
                    reason: "incoming-observation-older"
                )
            }
        case .acceptIncoming:
            break
        }

        if incoming.price == nil {
            return QuoteCacheReplacement(
                cached: CachedQuote(quote: incoming, savedAt: receivedAt),
                retainedExisting: false,
                reason: "no-last-known-good"
            )
        }

        return QuoteCacheReplacement(
            cached: CachedQuote(quote: incoming, savedAt: receivedAt),
            retainedExisting: false,
            reason: "incoming-valid"
        )
    }

    private func quoteObservationDate(_ quote: QuoteResponse) -> Date? {
        for value in [quote.observedAt] {
            guard let value, !value.isEmpty else { continue }
            if let date = Self.marketISO8601WithFractional.date(from: value)
                ?? Self.marketISO8601.date(from: value) {
                return date
            }
        }
        return nil
    }

    private static let marketISO8601WithFractional: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return formatter
    }()

    private static let marketISO8601: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]
        return formatter
    }()

    private struct CachedCandles {
        let candles: [MarketCandle]
        let savedAt: Date
    }

    private struct CachedCurrentUser {
        let accessToken: String
        let user: CurrentUserResponse
        let savedAt: Date
    }

    func sendRequest(
        path: String,
        method: String,
        accessToken: String?,
        body: Data? = nil,
        label: String,
        timeoutInterval: TimeInterval = 30,
        allowsAuthRefresh: Bool = true,
        expectedAuthGeneration: UInt64? = nil
    ) async throws -> Data {
        func checkExpectedSession() throws {
            if let expectedAuthGeneration,
               !AuthSessionCoordinator.shared.isCurrentSession(expectedAuthGeneration) {
                throw CancellationError()
            }
        }

        try checkExpectedSession()
        let url = try makeURL(path: path)
        let mutation = method == "POST" && (
            path == "/ibkr/manual/submit" || path == "/crypto-brokers/kraken/manual/confirm" ||
            (path.hasPrefix("/crypto-brokers/robinhood/trade-proposals/") && path.hasSuffix("/confirm")) ||
            (path.hasPrefix("/match-trader/manual-management/") && path.hasSuffix("/confirm")
                && !path.contains("/authorization/")))
        let span = mutation ? ExecutionRequestClock() : nil
        let registryRead = path.hasPrefix("/admin/auto-trader/account-registry")
            || path.hasPrefix("/admin/auto-trader/ross-picks")
            || path.hasPrefix("/opportunity-screener/market")
        let logPath = registryRead ? String(path.prefix { $0 != "?" }) : path
        let requestID = UUID().uuidString.prefix(8)
        let startedAt = Date()

        print(
            "[Network] requestId=\(requestID) endpoint=\(logPath) "
            + "trigger=\(label) owner=api source=network action=start"
        )

        var request = URLRequest(url: url)
        request.httpMethod = method
        if registryRead { request.cachePolicy = .reloadIgnoringLocalCacheData }
        if path == "/pre-trade/context" || path == "/trade-opportunities/analyze" {
            request.setValue("2", forHTTPHeaderField: "X-CIG-Market-Evidence")
        }
        if let span {
            request.setValue(span.header, forHTTPHeaderField: "X-CIG-Execution")
        } else {
            let clientMetadata = await MainActor.run { ProductAnalytics.metadata() }
            if let data = try? JSONSerialization.data(withJSONObject: clientMetadata),
               let header = String(data: data, encoding: .utf8) {
                request.setValue(header, forHTTPHeaderField: "X-CIG-Client")
            }
        }
        request.timeoutInterval = timeoutInterval
        request.setValue("application/json", forHTTPHeaderField: "Accept")

        if let body {
            request.httpBody = body
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        }

        let requestToken: String?
        try checkExpectedSession()
        if !allowsAuthRefresh {
            requestToken = accessToken
        } else if accessToken != nil {
            requestToken = try await AuthSessionCoordinator.shared.validAccessToken()
        } else {
            requestToken = nil
        }
        if let requestToken, !requestToken.isEmpty {
            request.setValue("Bearer \(requestToken)", forHTTPHeaderField: "Authorization")
            print("🔐 \(label) using bearer token")
            
        }

        do {
            try checkExpectedSession()
            let transport = label == "discoverMovements" ? Self.movementSession : URLSession.shared
            if label == "discoverMovements" { request.networkServiceType = .responsiveData }
            var (data, response) = try await transport.data(for: request)
            span?.received(response)
            if !mutation, allowsAuthRefresh, let httpResponse = response as? HTTPURLResponse,
               AuthRequestRecoveryPolicy.shouldRetry(
                   statusCode: httpResponse.statusCode,
                   hasAuthenticatedRequest: requestToken != nil,
                   unauthorizedRetries: 0
               ) {
                try checkExpectedSession()
                let refreshedToken = try await AuthSessionCoordinator.shared
                    .renewAfterUnauthorized(
                        endpoint: logPath,
                        rejectedToken: requestToken ?? ""
                    )
                try checkExpectedSession()
                print("[AuthRefresh] request=\(logPath) action=retry")
                request.setValue(
                    "Bearer \(refreshedToken)",
                    forHTTPHeaderField: "Authorization"
                )
                (data, response) = try await transport.data(for: request)
            }
            try validateHTTPResponse(response, data: data)
            print(
                "[Network] requestId=\(requestID) endpoint=\(logPath) "
                + "trigger=\(label) owner=api source=network "
                + "action=complete elapsedMs="
                + "\(Int(Date().timeIntervalSince(startedAt) * 1000))"
            )
            if LedgerTruthPolicy.invalidatesLedger(method: method, path: path) {
                await MainActor.run {
                    LedgerTruthRevision.advance()
                    AppRefreshCoordinator.shared.invalidateLedgerTruth()
                    TradingCalendarViewModel.invalidateLedgerTruth()
                    NotificationCenter.default.post(name: .ledgerTruthDidChange, object: nil)
                }
            }
            return data
        } catch {
            if label == "loginMatchTrader" {
                let nsError = error as NSError
                let status = nsError.userInfo["server_status"] as? String
                let reason = nsError.userInfo["server_reason"] as? String
                let upstreamStatus = nsError.userInfo["upstream_status"] as? Int
                print(
                    "[AquaAuth] httpStatus=\(nsError.code) "
                    + "status=\(status ?? "unknown") "
                    + "reason=\(reason ?? "unknown") "
                    + "upstreamStatus=\(upstreamStatus.map(String.init) ?? "unknown")"
                )
            }
            print(
                "[Network] requestId=\(requestID) endpoint=\(logPath) "
                + "trigger=\(label) owner=api source=network "
                + "action=failed elapsedMs="
                + "\(Int(Date().timeIntervalSince(startedAt) * 1000)) "
                + "error=\(String(describing: type(of: error)))"
            )
            throw error
        }
    }

    private func validateHTTPResponse(_ response: URLResponse, data: Data) throws {
        guard let httpResponse = response as? HTTPURLResponse else {
            print("❌ Response was not HTTPURLResponse")
            throw URLError(.badServerResponse)
        }

        print("⬅️ Status code = \(httpResponse.statusCode)")

        guard (200...299).contains(httpResponse.statusCode) else {
            let safeError = extractSafeServerError(from: data)
            let message = safeError?.readableMessage
                ?? "Server returned status code \(httpResponse.statusCode)"

            var userInfo: [String: Any] = [NSLocalizedDescriptionKey: message]
            if let seconds = MarketReadRecoveryPolicy.retryAfter(httpResponse.value(forHTTPHeaderField: "Retry-After")) {
                userInfo["retry_after_seconds"] = seconds
            }
            if httpResponse.value(forHTTPHeaderField: "X-Manual-Review-Retry") == "admission-only" {
                userInfo["manual_review_retry"] = "admission-only"
            }
            if let state = safeError?.availability { userInfo["availability_state"] = state }
            if let status = safeError?.status {
                userInfo["server_status"] = status
            }
            if let reason = safeError?.reason {
                userInfo["server_reason"] = reason
            }
            if let upstreamStatus = safeError?.upstreamStatus {
                userInfo["upstream_status"] = upstreamStatus
            }

            throw NSError(
                domain: "APIService",
                code: httpResponse.statusCode,
                userInfo: userInfo
            )
        }
    }

    private func extractSafeServerError(from data: Data) -> SafeServerErrorResponse? {
        guard !data.isEmpty else { return nil }
        return try? decoder.decode(SafeServerErrorResponse.self, from: data)
    }

    // MARK: - Bat Cave / Portfolio / Execution

    func fetchUnifiedPortfolio(accessToken: String) async throws -> UnifiedPortfolioResponse {
        let data = try await sendRequest(
            path: "/portfolio",
            method: "GET",
            accessToken: accessToken,
            label: "fetchUnifiedPortfolio"
        )

        return try decoder.decode(UnifiedPortfolioResponse.self, from: data)
    }

    func selectAccountWorkspace(
        broker: String? = nil,
        accountId: String? = nil,
        accountGroup: String? = nil,
        selectionMode: String? = nil,
        accessToken: String
    ) async throws -> AccountSelectionResponse {
        var query: [String] = []

        if let broker { query.append("broker=\(broker.urlEncoded)") }
        if let accountId { query.append("account_id=\(accountId.urlEncoded)") }
        if let accountGroup { query.append("account_group=\(accountGroup.urlEncoded)") }
        if let selectionMode { query.append("selection_mode=\(selectionMode.urlEncoded)") }

        let suffix = query.isEmpty ? "" : "?\(query.joined(separator: "&"))"

        let data = try await sendRequest(
            path: "/account-workspace/select\(suffix)",
            method: "GET",
            accessToken: accessToken,
            label: "selectAccountWorkspace"
        )

        return try decoder.decode(AccountSelectionResponse.self, from: data)
    }

    func fetchPortfolioAI(
        symbol: String? = nil,
        broker: String? = nil,
        accountId: String? = nil,
        accountGroup: String? = nil,
        selectionMode: String? = nil,
        accessToken: String
    ) async throws -> PortfolioAIResponse {
        var query: [String] = []

        if let symbol { query.append("symbol=\(symbol.urlEncoded)") }
        if let broker { query.append("broker=\(broker.urlEncoded)") }
        if let accountId { query.append("account_id=\(accountId.urlEncoded)") }
        if let accountGroup { query.append("account_group=\(accountGroup.urlEncoded)") }
        if let selectionMode { query.append("selection_mode=\(selectionMode.urlEncoded)") }

        let suffix = query.isEmpty ? "" : "?\(query.joined(separator: "&"))"

        let data = try await sendRequest(
            path: "/account-workspace/portfolio-ai\(suffix)",
            method: "GET",
            accessToken: accessToken,
            label: "fetchPortfolioAI"
        )

        return try decoder.decode(PortfolioAIResponse.self, from: data)
    }

    func analyzeExecution(
        _ payload: ExecutionAnalyzeRequest,
        accessToken: String
    ) async throws -> ExecutionAnalyzeResponse {
        let body = try encoder.encode(payload)

        let data = try await sendRequest(
            path: "/execution/analyze",
            method: "POST",
            accessToken: accessToken,
            body: body,
            label: "analyzeExecution"
        )

        return try decoder.decode(ExecutionAnalyzeResponse.self, from: data)
    }
    struct EmptyResponse: Codable {}
    struct CurrentUserResponse: Codable {
        let email: String?
        let plan: String?
        let isGold: Bool
        let isSecret: Bool
        let isAdmin: Bool
        let isBanned: Bool

        enum CodingKeys: String, CodingKey {
            case email
            case plan
            case isGold = "is_gold"
            case isSecret = "is_secret"
            case isAdmin = "is_admin"
            case isBanned = "is_banned"
        }
    }
}

extension APIService.CurrentUserResponse {
    var sessionCapabilityProfile: SessionCapabilityProfile {
        SessionCapabilityProfile(
            plan: plan ?? "free",
            isGold: isGold,
            isSecret: isSecret,
            isAdmin: isAdmin,
            isBanned: isBanned
        )
    }

    var internalWorkspaceAuthorization: InternalWorkspaceAuthorization {
        InternalWorkspaceAuthorization(
            isGold: isGold,
            isSecret: isSecret,
            isAdmin: isAdmin,
            isBanned: isBanned
        )
    }
}

private struct BrokerPriceBatchUpdateRequest: Codable {
    let symbol: String
    let currentPrice: Double
    let platform: String?
    let accountGroupKey: String?
    let brokerAccountId: String?
    let notes: String?

    enum CodingKeys: String, CodingKey {
        case symbol
        case currentPrice = "current_price"
        case platform
        case accountGroupKey = "account_group_key"
        case brokerAccountId = "broker_account_id"
        case notes
    }
}

private struct TraderOSRequest: Codable {
    let symbol: String
    let direction: String?
    let broker: String?
    let accountKey: String?
    let connectionID: String?
    let providerSymbol: String?
    let currentBrokerPrice: Double?

    let useIbkrQuote: Bool
    let useMatchTraderQuote: Bool
    let ibkrBaseUrl: String?
    let matchTraderConnectionId: String?
    let matchTraderAccountId: String?
    let includeMatchTraderTimeframes: Bool

    let startingBalance: Double?
    let currentBalance: Double?
    let targetBalance: Double?
    let averageDailyProfit: Double?

    enum CodingKeys: String, CodingKey {
        case symbol, direction, broker
        case connectionID = "connection_id"
        case providerSymbol = "provider_symbol"
        case accountKey = "account_key"
        case currentBrokerPrice = "current_broker_price"
        case useIbkrQuote = "use_ibkr_quote"
        case useMatchTraderQuote = "use_match_trader_quote"
        case ibkrBaseUrl = "ibkr_base_url"
        case matchTraderConnectionId = "match_trader_connection_id"
        case matchTraderAccountId = "match_trader_account_id"
        case includeMatchTraderTimeframes = "include_match_trader_timeframes"
        case startingBalance = "starting_balance"
        case currentBalance = "current_balance"
        case targetBalance = "target_balance"
        case averageDailyProfit = "average_daily_profit"
    }
}
private struct PositionSizeRequest: Codable {
    let symbol: String
    let broker: String?
    let accountKey: String?

    let accountBalance: Double?
    let accountEquity: Double?
    let buyingPower: Double?

    let bestProbability: Int?
    let riskScore: Int?
    let sizeProfile: String?

    let pdtSensitive: Bool
    let propFirm: Bool

    let side: String?
    let currentPrice: Double?
    let entryPrice: Double?
    let stopPrice: Double?
    let targetPrice: Double?
    let existingPositionSize: Double?
    let existingPositionValue: Double?
    let currentOpenPnl: Double?

    enum CodingKeys: String, CodingKey {
        case symbol
        case broker
        case accountKey = "account_key"

        case accountBalance = "account_balance"
        case accountEquity = "account_equity"
        case buyingPower = "buying_power"

        case bestProbability = "best_probability"
        case riskScore = "risk_score"
        case sizeProfile = "size_profile"

        case pdtSensitive = "pdt_sensitive"
        case propFirm = "prop_firm"
        case side
        case currentPrice = "current_price"
        case entryPrice = "entry_price"
        case stopPrice = "stop_price"
        case targetPrice = "target_price"
        case existingPositionSize = "existing_position_size"
        case existingPositionValue = "existing_position_value"
        case currentOpenPnl = "current_open_pnl"
    }
}

private struct TradeReviewAnalyzeRequest: Codable {
    let tradeId: String
    let accountKey: String?

    enum CodingKeys: String, CodingKey {
        case tradeId = "trade_id"
        case accountKey = "account_key"
    }
}
private extension String {
    var urlEncoded: String {
        addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? self
    }
}


/// Network receipt only. HTTP success does not imply a fill or a refreshed position.
private struct ExecutionRequestClock {
    let id = UUID().uuidString.lowercased()
    let start = DispatchTime.now().uptimeNanoseconds
    let utc = Int64(Date().timeIntervalSince1970 * 1000)
    var header: String { "\(id),\(utc)" }

    func received(_ response: URLResponse) {
        let elapsed = DispatchTime.now().uptimeNanoseconds - start
        let end = Int64(Date().timeIntervalSince1970 * 1000)
        let code = (response as? HTTPURLResponse)?.statusCode ?? 0
        let logger = Logger(subsystem: "com.APLDEVO.ChaseINGreen", category: "Execution")
        logger.info("request=\(id, privacy: .public) startUTCms=\(utc) receiptUTCms=\(end) elapsedNs=\(elapsed) http=\(code)")
    }
}
