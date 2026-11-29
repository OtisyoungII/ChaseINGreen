import SwiftUI

/// Shared retained-truth presentation. No valuation, order or provider requests.
struct NormalizedPositionCard: View {
    let position: LoggedTradeResponse
    var accountLabel: String? = nil
    var showDiagnostics = false
    private var spot: Bool { position.activitySubtype == "spotHolding" }
    private var equity: Bool { BrokerPositionPresentation.isEquityHolding(provider: position.providerKey, assetClass: position.assetClass) }
    private var holding: Bool { spot || equity }
    private var retained: AcceptedValuation? {
        position.activeEligible == false || position.brokerFreshness == "stale" ? position.lastKnownValuation : nil
    }
    private var displayAccount: String {
        if let accountLabel { return accountLabel }
        if position.providerKey == "ibkr" {
            // Legacy account_display_name contains the legal provider name, not a saved alias.
            return BrokerPositionPresentation.ibkrAccountLabel(alias: nil,
                nativeID: position.brokerAccountNumberLast4 ?? position.brokerAccountId,
                classification: position.accountType)
        }
        return position.accountDisplayName ?? position.brokerAccountName ?? "Account unavailable"
    }
    private func value(_ number: Double?) -> String { number == nil ? "—" : MarketNumberFormat.price(number) }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                Text(position.marketDisplaySymbol).font(.headline)
                Spacer()
                Text(spot ? "Spot holding" : equity ? ((position.signedQuantity ?? 0) < 0 ? "Short stock position" : "Stock holding") : position.direction).font(.caption.bold())
            }
            Text("\(position.brokerDisplayName) · \(displayAccount)")
                .font(.caption).foregroundStyle(.secondary)
            LabeledContent("Quantity", value: MarketNumberFormat.quantity(position.quantity))
            if spot {
                LabeledContent("Available", value: MarketNumberFormat.quantity(position.availableQuantity))
                LabeledContent("Reserved", value: MarketNumberFormat.quantity(position.heldQuantity))
            }
            LabeledContent(holding ? "Cost basis / unit" : "Entry", value: value(holding && position.costBasisAvailable != true ? nil : position.knownEntryPrice))
            LabeledContent("Last-known price", value: value(position.currentPrice))
            LabeledContent(retained == nil ? "Reported market value" : "Last-known market value",
                value: MarketNumberFormat.currency(retained?.marketValue ?? position.marketValue, code: position.currency))
            LabeledContent(retained == nil ? "Reported unrealized P/L" : "Last-known unrealized P/L",
                value: MarketNumberFormat.currency(retained?.netPnl ?? (position.pnlAvailable == true ? position.openPnl : nil), code: position.currency))
            Text("Position observed: \(observedTime)").foregroundStyle(.secondary)
            if position.activeEligible == false || position.brokerFreshness == "stale" {
                Text("Stale / unconfirmed position snapshot — not current exposure confirmation.").foregroundStyle(.orange)
            }
            Text("Currency: \(position.currency ?? "Unavailable") · retained values")
                .foregroundStyle(.secondary)
            if !holding {
                LabeledContent("Reported SL / TP", value: "\(value(position.stopLoss)) / \(value(position.takeProfit))")
                Text("Reported values alone do not verify active protection.").foregroundStyle(.secondary)
            }
            TimelineView(.periodic(from: .now, by: 15)) { timeline in
                if let valuation = position.marketValuation {
                    Text(valuation.label(at: timeline.date)).foregroundStyle(.secondary)
                } else {
                    Text("Last known · \(observedTime) · current price freshness unverified").foregroundStyle(.secondary)
                }
            }
            if showDiagnostics {
            DisclosureGroup("Evidence & reconciliation") {
                Text(basisExplanation).font(.caption)
                Text("Reconciliation: \(position.basisStatus ?? "No acquisition reconciliation supplied")")
                Text("Snapshot: \(position.brokerSnapshotAt ?? position.lastBrokerConfirmationAt ?? "Unavailable")").textSelection(.enabled)
                Text("Snapshot time records observation, not purchase time. Market value does not establish acquisition cost. — means missing, never zero.")
            }
        }
        }
        .font(.caption)
        .padding(12)
        .background(.secondary.opacity(0.07), in: RoundedRectangle(cornerRadius: 14))
    }

    private var basisExplanation: String {
        switch position.basisStatus {
        case "unknown_incomplete_history": return "Acquisition history is incomplete. Existing account synchronization must reconcile executions and ledger history before basis can be supplied."
        case "unknown_transfer_or_deposit": return "Transferred or deposited assets have unresolved acquisition cost. Transfers are not purchases or profit."
        case "unknown_quantity_mismatch": return "Known executions do not explain the full holding quantity. Unknown and known acquisition cost must not be combined."
        case "known" where position.providerKey.lowercased().contains("kraken"):
            return "Existing Kraken reconciliation uses confirmed USD fills and fees with proportional weighted-average disposal, and requires complete matching ledger/quantity history. This is reconstructed basis, not broker tax-lot advice."
        default: return "Only supplied basis is displayed. Unresolved history is not valued at the current price. Realized P/L and cash flows require separate execution and ledger evidence."
        }
    }
    private var observedTime: String {
        MarketNumberFormat.timestamp(position.brokerSnapshotAt ?? position.lastBrokerConfirmationAt)
    }

}

/// Inspection does not infer execution authority from a normalized portfolio row.
struct NormalizedPositionDetails: View {
    let position: LoggedTradeResponse
    let accessToken: String
    var accountLabel: String? = nil
    var account: BrokerAccountResponse? = nil
    @ObservedObject private var session = AuthSessionCoordinator.shared

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                NormalizedPositionCard(position: position, accountLabel: accountLabel, showDiagnostics: session.capabilityProfile?.canAccessBatCave == true)
                if session.capabilityProfile?.canAccessBatCave == true {
                Text("Account identity").font(.headline)
                Text(position.canonicalAccountId ?? position.brokerAccountId ?? "Unavailable").font(.caption).textSelection(.enabled)
                }
                NavigationLink("Analyze instrument") {
                    MarketDetailView(
                        requestSymbol: position.brokerInstrumentContext?.canonicalSymbol ?? position.symbol,
                        displayName: position.assetDisplayName ?? position.marketDisplaySymbol,
                        tradeSymbol: position.symbol,
                        accessToken: accessToken,
                        broker: position.providerKey,
                        accountKey: position.canonicalAccountId ?? position.brokerAccountId,
                        connectionID: position.connectionId,
                        instrumentID: position.providerPair ?? position.providerSymbol
                    )
                }.buttonStyle(.borderedProminent)
                if let accountID = position.canonicalAccountId, !accountID.isEmpty {
                    NavigationLink("Account journal / calendar") {
                        TradingCalendarView(accessToken: accessToken, accountKey: accountID)
                    }
                } else {
                    Text("Account-scoped history unavailable: account identity has not been verified.")
                        .font(.caption).foregroundStyle(.secondary)
                }
                Text("Calendar opens the existing account-aware history. This link does not imply every holding has reconciled transaction history.").font(.caption).foregroundStyle(.secondary)
                Text("Management").font(.headline)
                if ManualPositionManagementPolicy.permits(session.capabilityProfile),
                   let account, account.id.uuidString.lowercased() == position.canonicalAccountId?.lowercased(),
                   BrokerRoomContextPolicy.provider(account.broker) == "aqua",
                   let rawConnection = account.brokerConnectionId, let connection = UUID(uuidString: rawConnection) {
                    NavigationLink {
                        ManualPositionManagementView(account: account, connection: connection, accessToken: accessToken)
                            .id("manual|\(session.sessionGeneration)|\(account.id)|\(connection)")
                    } label: {
                        Label("Manage protection / reduce exposure", systemImage: "shield")
                    }.buttonStyle(.bordered)
                    Text("Verify current broker state in management before selecting a position or action. Execution remains subject to server authorization.")
                        .font(.caption).foregroundStyle(.secondary)
                } else {
                    Text("Management is unavailable for this account or access level. Instrument analysis remains available.")
                        .font(.callout).foregroundStyle(.secondary)
                }
            }.padding()
        }
        .navigationTitle(position.marketDisplaySymbol)
        .navigationBarTitleDisplayMode(.inline)
    }
}
