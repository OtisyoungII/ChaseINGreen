//
//  BrokerLoginModels.swift
//  ChaseINGreen
//
//  By: Otis Young II
// --------------------------------------------------------------
// PURPOSE
// --------------------------------------------------------------
// ✅ Broker connection request/response models
// ✅ Aqua Funding login through the Match-Trader provider
// ✅ Username/password are the only Aqua credentials sent by iOS
// ✅ Match-Trader platform configuration remains backend-only
// ✅ Safe authenticated account details may return to Swift
// ✅ IBKR health and broker sync response models
//
// IMPORTANT RULES
// --------------------------------------------------------------
// ✅ Users never enter a Match-Trader server URL
// ✅ Users never enter a Match-Trader broker ID
// ✅ Users never paste co-auth cookies
// ✅ Users never paste refresh cookies
// ✅ Users never paste tradingApiToken values
// ✅ Passwords are never returned by the backend
// ✅ Aqua Funding and Trade The Pool keep separate adapters
// ✅ No live trading or order execution occurs here
// --------------------------------------------------------------

import Foundation

struct KrakenConnectionCreateRequest: Codable {
    let connectionName: String
    let ownershipType: String
    let apiKey: String
    let apiSecret: String

    enum CodingKeys: String, CodingKey {
        case connectionName = "connection_name"
        case ownershipType = "ownership_type"
        case apiKey = "api_key"
        case apiSecret = "api_secret"
    }
}

struct KrakenConnectionSummary: Codable, Identifiable {
    let connectionId: String
    let connectionName: String
    let displayName: String?
    let ownershipType: String?
    let status: String
    let lastSyncAt: String?
    let isActive: Bool

    var id: String { connectionId }

    enum CodingKeys: String, CodingKey {
        case connectionId = "connection_id"
        case connectionName = "connection_name"
        case displayName = "display_name"
        case ownershipType = "ownership_type"
        case status
        case lastSyncAt = "last_sync_at"
        case isActive = "is_active"
    }
}

struct KrakenConnectionResponse: Codable {
    let success: Bool
    let connection: KrakenConnectionSummary
}

struct KrakenConnectionsResponse: Codable {
    let success: Bool
    let connections: [KrakenConnectionSummary]
}

struct KrakenDeletionResponse: Codable, Equatable {
    let success: Bool
    let connectionId: String
    let connectionDeleted: Bool
    let accountDeleted: Bool
    let credentialsDeleted: Bool
    let historyPreserved: Bool
    let lifecycleStatus: String
    let alreadyDeleted: Bool

    enum CodingKeys: String, CodingKey {
        case success
        case connectionId = "connection_id"
        case connectionDeleted = "connection_deleted"
        case accountDeleted = "account_deleted"
        case credentialsDeleted = "credentials_deleted"
        case historyPreserved = "history_preserved"
        case lifecycleStatus = "lifecycle_status"
        case alreadyDeleted = "already_deleted"
    }
}

struct KrakenConnectionActionRequest: Codable {
    let connectionId: String

    enum CodingKeys: String, CodingKey {
        case connectionId = "connection_id"
    }
}

struct KrakenConnectionRenameRequest: Codable {
    let connectionName: String

    enum CodingKeys: String, CodingKey {
        case connectionName = "connection_name"
    }
}

struct KrakenSyncResponse: Codable {
    struct Receipt: Codable {
        let observed_at: String
        let complete: Bool
        let source: String
    }
    var connection: KrakenConnectionSummary?
    var brokerTruth: Receipt?
    let success: Bool
    let status: String?
    let positionsFound: Int?
    let ordersFound: Int?

    enum CodingKeys: String, CodingKey {
        case success, status, connection
        case brokerTruth = "broker_truth"
        case positionsFound = "positions_found"
        case ordersFound = "orders_found"
    }
}

struct KrakenInstrument: Codable, Identifiable, Hashable {
    let providerSymbol: String
    let alternateSymbol: String
    let canonicalSymbol: String
    let displaySymbol: String
    let displayName: String?
    let base: String
    let quote: String
    let status: String
    let tradable: Bool
    let quantityDecimals: Int?
    let priceDecimals: Int?

    var id: String { providerSymbol }

    enum CodingKeys: String, CodingKey {
        case providerSymbol = "provider_symbol"
        case alternateSymbol = "alternate_symbol"
        case canonicalSymbol = "canonical_symbol"
        case displaySymbol = "display_symbol"
        case displayName = "display_name"
        case base, quote, status, tradable
        case quantityDecimals = "quantity_decimals"
        case priceDecimals = "price_decimals"
    }
}

struct KrakenExecutionPreviewRequest: Codable {
    let connectionId: String
    let canonicalSymbol: String
    let providerPair: String
    let side: String
    let orderType: String
    let quantity: String
    let limitPrice: String?
    let triggerPrice: String?
    let secondaryPrice: String?
    var protectiveStop: String? = nil

    enum CodingKeys: String, CodingKey {
        case connectionId = "connection_id"
        case canonicalSymbol = "canonical_symbol"
        case providerPair = "provider_pair"
        case side
        case orderType = "order_type"
        case quantity
        case limitPrice = "limit_price"
        case triggerPrice = "trigger_price"
        case secondaryPrice = "secondary_price"
        case protectiveStop = "protective_stop"
    }
}

struct KrakenExecutionPreviewResponse: Codable {
    let success: Bool
    let preview: KrakenExecutionPreview
}

struct KrakenExecutionPreview: Codable, Identifiable {
    let intentId: String
    let connectionId: String
    let canonicalSymbol: String
    let providerPair: String
    let baseAsset: String
    let quoteAsset: String
    let side: String
    let orderType: String
    let requestedQuantity: String
    let normalizedQuantity: String
    let referencePrice: String?
    let estimatedNotional: String?
    let limitPrice: String?
    let triggerPrice: String?
    let secondaryPrice: String?
    let availableRelevantBalance: String
    let relevantBalanceAsset: String
    let orderMinimum: String?
    let costMinimum: String?
    let quantityPrecision: Int
    let pricePrecision: Int
    let feeStatus: String
    let warnings: [String]
    let capabilityState: String
    let previewExpiresAt: String
    let validationResult: String
    let liveExecutionEnabled: Bool

    var id: String { intentId }

    enum CodingKeys: String, CodingKey {
        case intentId = "intent_id"
        case connectionId = "connection_id"
        case canonicalSymbol = "canonical_symbol"
        case providerPair = "provider_pair"
        case baseAsset = "base_asset"
        case quoteAsset = "quote_asset"
        case side
        case orderType = "order_type"
        case requestedQuantity = "requested_quantity"
        case normalizedQuantity = "normalized_quantity"
        case referencePrice = "reference_price"
        case estimatedNotional = "estimated_notional"
        case limitPrice = "limit_price"
        case triggerPrice = "trigger_price"
        case secondaryPrice = "secondary_price"
        case availableRelevantBalance = "available_relevant_balance"
        case relevantBalanceAsset = "relevant_balance_asset"
        case orderMinimum = "order_minimum"
        case costMinimum = "cost_minimum"
        case quantityPrecision = "quantity_precision"
        case pricePrecision = "price_precision"
        case feeStatus = "fee_status"
        case warnings
        case capabilityState = "capability_state"
        case previewExpiresAt = "preview_expires_at"
        case validationResult = "validation_result"
        case liveExecutionEnabled = "live_execution_enabled"
    }
}

struct KrakenInstrumentUniverseResponse: Codable {
    let success: Bool
    let provider: String
    let freshness: String
    let count: Int
    let instruments: [KrakenInstrument]
}

// MARK: - Match-Trader Login Request

struct MatchTraderLoginRequest: Codable {
    let login: String
    let password: String
    let broker: String
    let accountLabel: String?

    enum CodingKeys: String, CodingKey {
        case login
        case password
        case broker
        case accountLabel = "account_label"
    }
}

struct MatchTraderRefreshRequest: Codable {
    let connectionId: String?
    let discoverAccounts: Bool

    enum CodingKeys: String, CodingKey {
        case connectionId = "connection_id"
        case discoverAccounts = "discover_accounts"
    }
}

// MARK: - Match-Trader Login Response

struct MatchTraderLoginResponse: Codable {
    let success: Bool?
    let userId: String?
    let broker: String?
    let provider: String?
    let headline: String?
    let summary: String?
    let connection: MatchTraderConnectionFeatures?

    enum CodingKeys: String, CodingKey {
        case success
        case userId = "user_id"
        case broker
        case provider
        case headline
        case summary
        case connection
    }
}

// MARK: - Saved Match-Trader Connection Health

struct MatchTraderAuthHealthResponse: Codable {
    let success: Bool?
    let broker: String?
    let provider: String?
    let connected: Bool?
    let authenticated: Bool?
    let savedRosterAvailable: Bool?
    let status: String?
    let tokenExpired: Bool?
    let refreshExpired: Bool?
    let refreshRequired: Bool?
    let reconnectRequired: Bool?
    let accountCount: Int?
    let accounts: [MatchTraderConnectedAccount]?
    let connection: MatchTraderConnectionFeatures?
    let message: String?

    /// Backend session readiness is intentionally tolerant of older health
    /// payloads that omit either `connected` or `authenticated` while still
    /// returning a usable saved connection.
    var sessionReady: Bool {
        AquaSessionReadinessPolicy.isReady(
            hasConnection: connection != nil,
            connected: connected,
            authenticated: authenticated,
            savedRosterAvailable: savedRosterAvailable,
            status: status,
            refreshExpired: refreshExpired
        )
    }

    enum CodingKeys: String, CodingKey {
        case success
        case broker
        case provider
        case connected
        case authenticated
        case savedRosterAvailable = "saved_roster_available"
        case status
        case tokenExpired = "token_expired"
        case refreshExpired = "refresh_expired"
        case refreshRequired = "refresh_required"
        case reconnectRequired = "reconnect_required"
        case accountCount = "account_count"
        case accounts
        case connection
        case message
    }
}

// MARK: - Sanitized Connection Features

struct MatchTraderConnectionFeatures: Codable {
    let connectionId: String?
    let provider: String?
    let broker: String?
    let status: String?
    let connectionName: String?
    let usernameHint: String?
    let accountLabel: String?
    let email: String?

    let tokenType: String?
    let expiresAt: String?
    let refreshExpiresAt: String?
    let sessionId: String?

    let tokenExpired: Bool?
    let refreshExpired: Bool?
    let authenticated: Bool?

    let accountCount: Int?
    let accounts: [MatchTraderConnectedAccount]?

    enum CodingKeys: String, CodingKey {
        case connectionId = "connection_id"
        case provider
        case broker
        case status
        case connectionName = "connection_name"
        case usernameHint = "username_hint"
        case accountLabel = "account_label"
        case email

        case tokenType = "token_type"
        case expiresAt = "expires_at"
        case refreshExpiresAt = "refresh_expires_at"
        case sessionId = "session_id"

        case tokenExpired = "token_expired"
        case refreshExpired = "refresh_expired"
        case authenticated

        case accountCount = "account_count"
        case accounts
    }
}

// MARK: - Safe Match-Trader Account

struct MatchTraderConnectedAccount: Codable, Identifiable {
    let tradingAccountId: String?
    let accountUUID: String?
    let accountName: String?

    let systemUUID: String?
    let systemType: String?
    let systemName: String?
    let systemActive: Bool?
    let systemDemo: Bool?

    let accountType: String?
    let group: String?
    let leverage: Double?
    let isRetail: Bool?
    let isProView: Bool?

    let offerUUID: String?
    let offerName: String?
    let offerDescription: String?
    let offerDemo: Bool?
    let initialDeposit: Double?

    let partnerId: String?
    let branchUUID: String?
    let createdAt: String?
    let moneyManager: String?

    let authenticatedForTrading: Bool?

    var id: String {
        tradingAccountId
            ?? accountUUID
            ?? accountName
            ?? UUID().uuidString
    }

    enum CodingKeys: String, CodingKey {
        case tradingAccountId = "trading_account_id"
        case accountUUID = "account_uuid"
        case accountName = "account_name"

        case systemUUID = "system_uuid"
        case systemType = "system_type"
        case systemName = "system_name"
        case systemActive = "system_active"
        case systemDemo = "system_demo"

        case accountType = "account_type"
        case group
        case leverage
        case isRetail = "is_retail"
        case isProView = "is_pro_view"

        case offerUUID = "offer_uuid"
        case offerName = "offer_name"
        case offerDescription = "offer_description"
        case offerDemo = "offer_demo"
        case initialDeposit = "initial_deposit"

        case partnerId = "partner_id"
        case branchUUID = "branch_uuid"
        case createdAt = "created_at"
        case moneyManager = "money_manager"

        case authenticatedForTrading = "authenticated_for_trading"
    }
}

// MARK: - Backend Session Sync Request

struct MatchTraderSyncRequest: Codable {
    let broker: String
    let accountId: String?
    var canonicalAccountId: UUID?
    var connectionId: UUID?
    let symbols: [String]
    let includeEmptyAccounts: Bool

    init(
        broker: String,
        accountId: String?,
        symbols: [String],
        includeEmptyAccounts: Bool = false
    ) {
        self.broker = broker
        self.accountId = accountId
        self.symbols = symbols
        self.includeEmptyAccounts = includeEmptyAccounts
    }

    enum CodingKeys: String, CodingKey {
        case broker
        case accountId = "account_id"
        case canonicalAccountId = "canonical_account_id"
        case connectionId = "connection_id"
        case symbols
        case includeEmptyAccounts = "include_empty_accounts"
    }
}

// MARK: - Account-Specific Tradable Instruments

struct MatchTraderInstrumentsResponse: Codable {
    let success: Bool?
    let broker: String?
    let provider: String?
    let accountId: String?
    var canonicalAccountID: UUID? = nil
    var connectionID: UUID? = nil
    let count: Int?
    let instruments: [MatchTraderInstrument]?
    let headline: String?
    let summary: String?
    var observedAt: String? = nil

    enum CodingKeys: String, CodingKey {
        case success
        case broker
        case provider
        case accountId = "account_id"
        case canonicalAccountID = "canonical_account_id"
        case connectionID = "connection_id"
        case count
        case instruments
        case headline
        case summary
        case observedAt = "observed_at"
    }
}

struct MatchTraderLiveQuoteRequest: Codable {
    let broker: String
    let accountId: String
    let symbol: String
    var canonicalAccountID: UUID? = nil
    var connectionID: UUID? = nil

    enum CodingKeys: String, CodingKey {
        case broker
        case accountId = "account_id"
        case symbol
        case canonicalAccountID = "canonical_account_id"
        case connectionID = "connection_id"
    }
}

struct MatchTraderLiveQuoteResponse: Codable {
    var observedAt: String? = nil
    var providerTimestamp: Double? = nil
    let success: Bool?
    let accountId: String?
    let symbol: String
    let requestedSymbol: String?
    let provider: String?
    let broker: String?
    let price: Double?
    let bid: Double?
    let ask: Double?
    let openPrice: Double?
    let high: Double?
    let low: Double?
    let previousClose: Double?
    let percentChange: Double?
    let freshness: String?
    let confidence: Int?
    let warning: String?

    enum CodingKeys: String, CodingKey {
        case observedAt = "observed_at"
        case providerTimestamp = "provider_timestamp"
        case success
        case accountId = "account_id"
        case symbol
        case requestedSymbol = "requested_symbol"
        case provider
        case broker
        case price
        case bid
        case ask
        case openPrice = "open_price"
        case high
        case low
        case previousClose = "previous_close"
        case percentChange = "percent_change"
        case freshness
        case confidence
        case warning
    }
}

struct MatchTraderInstrument: Codable, Identifiable, Hashable {
    let symbol: String
    let displayName: String?
    let group: String?
    let tradable: Bool?
    let sessionOpen: Bool?
    let minimumVolume: Double?
    let maximumVolume: Double?
    let volumeStep: Double?
    var pricePrecision: Int? = nil

    var id: String {
        symbol.uppercased()
    }

    enum CodingKeys: String, CodingKey {
        case symbol
        case displayName = "display_name"
        case group
        case tradable
        case sessionOpen = "session_open"
        case minimumVolume = "minimum_volume"
        case maximumVolume = "maximum_volume"
        case volumeStep = "volume_step"
        case pricePrecision = "price_precision"
    }
}

// MARK: - Broker Sync Response

struct BrokerSyncResponse: Codable {
    let nativeAccount: String?
    let canonicalAccount: UUID?
    let boundConnection: UUID?
    let success: Bool?
    let broker: String?
    let provider: String?
    let status: String?
    let tone: String?
    let headline: String?
    let summary: String?

    let syncedCount: Int?
    let accountsSynced: Int?
    let accounts: [BrokerAccountResponse]?
    let balanceHealth: [MatchTraderBalanceHealthFeatures]?

    let warnings: [String]?
    let actions: [String]?
    let protectionEvents: [MatchTraderProtectionEvent]?
    let closedHistoryConfigured: Bool?
    let confirmedClosedCount: Int?

    enum CodingKeys: String, CodingKey {
        case nativeAccount = "account_id"
        case canonicalAccount = "canonical_account_id"
        case boundConnection = "connection_id"
        case success
        case broker
        case provider
        case status
        case tone
        case headline
        case summary

        case syncedCount = "synced_count"
        case accountsSynced = "accounts_synced"
        case accounts
        case balanceHealth = "balance_health"

        case warnings
        case actions
        case protectionEvents = "protection_events"
        case closedHistoryConfigured = "closed_history_configured"
        case confirmedClosedCount = "confirmed_closed_count"
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)

        nativeAccount = try? container.decode(String.self, forKey: .nativeAccount)
        canonicalAccount = try? container.decode(UUID.self, forKey: .canonicalAccount)
        boundConnection = try? container.decode(UUID.self, forKey: .boundConnection)
        success = try container.decodeIfPresent(Bool.self, forKey: .success)
        broker = try container.decodeIfPresent(String.self, forKey: .broker)
        provider = try container.decodeIfPresent(String.self, forKey: .provider)
        status = try container.decodeIfPresent(String.self, forKey: .status)
        tone = try container.decodeIfPresent(String.self, forKey: .tone)
        headline = try container.decodeIfPresent(String.self, forKey: .headline)
        summary = try container.decodeIfPresent(String.self, forKey: .summary)
        syncedCount = try container.decodeIfPresent(Int.self, forKey: .syncedCount)
        accountsSynced = try container.decodeIfPresent(Int.self, forKey: .accountsSynced)

        // Match-Trader position sync returns account result envelopes, not
        // BrokerAccountResponse objects. Keep this legacy field lossy until a
        // caller genuinely needs those evolving informational envelopes.
        accounts = try? container.decodeIfPresent(
            [BrokerAccountResponse].self,
            forKey: .accounts
        )
        balanceHealth = try? container.decodeIfPresent(
            [MatchTraderBalanceHealthFeatures].self,
            forKey: .balanceHealth
        )
        warnings = try? container.decodeIfPresent([String].self, forKey: .warnings)
        actions = try? container.decodeIfPresent([String].self, forKey: .actions)
        protectionEvents = try? container.decodeIfPresent(
            [MatchTraderProtectionEvent].self,
            forKey: .protectionEvents
        )
        closedHistoryConfigured = try? container.decodeIfPresent(
            Bool.self,
            forKey: .closedHistoryConfigured
        )
        confirmedClosedCount = try? container.decodeIfPresent(
            Int.self,
            forKey: .confirmedClosedCount
        )
    }
}

struct MatchTraderProtectionEvent: Codable, Identifiable {
    let positionId: String?
    let accountId: String?
    let symbol: String?
    let trigger: String?
    let exitPrice: Double?
    let realizedPnl: Double?
    let message: String?

    var id: String {
        [
            positionId,
            accountId,
            trigger
        ]
        .compactMap { $0 }
        .joined(separator: "-")
    }

    enum CodingKeys: String, CodingKey {
        case positionId = "position_id"
        case accountId = "account_id"
        case symbol
        case trigger
        case exitPrice = "exit_price"
        case realizedPnl = "realized_pnl"
        case message
    }
}

// MARK: - Live Match-Trader Balance Health

struct MatchTraderBalanceHealthFeatures: Codable, Identifiable {
    let provider: String?
    let broker: String?
    let accountId: String?

    let balance: Double?
    let equity: Double?
    let margin: Double?
    let freeMargin: Double?
    let openPnl: Double?
    let todayPnl: Double?

    let dailyDrawdownLimit: Double?
    let maxDrawdownLimit: Double?
    let dailyDrawdownRemaining: Double?
    let maxDrawdownRemaining: Double?

    let buyingPower: Double?
    let equityBuffer: Double?
    let equityBufferPercent: Double?

    let riskLevel: String?
    let riskScore: Int?
    let tradingAllowed: Bool?

    let suggestedMaxTradeRisk: Double?
    let suggestedMaxTradeRiskPercent: Double?

    let headline: String?
    let summary: String?

    var id: String {
        accountId ?? "match-trader-balance-health"
    }

    enum CodingKeys: String, CodingKey {
        case provider
        case broker
        case accountId = "account_id"

        case balance
        case equity
        case margin
        case freeMargin = "free_margin"
        case openPnl = "open_pnl"
        case todayPnl = "today_pnl"

        case dailyDrawdownLimit = "daily_drawdown_limit"
        case maxDrawdownLimit = "max_drawdown_limit"
        case dailyDrawdownRemaining = "daily_drawdown_remaining"
        case maxDrawdownRemaining = "max_drawdown_remaining"

        case buyingPower = "buying_power"
        case equityBuffer = "equity_buffer"
        case equityBufferPercent = "equity_buffer_percent"

        case riskLevel = "risk_level"
        case riskScore = "risk_score"
        case tradingAllowed = "trading_allowed"

        case suggestedMaxTradeRisk = "suggested_max_trade_risk"
        case suggestedMaxTradeRiskPercent = "suggested_max_trade_risk_percent"

        case headline
        case summary
    }
}

// MARK: - Live Match-Trader Positions

struct MatchTraderPositionsResponse: Codable {
    let success: Bool?
    let broker: String?
    let provider: String?
    let accountCount: Int?
    let count: Int?
    let availableAccountCount: Int?
    let unavailableAccountCount: Int?
    let reconnectRequired: Bool?
    let accounts: [MatchTraderPositionAccount]?
    let headline: String?
    let summary: String?

    enum CodingKeys: String, CodingKey {
        case success
        case broker
        case provider
        case accountCount = "account_count"
        case count
        case availableAccountCount = "available_account_count"
        case unavailableAccountCount = "unavailable_account_count"
        case reconnectRequired = "reconnect_required"
        case accounts
        case headline
        case summary
    }
}

struct MatchTraderPositionAccount: Codable, Identifiable {
    let accountId: String?
    let tradingAccountId: String?
    let accountUUID: String?
    let accountName: String?
    let systemUUID: String?
    let accountType: String?
    let offerName: String?
    let initialDeposit: Double?
    let systemActive: Bool?
    let accountStatus: String?
    let participationState: String?
    let positions: [MatchTraderLivePosition]?
    let count: Int?
    let available: Bool?
    let balanceHealth: MatchTraderBalanceHealthFeatures?
    let balanceAvailable: Bool?
    let balanceSummary: String?
    let summary: String?

    var id: String {
        accountId ?? accountName ?? "match-trader-account"
    }

    /// Some Match-Trader responses include a stale/zero `count` alongside a
    /// populated positions array. Use the larger value so an account with a
    /// real open position is never hidden from the Aqua trader UI.
    var effectivePositionCount: Int {
        max(count ?? 0, positions?.count ?? 0)
    }

    enum CodingKeys: String, CodingKey {
        case accountId = "account_id"
        case tradingAccountId = "trading_account_id"
        case accountUUID = "account_uuid"
        case accountName = "account_name"
        case systemUUID = "system_uuid"
        case accountType = "account_type"
        case offerName = "offer_name"
        case initialDeposit = "initial_deposit"
        case systemActive = "system_active"
        case accountStatus = "account_status"
        case participationState = "participation_state"
        case positions
        case count
        case available
        case balanceHealth = "balance_health"
        case balanceAvailable = "balance_available"
        case balanceSummary = "balance_summary"
        case summary
    }
}

struct MatchTraderLivePosition: Codable, Identifiable {
    let provider: String?
    let broker: String?
    let accountId: String?
    let accountUUID: String?
    let systemUUID: String?

    let positionId: String?
    let symbol: String
    let side: String?
    let officialSide: String?
    let volume: Double?

    let openPrice: Double?
    let currentPrice: Double?
    let bidPrice: Double?
    let askPrice: Double?

    let stopLoss: Double?
    let takeProfit: Double?
    let trailingDistance: Double?

    let grossProfit: Double?
    let netProfit: Double?
    let commission: Double?
    let swap: Double?
    let profit: Double?
    let profitPercent: Double?

    let openedAt: String?
    let isWinning: Bool?
    let isLosing: Bool?
    let isFlat: Bool?

    var id: String {
        positionId
            ?? "\(accountId ?? "aqua")-\(symbol)-\(openPrice ?? 0)"
    }

    enum CodingKeys: String, CodingKey {
        case provider
        case broker
        case accountId = "account_id"
        case accountUUID = "account_uuid"
        case systemUUID = "system_uuid"

        case positionId = "position_id"
        case symbol
        case side
        case officialSide = "official_side"
        case volume

        case openPrice = "open_price"
        case currentPrice = "current_price"
        case bidPrice = "bid_price"
        case askPrice = "ask_price"

        case stopLoss = "stop_loss"
        case takeProfit = "take_profit"
        case trailingDistance = "trailing_distance"

        case grossProfit = "gross_profit"
        case netProfit = "net_profit"
        case commission
        case swap
        case profit
        case profitPercent = "profit_percent"

        case openedAt = "opened_at"
        case isWinning = "is_winning"
        case isLosing = "is_losing"
        case isFlat = "is_flat"
    }
}

// MARK: - Confirmed Live Position Management

struct MatchTraderPositionManagementRequest: Codable {
    let broker: String
    let accountId: String
    let positionId: String
    let action: String
    let stopLoss: Double?
    let takeProfit: Double?
    let trailingDistance: Double?
    let volume: Double?
    let closePercent: Int?
    let userConfirmed: Bool
    var protectionEventId: String? = nil

    enum CodingKeys: String, CodingKey {
        case broker
        case accountId = "account_id"
        case positionId = "position_id"
        case action
        case stopLoss = "stop_loss"
        case takeProfit = "take_profit"
        case trailingDistance = "trailing_distance"
        case volume
        case closePercent = "close_percent"
        case userConfirmed = "user_confirmed"
        case protectionEventId = "protection_event_id"
    }
}

struct MatchTraderPositionManagementResponse: Codable {
    let success: Bool?
    let broker: String?
    let provider: String?
    let accountId: String?
    let status: String?
    let action: String?
    let approved: Bool?
    let message: String?
    let positionId: String?
    let orderId: String?
    let reasons: String?
    let warnings: String?
    let actions: String?
    let verification: MatchTraderProtectionVerification?

    enum CodingKeys: String, CodingKey {
        case success
        case broker
        case provider
        case accountId = "account_id"
        case status
        case action
        case approved
        case message
        case positionId = "position_id"
        case orderId = "order_id"
        case reasons
        case warnings
        case actions
        case verification
    }
}

struct MatchTraderProtectionVerification: Codable {
    let verified: Bool?
    let positionId: String?
    let stopLoss: Double?
    let takeProfit: Double?
    let trailingDistance: Double?
    let message: String?

    enum CodingKeys: String, CodingKey {
        case verified
        case positionId = "position_id"
        case stopLoss = "stop_loss"
        case takeProfit = "take_profit"
        case trailingDistance = "trailing_distance"
        case message
    }
}

// MARK: - Confirmed Immediate-Market Entry

struct MatchTraderMarketEntryRequest: Codable {
    let broker: String
    let accountId: String
    let symbol: String
    let side: String
    let volume: Double
    let stopLoss: Double?
    let takeProfit: Double?
    let trailingDistance: Double
    let userConfirmed: Bool

    enum CodingKeys: String, CodingKey {
        case broker
        case accountId = "account_id"
        case symbol
        case side
        case volume
        case stopLoss = "stop_loss"
        case takeProfit = "take_profit"
        case trailingDistance = "trailing_distance"
        case userConfirmed = "user_confirmed"
    }
}

struct MatchTraderMarketEntryResponse: Codable {
    let success: Bool?
    let broker: String?
    let provider: String?
    let accountId: String?
    let symbol: String?
    let side: String?
    let volume: Double?
    let status: String?
    let action: String?
    let approved: Bool?
    let message: String?
    let positionId: String?
    let orderId: String?
    let reasons: String?
    let warnings: String?
    let actions: String?
    let entryConfirmed: Bool?
    let protectionRequested: Bool?
    let protectionApplied: Bool?
    let protectionMessage: String?

    enum CodingKeys: String, CodingKey {
        case success
        case broker
        case provider
        case accountId = "account_id"
        case symbol
        case side
        case volume
        case status
        case action
        case approved
        case message
        case positionId = "position_id"
        case orderId = "order_id"
        case reasons
        case warnings
        case actions
        case entryConfirmed = "entry_confirmed"
        case protectionRequested = "protection_requested"
        case protectionApplied = "protection_applied"
        case protectionMessage = "protection_message"
    }
}

// MARK: - Global Backend-Trade Cleanup

struct BackendTradeClearRequest: Codable {
    let confirmation: String
}

struct BackendTradeClearResponse: Codable {
    let success: Bool?
    let status: String?
    let headline: String?
    let summary: String?
    let deletedTradeCount: Int?
    let affectedUserCount: Int?
    let deletedLinkedJournalCount: Int?
    let brokerConnectionsPreserved: Bool?
    let brokerAccountsPreserved: Bool?
    let standaloneJournalsPreserved: Bool?
    let mlMemoryPreserved: Bool?

    enum CodingKeys: String, CodingKey {
        case success
        case status
        case headline
        case summary
        case deletedTradeCount = "deleted_trade_count"
        case affectedUserCount = "affected_user_count"
        case deletedLinkedJournalCount = "deleted_linked_journal_count"
        case brokerConnectionsPreserved = "broker_connections_preserved"
        case brokerAccountsPreserved = "broker_accounts_preserved"
        case standaloneJournalsPreserved = "standalone_journals_preserved"
        case mlMemoryPreserved = "ml_memory_preserved"
    }
}

// MARK: - IBKR Health Response

struct IBKRHealthResponse: Codable {
    let success: Bool?
    let status: String?
    let service: String?
    let authenticated: Bool?
    let connected: Bool?
    let established: Bool?
    let competing: Bool?
    let message: String?
    let stale: Bool?
    let gatewayReachable: Bool?
    let reauthRequired: Bool?
    let connections: [IBKRConnectionHealth]?

    enum CodingKeys: String, CodingKey {
        case success, status, service, authenticated, connected, established, competing, message, stale, connections
        case gatewayReachable = "gateway_reachable"
        case reauthRequired = "reauth_required"
    }
}

struct IBKRConnectionHealth: Codable, Identifiable {
    var id: String { connectionId }
    let workerStatus: String?
    let gatewayStatus: String?
    let brokerSessionStatus: String?
    let dataState: String?
    let connectionId: String
    let connectionName: String
    let agentLabel: String?
    let status: String
    let success: Bool
    let stale: Bool
    let reauthRequired: Bool
    let lastSuccessfulSync: String?
    let lastError: String?
    enum CodingKeys: String, CodingKey {
        case status, success, stale
        case workerStatus = "worker_status"
        case gatewayStatus = "gateway_status"
        case brokerSessionStatus = "broker_session_status"
        case dataState = "data_state"
        case connectionId = "connection_id"
        case connectionName = "connection_name"
        case agentLabel = "agent_label"
        case reauthRequired = "reauth_required"
        case lastSuccessfulSync = "last_successful_sync"
        case lastError = "last_error"
    }
}
