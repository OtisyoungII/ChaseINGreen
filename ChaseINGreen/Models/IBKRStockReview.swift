import Foundation

/// The bridge supplies portfolio snapshots only. A Discover ID is never an IBKR conid.
struct IBKRStockReview: Equatable, Sendable {
    let owner: String
    let account: UUID
    let connection: UUID
    let native: String
    let instrument: String
    let symbol: String
    let venue: String?
    let provider: String
    let observation: String
    let delivery: String
    let currency: String
    let contractIdentity: String?

    // A newly linked IBKR portfolio can be available for viewing before trading is enabled.
    static func reviewable(mode: String?, status: String?, participation: String?, native: String) -> Bool {
        mode == "live" && status == "active" &&
            ["active", "available"].contains(participation ?? "") &&
            native.range(of: "^U[0-9]{5,}$", options: .regularExpression) != nil
    }

    struct Response: Decodable {
        let broker: String
        let accounts: [Snapshot]
    }

    struct Snapshot: Decodable {
        let id: UUID
        let userId, accountId: String
        let brokerConnectionId: UUID
        let broker, connectionMode, accountMode, accountStatus, participationState: String
        let visible, isActive, stale: Bool
        let dataState, connectionStatus, brokerSessionStatus: String
        let lastSuccessfulSync: String?
        let summary: Funds?
        let positionsCount: Int?
    }

    struct Funds: Decodable {
        let currency: String?
        let buyingPower, availableFunds: Double?
        let netLiquidation, cashBalance, unrealizedPnl, realizedPnl: Double?
    }

    struct Inventory: Decodable {
        let broker: String
        let positions: [Holding]
    }

    struct Holding: Decodable {
        let connectionId: UUID
        let accountId, conid, symbol: String
        let currency, lastSuccessfulSync: String?
        let stale, visible: Bool
        let position: Double
        let unrealizedPnl, marketValue, marketPrice: Double?
    }

    func holdings(_ inventory: Inventory, for row: Snapshot) -> [Holding]? {
        guard inventory.broker == "ibkr", row.id == account, row.userId == owner,
              row.accountId == native, row.brokerConnectionId == connection,
              let time = row.lastSuccessfulSync, !time.isEmpty else { return nil }
        let selected = inventory.positions.filter { $0.accountId == native }
        guard Set(selected.map(\.conid)).count == selected.count,
              selected.allSatisfy({ $0.connectionId == connection && $0.visible && !$0.stale
                  && $0.position.isFinite && $0.lastSuccessfulSync == time }) else { return nil }
        let open = selected.filter { $0.position != 0 }
        guard row.positionsCount == open.count else { return nil }
        return open.sorted { $0.symbol < $1.symbol }
    }

    // The existing gateway normalizes to UTC, then stores a timezone-less PostgreSQL timestamp.
    static func bridgeDate(_ raw: String?) -> Date? {
        guard var value = raw else { return nil }
        if value.range(of: #"^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}(?:\.\d{1,9})?$"#, options: .regularExpression) != nil {
            value += "Z"
        }
        return (try? Date.ISO8601FormatStyle(includingFractionalSeconds: true).parse(value))
            ?? (try? Date.ISO8601FormatStyle().parse(value))
    }

    func current(_ row: Snapshot, observed: Date, now: Date) -> Bool {
        verified(Response(broker: "ibkr", accounts: [row])) != nil &&
            row.dataState == "live" && row.connectionStatus == "connected" &&
            row.brokerSessionStatus == "authenticated" && !row.stale &&
            (0...180).contains(now.timeIntervalSince(observed))
    }

    func verified(_ response: Response) -> Snapshot? {
        let matches = response.accounts.filter { $0.id == account || $0.accountId == native }
        guard response.broker == "ibkr", matches.count == 1, let row = matches.first,
              row.id == account, row.accountId == native, row.userId == owner,
              row.brokerConnectionId == connection, row.broker.lowercased() == "ibkr",
              Self.reviewable(mode: row.accountMode, status: row.accountStatus,
                              participation: row.participationState, native: row.accountId),
              row.connectionMode == "local_agent", row.isActive, row.visible else { return nil }
        return row
    }

    func funds(_ row: Snapshot, observed: Date, now: Date) -> Funds? {
        guard verified(Response(broker: "ibkr", accounts: [row])) != nil,
              row.dataState == "live", row.connectionStatus == "connected",
              row.brokerSessionStatus == "authenticated", !row.stale,
              (0...180).contains(now.timeIntervalSince(observed)),
              let value = row.summary, value.currency == currency,
              value.availableFunds?.isFinite == true, value.buyingPower?.isFinite == true
        else { return nil }
        return value
    }
}

extension IBKRStockReview {
    struct ManualCapability: Decodable {
        let provider, native, mode, operation, device_key: String
        let connection, account: UUID
        let auto_trade: Bool

        func matches(_ scope: IBKRStockReview) -> Bool {
            provider == "ibkr" && mode == "manual-only" && !auto_trade &&
            operation == "protected_buy_limit" && connection == scope.connection &&
            account == scope.account && native == scope.native &&
            Data(base64Encoded: device_key)?.count == 32
        }
    }
}
