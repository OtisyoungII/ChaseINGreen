import SwiftUI

struct RobinhoodEvidencePanel: View {
    let account: BrokerAccountResponse
    let token: String
    var refresh: RHTruth?
    var refreshFailure: String?
    @State private var retained: RHTruth?
    @State private var market: RHMarketRead?
    @State private var failure: String?
    @State private var marketFailure: String?
    @State private var reload = 0
    @ObservedObject private var session = AuthSessionCoordinator.shared

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("Robinhood Crypto", systemImage: "bitcoinsign.circle").font(.headline)
            Text("Spot crypto only. Securities and options are separate.").foregroundStyle(.secondary)
            if let issue = refreshFailure ?? failure { Text(issue).foregroundStyle(.orange) }
            if let truth = retained ?? refresh, let item = account.robinhoodItem(truth) {
                TimelineView(.periodic(from: .now, by: 1)) { tick in
                    let blocked = refreshFailure != nil || failure != nil
                    RHAccountSummary(item: item, connection: truth.connection, now: tick.date, blocked: blocked)
                    if !blocked && item.current(truth.connection, now: tick.date) {
                        marketSummary(item, truth: truth, now: tick.date)
                    }
                }
            } else if failure == nil && refreshFailure == nil {
                ProgressView("Checking saved account…")
            } else {
                Text("Crypto buying power, holdings and orders unavailable.")
            }
            Button("Reload saved evidence") { reload += 1 }.buttonStyle(.bordered)
        }
        .font(.callout)
        .task(id: "\(session.sessionGeneration)|\(account.id)|\(account.brokerConnectionId ?? "")|\(refresh?.connection.last_sync_at ?? "")|\(reload)") {
            await load()
        }
    }

    @MainActor private func load() async {
        let generation = session.sessionGeneration
        market = nil
        marketFailure = nil
        do {
            let truth: RHTruth
            if let refresh, reload == 0 || retained?.connection.lastSuccess != refresh.connection.lastSuccess { truth = refresh }
            else {
                truth = try await APIService.shared.robinhoodTruth(account, token: token, generation: generation, refresh: false)
            }
            guard !Task.isCancelled, session.isCurrentSession(generation),
                  let item = account.robinhoodItem(truth), let cid = UUID(uuidString: truth.connection.id) else { return }
            retained = truth
            failure = nil
            guard item.current(truth.connection, now: Date()) else { return }
            do {
                let result = try await APIService.shared.scopedMarket(RHMarketRead.self, account: account.id,
                    connection: cid, token: token, session: generation)
                guard !Task.isCancelled, session.isCurrentSession(generation) else { return }
                market = result
            } catch {
                guard !Task.isCancelled, session.isCurrentSession(generation) else { return }
                marketFailure = RHReadFailure.message(error)
            }
        } catch {
            guard !Task.isCancelled, session.isCurrentSession(generation) else { return }
            failure = RHReadFailure.message(error)
        }
    }

    @ViewBuilder private func marketSummary(_ item: RHAccountTruth, truth: RHTruth, now: Date) -> some View {
        if let market, let stamp = item.receipt, let cid = UUID(uuidString: account.brokerConnectionId ?? ""),
           market.matches(account: account.id, connection: cid, receipt: stamp, now: now) {
            if let profile = market.intelligence {
                let allowed = profile.apiTradable == true && profile.withholding == false
                let eligibility = !allowed ? "Restricted or unverified" : profile.providerStatus == "active" ? "Buy and sell" : profile.providerStatus == "sell_only" ? "Sell only" : "Restricted or unverified"
                LabeledContent("Account API eligibility", value: eligibility)
                if let ratio = profile.feeRatio?.value, ratio >= 0, ratio < 1 {
                    LabeledContent("Reported fee rate", value: "\(ratio * 100)%")
                } else { Text("Fee tier unavailable") }
                if let pending = profile.pendingOrders {
                    LabeledContent("Pending reconciliation (includes open)", value: String(pending))
                }
                ForEach((profile.riskRemainingUsd ?? [:]).keys.sorted(), id: \.self) { key in
                    if let amount = profile.riskRemainingUsd?[key] ?? nil {
                        LabeledContent(key.replacingOccurrences(of: "_", with: " ").capitalized, value: amount.formatted(.currency(code: "USD")))
                    }
                }
            } else { Text("Account eligibility and fee tier unavailable.") }
        } else {
            Text("Eligibility and fee tier unavailable. " + (marketFailure ?? "Sync to check current terms."))
        }
        let quotes = currentBook(item, truth: truth, now: now)
        if quotes.isEmpty { Text("No current bid/ask. Sync to update.").foregroundStyle(.orange) }
        ForEach(quotes, id: \.native) { quote in
            Text(verbatim: "\(quote.native) · bid $\(quote.bid) · ask $\(quote.ask) · received \(Int(now.timeIntervalSince1970 - quote.observed))s ago")
                .monospacedDigit()
        }
        Text("Indicative prices expire after 15 seconds. Review a specific quantity for the broker estimate and fees.")
        Text("Buying power is the crypto funding ceiling. No separate spending approval or execution authority is implied.").font(.caption)
    }
    private func currentBook(_ item: RHAccountTruth, truth: RHTruth, now: Date) -> [RHMarket] {
        if let market, let stamp = item.receipt, let cid = UUID(uuidString: account.brokerConnectionId ?? ""),
           market.matches(account: account.id, connection: cid, receipt: stamp, now: now),
           let rows = market.marketData {
            return rows.filter { $0.fresh(at: now.timeIntervalSince1970, receipt: stamp.timeIntervalSince1970) }
        }
        return truth.book(for: item, now: now)
    }
}

struct RHAccountSummary: View {
    let item: RHAccountTruth
    let connection: RHConnection
    let now: Date
    var blocked = false
    var body: some View {
        let current = !blocked && item.current(connection, now: now)
        let account = item.snapshot.account
        VStack(alignment: .leading, spacing: 6) {
            Text(current ? (connection.status == "CONNECTED_PARTIAL" ? "Authenticated · supporting reads incomplete" : "Authenticated · current") :
                (connection.status == "AUTH_REQUIRED" ? "Authentication required" : "Stale or unverified · sync required"))
                .foregroundStyle(current && connection.status == "CONNECTED" ? Color.green : Color.orange)
            LabeledContent("Last successful connection sync", value: connection.lastSuccess?.formatted(date: .abbreviated, time: .standard) ?? "Unavailable")
            LabeledContent("Account observed", value: item.receipt?.formatted(date: .abbreviated, time: .standard) ?? "Unavailable")
            if current, let power = account.buying_power, let currency = account.identity.currency {
                LabeledContent("Crypto buying power", value: power.formatted(.currency(code: currency)))
            } else { Text("Current crypto buying power unavailable") }
            if current, let positions = item.verifiedHoldings {
                Text(positions.isEmpty ? "Verified holdings · 0" : "Holdings · \(positions.count)").bold()
                ForEach(Array(positions.enumerated()), id: \.offset) { _, position in
                    if let qty = position.quantity {
                        LabeledContent(position.identity.symbol ?? position.identity.instrument_id ?? "Asset", value: String(qty))
                    }
                }
            } else { Text("Current holdings unavailable") }
            if current, let c = item.verifiedCounts {
                Text("Open \(c.open) · Partially filled \(c.partial) · Pending \(c.pending)")
                Text("Completed (filled) \(c.completed) · Canceled \(c.canceled) · Failed \(c.failed)")
            } else { Text("Order counts unavailable") }
        }
    }
}
