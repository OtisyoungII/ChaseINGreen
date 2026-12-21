import Foundation

struct RHConnection: Decodable, Identifiable { let id: String; let name: String; let status: String; let last_sync_at: String? }
struct RHConnections: Decodable { let connections: [RHConnection]; let onboarding_owner: String? }
struct RHTruth: Decodable {
    let connection: RHConnection
    let accounts: [RHAccountTruth]
    let diagnostics: Diagnostics?
    enum CodingKeys: CodingKey { case connection, accounts, diagnostics }
    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        connection = try values.decode(RHConnection.self, forKey: .connection)
        accounts = try values.decode([RHAccountTruth].self, forKey: .accounts)
        diagnostics = try? values.decode(Diagnostics.self, forKey: .diagnostics)
    }
    struct Diagnostics: Decodable {
        let requests: [Request]?
        let stage: String?
        struct Request: Decodable {
            let endpoint_category, category, response_received_at: String?
            let provider_http_status: Int?
        }
    }

    // Older market projections omit V2 bid/ask. Use only the actual response
    // receipt for the same completed refresh. Never use account time as quote time.
    func book(for item: RHAccountTruth, now: Date) -> [RHMarket] {
        guard item.current(connection, now: now), let receipt = item.receipt,
              item.endpoint_health?.quotes == "HEALTHY", item.endpoint_health?.products == "HEALTHY",
              diagnostics?.stage == "COMPLETE", let requests = diagnostics?.requests,
              let quotes = item.quotes, quotes.count <= 20, let pairs = item.pairs else { return [] }
        let reads = requests.filter { $0.endpoint_category == "marketdata/best_bid_ask" }
        guard reads.count == 1, let read = reads.first, read.category == "SUCCESS", read.provider_http_status == 200,
              let raw = read.response_received_at, let stamp = RobinhoodTradeProposal.date(raw),
              stamp <= receipt, (0..<15).contains(now.timeIntervalSince(stamp)) else { return [] }
        return quotes.compactMap { q in
            guard q.symbol.hasSuffix("-USD"), quotes.filter({ $0.symbol == q.symbol }).count == 1,
                  pairs.filter({ $0.symbol == q.symbol && $0.is_api_tradable == true }).count == 1,
                  q.bid.value > 0, q.bid.value < q.ask.value else { return nil }
            return RHMarket(native: q.symbol, bid: q.bid.value, ask: q.ask.value,
                observed: stamp.timeIntervalSince1970, expires: stamp.timeIntervalSince1970 + 15, executable: false)
        }
    }
}
struct RHBook: Decodable {
    let symbol: String
    let bid, ask: RHDecimal
}
struct RHAccountTruth: Decodable {
    let snapshot: RHSnapshot
    let pairs: [RHRetainedPair]?
    let observed_at: String?
    let endpoint_health: Health?
    let quotes: [RHBook]?
    struct Health: Decodable { let authentication, accounts, quotes, products: String?; let holdings, orders: [String:String]? }
    enum CodingKeys: String, CodingKey { case snapshot, pairs, observed_at, endpoint_health, quotes }
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        snapshot = try c.decode(RHSnapshot.self, forKey: .snapshot)
        quotes = try? c.decode([RHBook].self, forKey: .quotes)
        pairs = try? c.decode([RHRetainedPair].self, forKey: .pairs)
        observed_at = try? c.decode(String.self, forKey: .observed_at)
        endpoint_health = try? c.decode(Health.self, forKey: .endpoint_health)
    }
}
struct RHRetainedPair: Decodable {
    let symbol: String
    let is_api_tradable: Bool?
    let min_order_size: String?
    let max_order_size: String?
    let asset_increment: String?
    let quote_increment: String?
    enum CodingKeys: String, CodingKey { case symbol, is_api_tradable, min_order_size, max_order_size, asset_increment, quote_increment }
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        symbol = try c.decode(String.self, forKey: .symbol)
        is_api_tradable = try? c.decode(Bool.self, forKey: .is_api_tradable)
        func text(_ key: CodingKeys) -> String? {
            if let value = try? c.decode(String.self, forKey: key) { return value }
            return (try? c.decode(Double.self, forKey: key)).map { String($0) }
        }
        min_order_size = text(.min_order_size); max_order_size = text(.max_order_size)
        asset_increment = text(.asset_increment); quote_increment = text(.quote_increment)
    }
}
struct RHIdentity: Decodable {
    let owner, broker, provider, connection_id, native_account_id: String
    let canonical_account_id, instrument_id, symbol, currency: String?

    func matches(_ other: Self) -> Bool {
        owner == other.owner && provider == other.provider && broker == other.broker &&
        connection_id == other.connection_id && canonical_account_id == other.canonical_account_id &&
        native_account_id == other.native_account_id
    }
}
struct RHAccount: Decodable {
    let identity: RHIdentity
    let freshness, received_at, session, status, source: String
    let buying_power: Double?
    let visible, active: Bool?
}
struct RHPosition: Decodable { let identity: RHIdentity; let quantity: Double? }
struct RHOrder: Decodable {
    let identity: RHIdentity
    let order_id, side: String
    let order_status: String?
}
struct RHSnapshot: Decodable {
    let account: RHAccount
    let positions: [RHPosition]
    let orders: [RHOrder]
    let positions_complete, orders_complete: Bool

    var holdings: [RHPosition]? {
        guard positions_complete, positions.allSatisfy({ $0.identity.matches(account.identity) && ($0.quantity ?? -1) >= 0 }) else { return nil }
        return positions.filter { ($0.quantity ?? 0) > 0 }
    }
    struct Counts: Equatable {
        var open = 0, partial = 0, pending = 0, completed = 0, canceled = 0, failed = 0
    }
    var counts: Counts? {
        guard orders_complete, Set(orders.map(\.order_id)).count == orders.count else { return nil }
        var result = Counts()
        for order in orders {
            guard order.identity.matches(account.identity), !order.order_id.isEmpty else { return nil }
            switch order.order_status {
            case "open": result.open += 1
            case "partially_filled": result.partial += 1
            case "pending": result.pending += 1
            case "filled": result.completed += 1
            case "canceled": result.canceled += 1
            case "failed": result.failed += 1
            default: return nil
            }
        }
        return result
    }
}

extension RHConnection {
    var lastSuccess: Date? {
        guard let stamp = last_sync_at else { return nil }
        // The connection column is naive UTC. Snapshot receipts carry their offset.
        return RobinhoodTradeProposal.date(stamp) ?? RobinhoodTradeProposal.date(stamp + "Z")
    }
}

extension RHTruth {
    func selected(owner: String, connectionID: UUID, accountID: UUID, native: String) -> RHAccountTruth? {
        guard UUID(uuidString: connection.id) == connectionID, !native.isEmpty else { return nil }
        let matches = accounts.filter {
            let id = $0.snapshot.account.identity
            return UUID(uuidString: id.canonical_account_id ?? "") == accountID
        }
        guard matches.count == 1, let item = matches.first else { return nil }
        let id = item.snapshot.account.identity
        guard id.owner == owner, id.broker == "robinhood", id.provider == "robinhood",
              UUID(uuidString: id.connection_id) == connectionID, id.native_account_id == native else { return nil }
        return item
    }
}

extension RHAccountTruth {
    var receipt: Date? { RobinhoodTradeProposal.date(snapshot.account.received_at) }
    func current(_ connection: RHConnection, now: Date) -> Bool {
        let a = snapshot.account
        guard ["CONNECTED", "CONNECTED_PARTIAL"].contains(connection.status),
              a.identity.connection_id.lowercased() == connection.id.lowercased(),
              a.identity.provider == "robinhood", a.identity.broker == "robinhood",
              a.session == "VERIFIED", a.visible == true, a.status == "OBSERVED",
              a.source == "robinhood_crypto_v2", a.freshness == "FRESH",
              let date = receipt, let observed_at, RobinhoodTradeProposal.date(observed_at) == date,
              connection.lastSuccess == date, (0..<60).contains(now.timeIntervalSince(date)) else { return false }
        if let health = endpoint_health, health.authentication != nil {
            return health.authentication == "HEALTHY" && health.accounts == "HEALTHY"
        }
        return true
    }
    var verifiedHoldings: [RHPosition]? {
        if let state = endpoint_health?.holdings?[snapshot.account.identity.native_account_id], state != "HEALTHY" { return nil }
        return snapshot.holdings
    }
    var verifiedCounts: RHSnapshot.Counts? {
        if let state = endpoint_health?.orders?[snapshot.account.identity.native_account_id], state != "HEALTHY" { return nil }
        return snapshot.counts
    }
}

struct RHMarket: Decodable {
    let native: String
    let bid, ask: Decimal
    let observed, expires: Double
    let executable: Bool
    func fresh(at now: Double, receipt: Double) -> Bool {
        bid > 0 && bid < ask && observed <= receipt && observed <= now &&
        now < min(expires, observed + 15) && !executable
    }
}
struct RHProfile: Decodable {
    let accountId, connectionId: UUID
    let provider, product: String
    let snapshotCurrent: Bool
    let receivedAt, expiresAt: Double
    let providerStatus, currency: String?
    let apiTradable, withholding: Bool?
    let executionAuthorized: Bool
    let pendingOrders: Int?
    let riskRemainingUsd: [String: Double?]?
    let feeRatio: RHDecimal?
}
struct RHDecimal: Decodable {
    let value: Decimal
    init(from decoder: Decoder) throws {
        let c = try decoder.singleValueContainer()
        if let number = try? c.decode(Decimal.self) { value = number; return }
        let text = try c.decode(String.self)
        guard text.range(of: #"^[0-9]+(\.[0-9]+)?$"#, options: .regularExpression) != nil,
              let number = Decimal(string: text, locale: Locale(identifier:"en_US_POSIX")) else {
            throw DecodingError.dataCorruptedError(in: c, debugDescription:"Invalid decimal")
        }
        value = number
    }
}

struct RHMarketRead: Decodable {
    let accountId, connectionId: UUID
    let provider, action: String
    let available, executionAuthority, executionEligible: Bool
    let receivedAt, expires: Double?
    let intelligence: RHProfile?
    let marketData: [RHMarket]?

    func matches(account: UUID, connection: UUID, receipt: Date, now: Date) -> Bool {
        let t = now.timeIntervalSince1970
        guard available, accountId == account, connectionId == connection, provider == "robinhood",
              action == "NO_TRADE", !executionAuthority, !executionEligible,
              let receivedAt, let expires, abs(receivedAt - receipt.timeIntervalSince1970) < 0.001,
              receivedAt <= t, t < min(expires, receivedAt + 60) else { return false }
        guard let p = intelligence else { return true }
        return p.accountId == account && p.connectionId == connection && p.snapshotCurrent &&
            p.provider == provider && p.product == "spot_crypto" && p.receivedAt == receivedAt &&
            t < p.expiresAt && !p.executionAuthorized
    }
}

enum RHReadFailure: Error {
    case binding, stale, authentication
    static func message(_ error: Error) -> String {
        if let reason = error as? RHReadFailure {
            switch reason {
            case .binding: return "Robinhood account identity unavailable. Refresh the account list."
            case .stale: return "Robinhood did not return a current authenticated account snapshot."
            case .authentication: return "Robinhood authentication failed. Check the saved connection."
            }
        }
        let failure = error as NSError
        if failure.domain == NSURLErrorDomain { return "Network unavailable. Check your connection and retry." }
        if error is DecodingError { return "Robinhood returned incomplete or incompatible account data." }
        switch failure.code {
        case 401: return "Sign in to ChaseINGreen again."
        case 403: return "This sign-in does not have Robinhood access."
        case 404, 409: return "Account binding unavailable. Refresh your account list."
        case 429: return "Robinhood read cooldown active. Wait before syncing again."
        case 500...599: return "Robinhood service unavailable (HTTP \(failure.code)). Try again later."
        default: return "Unable to verify the account. Check your sign-in and retry."
        }
    }
}
