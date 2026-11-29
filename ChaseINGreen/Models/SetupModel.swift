//
//  SetupModel.swift
//  ChaseINGreen
//
//  Created by Otis Young on 4/16/26.
//

import Foundation

struct AccountDeletionResponse: Codable {
    let success: Bool
    let accountDeleted: Bool
    let message: String

    enum CodingKeys: String, CodingKey {
        case success
        case accountDeleted = "account_deleted"
        case message
    }
}

// MARK: - Health

struct SetupHealthResponse: Codable {
    let status: String
    let service: String?
}

// MARK: - Setup

struct SetupResponse: Codable {
    let ticker: String
    let status: String
    let dailyBias: String?
    let setupType: String?
    let currentPrice: Double?
    let confidence: Int?
    let triggerReady: Bool?
    let alertText: String?

    enum CodingKeys: String, CodingKey {
        case ticker
        case status
        case dailyBias = "daily_bias"
        case setupType = "setup_type"
        case currentPrice = "current_price"
        case confidence
        case triggerReady = "trigger_ready"
        case alertText = "alert_text"
    }
}

// MARK: - Trade Create

struct LoggedTradeCreateRequest: Codable {
    var canonicalAccountId: String? = nil
    let userId: String?
    let symbol: String
    let direction: String
    let entryPrice: Double?
    let currentPrice: Double?
    let stopLoss: Double?
    let takeProfit: Double?
    let quantity: Double?
    let accountSize: Double?
    let platform: String?

    let brokerAccountId: String?
    let brokerAccountName: String?
    let brokerAccountNumberLast4: String?
    let accountGroupKey: String?
    let parentTradeGroupId: String?

    let maxDailyLossAllowed: Double?
    let maxTotalLossAllowed: Double?
    let payoutTarget: Double?

    let notes: String?

    enum CodingKeys: String, CodingKey {
        case canonicalAccountId = "canonical_account_id"
        case userId = "user_id"
        case symbol
        case direction
        case entryPrice = "entry_price"
        case currentPrice = "current_price"
        case stopLoss = "stop_loss"
        case takeProfit = "take_profit"
        case quantity
        case accountSize = "account_size"
        case platform
        case brokerAccountId = "broker_account_id"
        case brokerAccountName = "broker_account_name"
        case brokerAccountNumberLast4 = "broker_account_number_last4"
        case accountGroupKey = "account_group_key"
        case parentTradeGroupId = "parent_trade_group_id"
        case maxDailyLossAllowed = "max_daily_loss_allowed"
        case maxTotalLossAllowed = "max_total_loss_allowed"
        case payoutTarget = "payout_target"
        case notes
    }
}

// MARK: - Trade Update

struct LoggedTradeUpdateRequest: Codable {
    let symbol: String?
    let direction: String?
    let entryPrice: Double?
    let openedAt: String?
    let currentPrice: Double?

    let stopLoss: Double?
    let clearStopLoss: Bool?
    let takeProfit: Double?
    let clearTakeProfit: Bool?

    let quantity: Double?
    let accountSize: Double?
    let platform: String?

    let brokerAccountId: String?
    let brokerAccountName: String?
    let brokerAccountNumberLast4: String?
    let accountGroupKey: String?
    let parentTradeGroupId: String?

    let maxDailyLossAllowed: Double?
    let maxTotalLossAllowed: Double?
    let payoutTarget: Double?

    let notes: String?

    enum CodingKeys: String, CodingKey {
        case symbol
        case direction
        case entryPrice = "entry_price"
        case openedAt = "opened_at"
        case currentPrice = "current_price"
        case stopLoss = "stop_loss"
        case clearStopLoss = "clear_stop_loss"
        case takeProfit = "take_profit"
        case clearTakeProfit = "clear_take_profit"
        case quantity
        case accountSize = "account_size"
        case platform
        case brokerAccountId = "broker_account_id"
        case brokerAccountName = "broker_account_name"
        case brokerAccountNumberLast4 = "broker_account_number_last4"
        case accountGroupKey = "account_group_key"
        case parentTradeGroupId = "parent_trade_group_id"
        case maxDailyLossAllowed = "max_daily_loss_allowed"
        case maxTotalLossAllowed = "max_total_loss_allowed"
        case payoutTarget = "payout_target"
        case notes
    }
}

// MARK: - Trade Response

struct LoggedTradeResponse: Codable, Identifiable {
    var assetClass: String? = nil
    var lastKnownValuation: AcceptedValuation? = nil
    var marketValuation: AcceptedValuation? = nil
    var sourceMode: String? = nil
    var markSource: String? = nil
    var markStatus: String? = nil
    var markAt: String? = nil
    var marketMarkPrice: Double? = nil
    var marketMarkNetPnl: Double? = nil

    let id: UUID
    let userId: String?

    let symbol: String
    let direction: String

    let entryPrice: Double?
    let currentPrice: Double?

    let bestPrice: Double?
    let worstPrice: Double?

    let stopLoss: Double?
    let takeProfit: Double?

    let quantity: Double?
    let accountSize: Double?
    let platform: String?
    let provider: String?
    let connectionId: String?
    let providerSymbol: String?
    let providerPair: String?
    let canonicalSymbol: String?
    let displaySymbol: String?
    let activitySubtype: String?
    let canonicalAsset: String?
    let assetDisplayName: String?
    let marketValue: Double?
    let availableQuantity: Double?
    let heldQuantity: Double?
    let basisStatus: String?
    let pnlStatus: String?
    let brokerFreshness: String?
    let brokerSnapshotAt: String?
    let brokerSnapshotAgeSeconds: Double?
    let accountDisplayName: String?
    let accountType: String?
    var currency: String? = nil
    var diagnosticAccountAlias: String? = nil
    let canonicalAccountId: String?
    let connectionMode: String?
    let sourceType: String?
    let entrySource: String?
    let provenance: String?
    let signedQuantity: Double?
    let brokerConfirmed: Bool?
    let openState: String?
    let activeEligible: Bool?
    let activeReason: String?
    let lastBrokerConfirmationAt: String?
    let brokerConfirmationAgeSeconds: Double?
    let lastBrokerSyncFailedAt: String?
    let costBasisAvailable: Bool?
    let pnlAvailable: Bool?
    let priceSource: String?
    let priceFreshness: String?
    let priceUpdatedAt: String?
    let priceAgeSeconds: Double?

    let brokerAccountId: String?
    let brokerAccountName: String?
    let brokerAccountNumberLast4: String?
    let externalPositionId: String?

    let accountGroupKey: String?
    let parentTradeGroupId: String?

    let openPnl: Double?
    let realizedPnl: Double?
    
    let grossPnl: Double?
    let netPnl: Double?
    let commissionPaid: Double?
    let feesPaid: Double?
    let spreadCost: Double?
    let swapFee: Double?
    let exchangeFee: Double?
    let secFee: Double?
    let routingFee: Double?

    let exitPriceConfirmed: Bool
    let closeSource: String?
    let closeConfidence: String?

    let maxLoss: Double?
    let riskPercent: Double?

    let maxDailyLossAllowed: Double?
    let maxTotalLossAllowed: Double?
    let payoutTarget: Double?

    let openedAt: String
    let isOpen: Bool
    let notes: String?

    let createdAt: String
    let closedAt: String?
    let exitPrice: Double?
    let lastUpdatedAt: String?

    var marketDisplaySymbol: String {
        if let displaySymbol, !displaySymbol.isEmpty {
            return displaySymbol
        }
        let identity = WatchSymbol.marketIdentity(symbol: symbol)
        if identity.canonicalSymbol.hasSuffix("-USD") {
            return String(identity.canonicalSymbol.dropLast(4))
        }
        return identity.displaySymbol
    }

    var providerKey: String {
        if let provider, !provider.isEmpty {
            return provider
        }
        let clean = (platform ?? "").lowercased()
        if clean.contains("kraken") { return "kraken" }
        if clean.contains("aqua") || clean.contains("match") {
            return "match_trader"
        }
        if clean.contains("ibkr") || clean.contains("interactive broker") {
            return "ibkr"
        }
        return "manual"
    }

    var brokerDisplayName: String {
        switch providerKey {
        case "kraken": return "Kraken"
        case "match_trader": return "Aqua Funding"
        case "ibkr": return "IBKR"
        default: return platform ?? "Manual"
        }
    }

    var accountNameForDisplay: String? {
        accountDisplayName ?? brokerAccountName
    }

    var knownEntryPrice: Double? {
        guard let entryPrice, entryPrice > 0 else { return nil }
        return entryPrice
    }

    var currentHoldingEconomics: CurrentHoldingEconomics {
        TradePresentationPolicy.currentHoldingEconomics(isLive: isLivePosition,
            quantity: quantity, basisKnown: knownEntryPrice != nil, valuation: marketValuation)
    }

    var isLivePosition: Bool {
        activeEligible ?? (openState == nil && isOpen)
    }

    var showsPositionSnapshot: Bool {
        if sourceMode == "manual" { return isOpen }
        return TradePresentationPolicy.showsPositionSnapshot(
            provider: providerKey, isOpen: isOpen, isLive: isLivePosition,
            source: entrySource, confirmed: brokerConfirmed, externalID: externalPositionId,
            connectionID: connectionId, accountID: canonicalAccountId ?? brokerAccountId,
            instrumentID: providerPair
        )
    }

    var workspaceAccountID: String? {
        providerKey == "ibkr" ? (canonicalAccountId ?? brokerAccountId)
            : (connectionId ?? brokerAccountId ?? accountGroupKey)
    }

    var positionTruthLabel: String {
        switch openState {
        case "stale_open": return "STALE • LAST KNOWN"
        case "source_unavailable": return "SOURCE UNAVAILABLE"
        case "live_open": return "BROKER CONFIRMED"
        default: return isLivePosition ? "LIVE" : "UNVERIFIED"
        }
    }
    
    init(
        id: UUID,
        userId: String?,
        symbol: String,
        direction: String,
        entryPrice: Double?,
        currentPrice: Double?,
        bestPrice: Double?,
        worstPrice: Double?,
        stopLoss: Double?,
        takeProfit: Double?,
        quantity: Double?,
        accountSize: Double?,
        platform: String?,
        provider: String? = nil,
        connectionId: String? = nil,
        providerSymbol: String? = nil,
        providerPair: String? = nil,
        canonicalSymbol: String? = nil,
        displaySymbol: String? = nil,
        activitySubtype: String? = nil,
        canonicalAsset: String? = nil,
        assetDisplayName: String? = nil,
        marketValue: Double? = nil,
        availableQuantity: Double? = nil,
        heldQuantity: Double? = nil,
        basisStatus: String? = nil,
        pnlStatus: String? = nil,
        brokerFreshness: String? = nil,
        brokerSnapshotAt: String? = nil,
        brokerSnapshotAgeSeconds: Double? = nil,
        accountDisplayName: String? = nil,
        accountType: String? = nil,
        canonicalAccountId: String? = nil,
        connectionMode: String? = nil,
        sourceType: String? = nil,
        entrySource: String? = nil,
        provenance: String? = nil,
        signedQuantity: Double? = nil,
        brokerConfirmed: Bool = false,
        openState: String? = nil,
        activeEligible: Bool? = nil,
        activeReason: String? = nil,
        lastBrokerConfirmationAt: String? = nil,
        brokerConfirmationAgeSeconds: Double? = nil,
        lastBrokerSyncFailedAt: String? = nil,
        costBasisAvailable: Bool = true,
        pnlAvailable: Bool = false,
        priceSource: String? = nil,
        priceFreshness: String? = nil,
        priceUpdatedAt: String? = nil,
        priceAgeSeconds: Double? = nil,
        brokerAccountId: String?,
        brokerAccountName: String?,
        brokerAccountNumberLast4: String?,
        externalPositionId: String? = nil,
        accountGroupKey: String?,
        parentTradeGroupId: String?,
        openPnl: Double?,
        realizedPnl: Double?,
        grossPnl: Double? = nil,
        netPnl: Double? = nil,
        commissionPaid: Double? = nil,
        feesPaid: Double? = nil,
        spreadCost: Double? = nil,
        swapFee: Double? = nil,
        exchangeFee: Double? = nil,
        secFee: Double? = nil,
        routingFee: Double? = nil,
        exitPriceConfirmed: Bool,
        closeSource: String?,
        closeConfidence: String?,
        maxLoss: Double?,
        riskPercent: Double?,
        maxDailyLossAllowed: Double?,
        maxTotalLossAllowed: Double?,
        payoutTarget: Double?,
        openedAt: String,
        isOpen: Bool,
        notes: String?,
        createdAt: String,
        closedAt: String?,
        exitPrice: Double?,
        lastUpdatedAt: String?
    ) {
        self.id = id
        self.userId = userId
        self.symbol = symbol
        self.direction = direction
        self.entryPrice = entryPrice
        self.currentPrice = currentPrice
        self.bestPrice = bestPrice
        self.worstPrice = worstPrice
        self.stopLoss = stopLoss
        self.takeProfit = takeProfit
        self.quantity = quantity
        self.accountSize = accountSize
        self.platform = platform
        self.provider = provider
        self.connectionId = connectionId
        self.providerSymbol = providerSymbol
        self.providerPair = providerPair
        self.canonicalSymbol = canonicalSymbol
        self.displaySymbol = displaySymbol
        self.activitySubtype = activitySubtype
        self.canonicalAsset = canonicalAsset
        self.assetDisplayName = assetDisplayName
        self.marketValue = marketValue
        self.availableQuantity = availableQuantity
        self.heldQuantity = heldQuantity
        self.basisStatus = basisStatus
        self.pnlStatus = pnlStatus
        self.brokerFreshness = brokerFreshness
        self.brokerSnapshotAt = brokerSnapshotAt
        self.brokerSnapshotAgeSeconds = brokerSnapshotAgeSeconds
        self.accountDisplayName = accountDisplayName
        self.accountType = accountType
        self.canonicalAccountId = canonicalAccountId
        self.connectionMode = connectionMode
        self.sourceType = sourceType
        self.entrySource = entrySource
        self.provenance = provenance
        self.signedQuantity = signedQuantity
        self.brokerConfirmed = brokerConfirmed
        self.openState = openState
        self.activeEligible = activeEligible
        self.activeReason = activeReason
        self.lastBrokerConfirmationAt = lastBrokerConfirmationAt
        self.brokerConfirmationAgeSeconds = brokerConfirmationAgeSeconds
        self.lastBrokerSyncFailedAt = lastBrokerSyncFailedAt
        self.costBasisAvailable = costBasisAvailable
        self.pnlAvailable = pnlAvailable
        self.priceSource = priceSource
        self.priceFreshness = priceFreshness
        self.priceUpdatedAt = priceUpdatedAt
        self.priceAgeSeconds = priceAgeSeconds
        self.brokerAccountId = brokerAccountId
        self.brokerAccountName = brokerAccountName
        self.brokerAccountNumberLast4 = brokerAccountNumberLast4
        self.externalPositionId = externalPositionId
        self.accountGroupKey = accountGroupKey
        self.parentTradeGroupId = parentTradeGroupId
        self.openPnl = openPnl
        self.realizedPnl = realizedPnl
        self.grossPnl = grossPnl
        self.netPnl = netPnl
        self.commissionPaid = commissionPaid
        self.feesPaid = feesPaid
        self.spreadCost = spreadCost
        self.swapFee = swapFee
        self.exchangeFee = exchangeFee
        self.secFee = secFee
        self.routingFee = routingFee
        self.exitPriceConfirmed = exitPriceConfirmed
        self.closeSource = closeSource
        self.closeConfidence = closeConfidence
        self.maxLoss = maxLoss
        self.riskPercent = riskPercent
        self.maxDailyLossAllowed = maxDailyLossAllowed
        self.maxTotalLossAllowed = maxTotalLossAllowed
        self.payoutTarget = payoutTarget
        self.openedAt = openedAt
        self.isOpen = isOpen
        self.notes = notes
        self.createdAt = createdAt
        self.closedAt = closedAt
        self.exitPrice = exitPrice
        self.lastUpdatedAt = lastUpdatedAt
    }

    enum CodingKeys: String, CodingKey {
        case sourceMode = "source_mode"
        case markSource = "mark_source"
        case markStatus = "mark_status"
        case marketValuation = "market_valuation"
        case assetClass = "asset_class", lastKnownValuation = "last_known_valuation"
        case markAt = "mark_at"
        case marketMarkPrice = "market_mark_price"
        case marketMarkNetPnl = "market_mark_net_pnl"
        case id
        case userId = "user_id"

        case symbol
        case direction

        case entryPrice = "entry_price"
        case currentPrice = "current_price"

        case bestPrice = "best_price"
        case worstPrice = "worst_price"

        case stopLoss = "stop_loss"
        case takeProfit = "take_profit"

        case quantity
        case accountSize = "account_size"
        case platform
        case provider
        case connectionId = "connection_id"
        case providerSymbol = "provider_symbol"
        case providerPair = "provider_pair"
        case canonicalSymbol = "canonical_symbol"
        case displaySymbol = "display_symbol"
        case activitySubtype = "activity_subtype"
        case canonicalAsset = "canonical_asset"
        case assetDisplayName = "asset_display_name"
        case marketValue = "market_value"
        case availableQuantity = "available_quantity"
        case heldQuantity = "held_quantity"
        case basisStatus = "basis_status"
        case pnlStatus = "pnl_status"
        case brokerFreshness = "broker_freshness"
        case brokerSnapshotAt = "broker_snapshot_at"
        case brokerSnapshotAgeSeconds = "broker_snapshot_age_seconds"
        case accountDisplayName = "account_display_name"
        case accountType = "account_type"
        case currency
        case diagnosticAccountAlias = "diagnostic_account_alias"
        case canonicalAccountId = "canonical_account_id"
        case connectionMode = "connection_mode"
        case sourceType = "source_type"
        case entrySource = "entry_source"
        case provenance
        case signedQuantity = "signed_quantity"
        case brokerConfirmed = "broker_confirmed"
        case openState = "open_state"
        case activeEligible = "active_eligible"
        case activeReason = "active_reason"
        case lastBrokerConfirmationAt = "last_broker_confirmation_at"
        case brokerConfirmationAgeSeconds = "broker_confirmation_age_seconds"
        case lastBrokerSyncFailedAt = "last_broker_sync_failed_at"
        case costBasisAvailable = "cost_basis_available"
        case pnlAvailable = "pnl_available"
        case priceSource = "price_source"
        case priceFreshness = "price_freshness"
        case priceUpdatedAt = "price_updated_at"
        case priceAgeSeconds = "price_age_seconds"

        case brokerAccountId = "broker_account_id"
        case brokerAccountName = "broker_account_name"
        case brokerAccountNumberLast4 = "broker_account_number_last4"
        case externalPositionId = "external_position_id"

        case accountGroupKey = "account_group_key"
        case parentTradeGroupId = "parent_trade_group_id"

        case openPnl = "open_pnl"
        case realizedPnl = "realized_pnl"
        
        case grossPnl = "gross_pnl"
        case netPnl = "net_pnl"
        case commissionPaid = "commission_paid"
        case feesPaid = "fees_paid"
        case spreadCost = "spread_cost"
        case swapFee = "swap_fee"
        case exchangeFee = "exchange_fee"
        case secFee = "sec_fee"
        case routingFee = "routing_fee"

        case exitPriceConfirmed = "exit_price_confirmed"
        case closeSource = "close_source"
        case closeConfidence = "close_confidence"

        case maxLoss = "max_loss"
        case riskPercent = "risk_percent"

        case maxDailyLossAllowed = "max_daily_loss_allowed"
        case maxTotalLossAllowed = "max_total_loss_allowed"
        case payoutTarget = "payout_target"

        case openedAt = "opened_at"
        case isOpen = "is_open"
        case notes

        case createdAt = "created_at"
        case closedAt = "closed_at"
        case exitPrice = "exit_price"
        case lastUpdatedAt = "last_updated_at"
    }
}

extension LoggedTradeResponse {
    var brokerInstrumentContext: BrokerInstrumentContext? {
        BrokerInstrumentContext(
            provider: providerKey,
            connectionID: connectionId ?? brokerAccountId,
            providerPair: providerPair,
            canonicalSymbol: canonicalSymbol
                ?? WatchSymbol.marketIdentity(symbol: symbol).canonicalSymbol,
            canonicalAsset: canonicalAsset,
            displayName: assetDisplayName ?? marketDisplaySymbol,
            accountID: canonicalAccountId ?? brokerAccountId
        )
    }
}

struct PortfolioMarkResponse: Codable, Identifiable {
    var valuation: AcceptedValuation? = nil
    let tradeId: String
    let symbol: String
    let providerSymbol: String?
    let canonicalSymbol: String?
    let displaySymbol: String?
    let provider: String
    let currentPrice: Double?
    let marketValue: Double?
    let openPnl: Double?
    let netPnl: Double?
    let source: String
    let freshness: String
    let elapsedMs: Int
    let markedAt: String?

    var id: String { tradeId }

    enum CodingKeys: String, CodingKey {
        case tradeId = "trade_id"
        case symbol, valuation
        case providerSymbol = "provider_symbol"
        case canonicalSymbol = "canonical_symbol"
        case displaySymbol = "display_symbol"
        case provider
        case currentPrice = "current_price"
        case marketValue = "market_value"
        case openPnl = "open_pnl"
        case netPnl = "net_pnl"
        case source
        case freshness
        case elapsedMs = "elapsed_ms"
        case markedAt = "marked_at"
    }
}

struct PortfolioMarkToMarketResponse: Codable {
    let success: Bool
    let positionCount: Int
    let updatedCount: Int
    let marks: [PortfolioMarkResponse]

    enum CodingKeys: String, CodingKey {
        case success
        case positionCount = "position_count"
        case updatedCount = "updated_count"
        case marks
    }
}

// MARK: - Quote

struct QuoteResponse: Codable {
    var valuation: AcceptedValuation? = nil
    var acceptedValuation: AcceptedValuation {
        // Old backend quote timestamps may have been receipt-derived.
        valuation ?? AcceptedValuation(instrument: symbol, price: price, provider: priceProvider ?? provider,
            receivedAt: receivedAt, forcedStale: isStale)
    }
    var brokerContext: BrokerContextSnapshot? = nil
    let symbol: String
    let displaySymbol: String
    let instrumentName: String
    let instrumentDetail: String
    let assetClass: String
    let price: Double?
    let change: Double?
    let percentChange: Double?
    let previousClose: Double?
    let open: Double?
    let high: Double?
    let low: Double?
    let volume: Int?
    let currency: String?
    let marketState: String?
    let freshness: String
    let lastUpdated: String?
    let priceLabel: String
    let provider: String?
    let priceProvider: String?
    let sessionProvider: String?
    let candleProvider: String?
    let brokerMarkProvider: String?
    let observedAt: String?
    let receivedAt: String?
    let ageSeconds: Double?
    let isStale: Bool?

    enum CodingKeys: String, CodingKey {
        case brokerContext = "broker_context"
        case symbol, valuation
        case displaySymbol = "display_symbol"
        case instrumentName = "instrument_name"
        case instrumentDetail = "instrument_detail"
        case assetClass = "asset_class"
        case price
        case change
        case percentChange = "percent_change"
        case previousClose = "previous_close"
        case open
        case high
        case low
        case volume
        case currency
        case marketState = "market_state"
        case freshness
        case lastUpdated = "last_updated"
        case priceLabel = "price_label"
        case provider
        case priceProvider = "price_provider"
        case sessionProvider = "session_provider"
        case candleProvider = "candle_provider"
        case brokerMarkProvider = "broker_mark_provider"
        case observedAt = "observed_at"
        case receivedAt = "received_at"
        case ageSeconds = "age_seconds"
        case isStale = "is_stale"
    }
}

// MARK: - Trade Alert Request

struct TradeAlertRequest: Codable {
    let positionId: String?
    let tradeId: String?
    let accountId: String?
    let symbol: String
    let direction: String
    let entryPrice: Double
    let currentBrokerPrice: Double?
    let currentAppPrice: Double?
    let quantity: Double?
    let accountSize: Double?
    let cashAvailable: Double?
    let buyingPower: Double?
    let stopLoss: Double?
    let takeProfit: Double?
    let accountType: String?
    let broker: String?
    let executionAvailability: String?
    let dailyPnl: Double?
    let openPnl: Double?
    let peakOpenPnl: Double?
    let realizedPnl: Double?
    let maxDailyLossAllowed: Double?
    let maxTotalLossAllowed: Double?
    let payoutTarget: Double?
    let notes: String?

    enum CodingKeys: String, CodingKey {
        case positionId = "position_id"
        case tradeId = "trade_id"
        case accountId = "account_id"
        case symbol
        case direction
        case entryPrice = "entry_price"
        case currentBrokerPrice = "current_broker_price"
        case currentAppPrice = "current_app_price"
        case quantity
        case accountSize = "account_size"
        case cashAvailable = "cash_available"
        case buyingPower = "buying_power"
        case stopLoss = "stop_loss"
        case takeProfit = "take_profit"
        case accountType = "account_type"
        case broker
        case executionAvailability = "execution_availability"
        case dailyPnl = "daily_pnl"
        case openPnl = "open_pnl"
        case peakOpenPnl = "peak_open_pnl"
        case realizedPnl = "realized_pnl"
        case maxDailyLossAllowed = "max_daily_loss_allowed"
        case maxTotalLossAllowed = "max_total_loss_allowed"
        case payoutTarget = "payout_target"
        
        case notes
    }
}

// MARK: - Trade Alert Response

struct TradeAlertResponse: Codable {
    let symbol: String
    let displaySymbol: String?
    let alertType: String
    let severity: String
    let title: String
    let message: String
    let flavor: String?
    let decision: String
    let confidence: Int
    var confidenceAvailable: Bool? = nil
    var availableConfidence: Int? { confidenceAvailable == false ? nil : confidence }
    let marketPhase: String?
    let tradeState: String?
    let responseRequiredWithinSeconds: Int?
    let accountType: String?
    let broker: String?

    let reasons: [String]
    let warnings: [String]
    let actions: [String]

    let needsUserResponse: Bool
    let responseOptions: [String]

    let flashAlert: Bool?
    let soundAlert: Bool?
    let lockTradeButton: Bool?

    let probabilityLabel: String?
    let probabilityDetail: String?
    let recoveryChance: Double?
    let failureRate: Double?
    let sessionHighSwept: Bool?
    let sessionLowSwept: Bool?
    let sessionContext: String?
    let learningInsight: String?
    let journalLesson: String?
    let priceSource: String?

    let setupBias: String?
    let setupQuality: String?
    let tradeTiming: String?
    let plainEnglishRead: String?

    let recoveryModeActive: Bool?
    let recoveryTarget: Double?
    let remainingDailyRisk: Double?
    let recommendedMaxSize: Double?
    let stopTradingToday: Bool?
    let notificationEligible: Bool?
    let profitProtectionState: String?
    let profitGivebackPercent: Double?
    let profitStateChanged: Bool?
    
    let scenario: String?
    let scenarioConfidence: Int?
    let entryGrade: Int?
    let canEnter: Bool?
    let nextExpectedEvent: String?

    enum CodingKeys: String, CodingKey {
        case symbol
        case displaySymbol = "display_symbol"
        case alertType = "alert_type"
        case severity
        case title
        case message
        case flavor
        case decision
        case confidence
        case confidenceAvailable = "confidence_available"
        case marketPhase = "market_phase"
        case tradeState = "trade_state"
        case responseRequiredWithinSeconds = "response_required_within_seconds"
        case accountType = "account_type"
        case broker
        case reasons
        case warnings
        case actions
        case needsUserResponse = "needs_user_response"
        case responseOptions = "response_options"
        case flashAlert = "flash_alert"
        case soundAlert = "sound_alert"
        case lockTradeButton = "lock_trade_button"

        case probabilityLabel = "probability_label"
        case probabilityDetail = "probability_detail"
        case recoveryChance = "recovery_chance"
        case failureRate = "failure_rate"
        case sessionHighSwept = "session_high_swept"
        case sessionLowSwept = "session_low_swept"
        case sessionContext = "session_context"
        case learningInsight = "learning_insight"
        case journalLesson = "journal_lesson"
        case priceSource = "price_source"

        case setupBias = "setup_bias"
        case setupQuality = "setup_quality"
        case tradeTiming = "trade_timing"
        case plainEnglishRead = "plain_english_read"

        case recoveryModeActive = "recovery_mode_active"
        case recoveryTarget = "recovery_target"
        case remainingDailyRisk = "remaining_daily_risk"
        case recommendedMaxSize = "recommended_max_size"
        case stopTradingToday = "stop_trading_today"
        case notificationEligible = "notification_eligible"
        case profitProtectionState = "profit_protection_state"
        case profitGivebackPercent = "profit_giveback_percent"
        case profitStateChanged = "profit_state_changed"
        
        case scenario
        case scenarioConfidence = "scenario_confidence"
        case entryGrade = "entry_grade"
        case canEnter = "can_enter"
        case nextExpectedEvent = "next_expected_event"
    }
}

// MARK: - Trade Action Requests

struct BrokerPriceUpdateRequest: Codable {
    let currentPrice: Double
    let notes: String?

    enum CodingKeys: String, CodingKey {
        case currentPrice = "current_price"
        case notes
    }
}

struct TradeCloseRequest: Codable {
    let exitPrice: Double?
    let closeReason: String?
    let closeSource: String?
    let closeConfidence: String?
    let exitPriceConfirmed: Bool
    let notes: String?

    enum CodingKeys: String, CodingKey {
        case exitPrice = "exit_price"
        case closeReason = "close_reason"
        case closeSource = "close_source"
        case closeConfidence = "close_confidence"
        case exitPriceConfirmed = "exit_price_confirmed"
        case notes
    }
}

struct TradeReduceRequest: Codable {
    var exitPriceConfirmed: Bool = false
    let newQuantity: Double
    let currentPrice: Double?
    let notes: String?

    enum CodingKeys: String, CodingKey {
        case exitPriceConfirmed = "exit_price_confirmed"
        case newQuantity = "new_quantity"
        case currentPrice = "current_price"
        case notes
    }
}

struct TradeAddRequest: Codable {
    let addQuantity: Double
    let currentPrice: Double?
    let notes: String?

    enum CodingKeys: String, CodingKey {
        case addQuantity = "add_quantity"
        case currentPrice = "current_price"
        case notes
    }
}

struct StopLossHitRequest: Codable {
    let exitPrice: Double?
    let notes: String?

    enum CodingKeys: String, CodingKey {
        case exitPrice = "exit_price"
        case notes
    }
}

struct TakeProfitHitRequest: Codable {
    let exitPrice: Double?
    let notes: String?

    enum CodingKeys: String, CodingKey {
        case exitPrice = "exit_price"
        case notes
    }
}

// MARK: - Trade Stats

struct TradeStatsSummaryResponse: Codable {
    let totalClosedTrades: Int
    let winningTrades: Int
    let losingTrades: Int
    let flatTrades: Int

    let winRate: Double
    let totalRealizedPnl: Double
    let avgWin: Double?
    let avgLoss: Double?

    let protectedProfitTrades: Int
    let majorGivebackTrades: Int
    let missedBestExitTrades: Int

    let openTrades: Int
    let totalOpenPnl: Double?
    let knownOpenPnl: Double?
    var displayOpenPnl: Double? {
        if openTrades > 0, openPnlUnavailableCount == openTrades { return nil }
        return knownOpenPnl ?? totalOpenPnl
    }
    
    let totalGrossPnl: Double?
    let totalNetPnl: Double?
    let totalCommissionPaid: Double?
    let totalFeesPaid: Double?
    let totalSupportedCosts: Double?
    let currency: String?
    let openCurrency: String?
    let monetaryTotalsComparable: Bool?
    let openMonetaryTotalsComparable: Bool?
    let unconfirmedClosedTrades: Int?
    let openPnlUnavailableCount: Int?

    enum CodingKeys: String, CodingKey {
        case totalClosedTrades = "total_closed_trades"
        case winningTrades = "winning_trades"
        case losingTrades = "losing_trades"
        case flatTrades = "flat_trades"
        case winRate = "win_rate"
        case totalRealizedPnl = "total_realized_pnl"
        case avgWin = "avg_win"
        case avgLoss = "avg_loss"
        case protectedProfitTrades = "protected_profit_trades"
        case majorGivebackTrades = "major_giveback_trades"
        case missedBestExitTrades = "missed_best_exit_trades"
        case openTrades = "open_trades"
        case totalOpenPnl = "total_open_pnl"
        case knownOpenPnl = "known_open_pnl"
        
        case totalGrossPnl = "total_gross_pnl"
        case totalNetPnl = "total_net_pnl"
        case totalCommissionPaid = "total_commission_paid"
        case totalFeesPaid = "total_fees_paid"
        case currency
        case openCurrency = "open_currency"
        case monetaryTotalsComparable = "monetary_totals_comparable"
        case openMonetaryTotalsComparable = "open_monetary_totals_comparable"
        case totalSupportedCosts = "total_supported_costs"
        case unconfirmedClosedTrades = "unconfirmed_closed_trades"
        case openPnlUnavailableCount = "open_pnl_unavailable_count"
    }
}
