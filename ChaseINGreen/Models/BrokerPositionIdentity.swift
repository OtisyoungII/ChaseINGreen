import Foundation

/// Presentation only: classification and account matching never grant authority.
enum BrokerPositionPresentation {
    static func isEquityHolding(provider: String, assetClass: String?) -> Bool {
        provider.lowercased() == "ibkr" && ["STK", "STOCK", "ETF"].contains(assetClass?.uppercased() ?? "")
    }

    static func belongs(positionProvider: String, accountProvider: String,
                        positionCanonicalID: String?, accountCanonicalID: String,
                        positionNativeID: String?, accountNativeID: String,
                        positionConnectionID: String?, accountConnectionID: String?) -> Bool {
        guard positionProvider.lowercased() == accountProvider.lowercased() else { return false }
        if let p = positionConnectionID, let a = accountConnectionID,
           p.lowercased() != a.lowercased() { return false }
        if let canonical = positionCanonicalID, !canonical.isEmpty {
            return canonical.lowercased() == accountCanonicalID.lowercased()
        }
        guard let native = positionNativeID, !native.isEmpty else { return false }
        return native.lowercased() == accountNativeID.lowercased()
            || native.lowercased() == accountCanonicalID.lowercased()
    }

    static func ibkrAccountLabel(alias: String?, nativeID: String?, classification: String?) -> String {
        let name = alias?.trimmingCharacters(in: .whitespacesAndNewlines)
        return AccountEquityPresentation.accountLabel(name: name?.isEmpty == false ? name : "IBKR account",
            number: nativeID, classification: classification)
    }
}

/// Stable UI identity for broker-position-scoped operations. Symbols are not
/// identities: the same instrument can exist at multiple providers/accounts.
struct BrokerPositionIdentity: Hashable, Sendable {
    let provider: String
    let accountID: String
    let positionID: String

    init(
        provider: String?,
        accountID: String?,
        positionID: String?,
        fallbackTradeID: String
    ) {
        self.provider = Self.normalized(provider, fallback: "unknown-provider")
        self.accountID = Self.normalized(accountID, fallback: "unknown-account")
        self.positionID = Self.normalized(positionID, fallback: fallbackTradeID)
    }

    var rawValue: String {
        [provider, accountID, positionID].joined(separator: "|")
    }

    private static func normalized(
        _ value: String?,
        fallback: String
    ) -> String {
        let clean = value?
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()
        return clean?.isEmpty == false ? clean! : fallback.lowercased()
    }
}
