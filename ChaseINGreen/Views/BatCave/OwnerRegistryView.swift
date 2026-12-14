import SwiftUI

struct OwnerRegistryView: View {
    let accessToken: String
    let generation: UInt64
    @ObservedObject private var session = AuthSessionCoordinator.shared
    @State private var ross: RossReview?
    @State private var rossFailed = false
    @State private var registry: OwnerRegistry?
    @State private var failure: String?
    @State private var selected: OwnerRegistry.Account?
    @State private var revision = 0

    @State private var capital: KrakenCapitalReview?
    @State private var reading = false
    @State private var readFailed = false

    private var permitted: Bool {
        session.isCurrentSession(generation) && EpisodeReplayAccess.permits(session.capabilityProfile)
    }

    var body: some View {
        List {
            Text("Read only · Execution disabled").font(.headline)
            if !permitted {
                Text("Owner session required.")
            } else if let failure {
                Text(failure)
                Button("Reload inventory") { request(nil) }
            } else if let registry {
                if let account = selected, let feed = ross, account.id == feed.account_id,
                   account.connection_id == feed.connection_id {
                    Section("Auto Trader · Scanner picks") {
                        TimelineView(.periodic(from: .now, by: 1)) { clock in
                            RossCards(data: feed, label: account.broker + " · " +
                                (registry.connection(for: account)?.ownership ?? "Unknown scope") +
                                " •" + (account.suffix ?? "???"), now: clock.date)
                        }
                    }
                } else if rossFailed { Text("Scanner unavailable · Portfolio retained") }
                ForEach(registry.krakenPairs, id: \.self) { pair in
                    capitalSection(pair)
                }
                Section("Connections") {
                    ForEach(registry.connections) { c in
                        VStack(alignment: .leading) {
                            Text("\(c.provider) · \(c.ownership ?? "Unknown owner scope")").bold()
                            Text("\(c.status ?? "Unknown") · Sync \(c.last_sync ?? "unknown")")
                            if let agent = c.agent {
                                Text("Heartbeat \(agent.last_seen_at ?? "unknown")")
                                Text("Authenticated \(flag(agent.authenticated)) · Usable \(flag(agent.session_usable)) · Stale \(flag(agent.stale))")
                            }
                        }
                    }
                }
                Section("Accounts · Select to read retained evidence") {
                    ForEach(registry.accounts) { a in
                        let c = registry.connection(for: a)
                        Button {
                            request(a)
                        } label: {
                            VStack(alignment: .leading) {
                                Text("\(a.broker) •\(a.suffix ?? "???") · \(a.mode ?? "unknown")")
                                Text(c == nil ? "Unverified binding" : "\(c?.ownership ?? "Unknown scope") · \(a.participation ?? "unknown")")
                                    .font(.caption)
                            }
                        }
                        .disabled(c == nil)
                        if let e = registry.retained_evidence, e.account_id == a.id { details(e) }
                    }
                    if registry.accounts.isEmpty { Text("No active broker accounts returned.") }
                }
                Button("Reload inventory") { request(nil) }
            } else { ProgressView("Reading registry") }
        }
        .privacySensitive()
        .navigationTitle("Account registry")
        .task(id: revision) {
            let version = revision
            guard permitted else { return }
            do {
                let value = try await APIService.shared.ownerRegistry(accessToken: accessToken,
                    generation: generation, selected: selected)
                guard permitted, !Task.isCancelled, version == revision else { return }
                registry = value
                if let a = selected, let c = a.connection_id,
                   ["kraken","match_trader","aqua","aqua_funded","robinhood","crypto_com","ibkr"].contains(a.broker) {
                    let review = try? await APIService.shared.rossReview(accessToken: accessToken,
                        generation: generation, account: a.id, connection: c)
                    guard permitted, !Task.isCancelled, version == revision else { return }
                    ross = review
                    rossFailed = review == nil
                }
            } catch {
                guard permitted, !Task.isCancelled, version == revision else { return }
                switch (error as NSError).code {
                case 401: failure = "Sign in again to ChaseINGreen."
                case 403: failure = "Owner or account read permission denied."
                case 404: failure = "Registry unavailable or account binding changed."
                default: failure = "Cannot verify registry. No account evidence shown."
                }
            }
        }
    }

    private func request(_ account: OwnerRegistry.Account?) {
        capital = nil
        readFailed = false
        ross = nil
        rossFailed = false
        registry = nil
        failure = nil
        selected = account
        revision += 1
    }

    private func flag(_ value: Bool?) -> String {
        value.map { $0 ? "yes" : "no" } ?? "unknown"
    }

    private func details(_ e: OwnerRegistry.Evidence) -> some View {
        let summary = e.summary ?? [:]
        return VStack(alignment: .leading, spacing: 6) {
            Text("Retained only · Stale flag \(flag(e.stale))").bold()
            Text("Provider \(e.provider_at ?? "unknown")")
            Text("Received \(e.received_at ?? summary["received_at"]??.text ?? "unknown")")
            Text("Balance \(e.balance?.text ?? summary["cash_balance"]??.text ?? "unknown")")
            Text("Equity \(e.equity?.text ?? summary["net_liquidation"]??.text ?? "unknown")")
            Text("Available \(e.available?.text ?? summary["available_funds"]??.text ?? "unknown")")
            Text("Positions \(e.positions?.description ?? "unknown") · Pending \(e.pending_orders?.description ?? "unknown")")
            Text("Orders observed \(e.orders_at ?? "unknown")")
            Text("Closed records \(e.retained_closed_records?.description ?? "unknown") · Executions \(e.retained_executions?.description ?? "unknown")")
            if let rows = e.inventory {
                Text("Inventory · \(rows.count) rows · Complete \(flag(e.inventory_complete))")
                holdingList(rows)
            } else {
                Text("Detailed inventory unavailable · no empty account inferred")
                ForEach(Array((e.balances ?? []).enumerated()), id: \.offset) { _, asset in
                    Text("\(asset.asset ?? "Unknown") · Total \(asset.total?.text ?? "unknown") · Available \(asset.available?.text ?? "unknown")")
                }
            }
        }.font(.footnote).textSelection(.disabled)
    }
}

private extension OwnerRegistryView {
    func holdingList(_ rows: [OwnerRegistry.HoldingRow]) -> some View {
        ForEach(Array(rows.enumerated()), id: \.offset) { _, h in
            VStack(alignment: .leading, spacing: 4) {
                Text("\(h.asset) \(h.side ?? "") · \(h.total ?? "unknown") \(h.unit ?? "")").bold()
                Text("Available \(h.available ?? "unknown") · Reserved \(h.reserved ?? "unknown")")
                Text("Average cost / entry \(h.average_cost ?? "unknown") · Mark \(h.price ?? "unknown")")
                Text("Value \(h.value ?? "unknown") · Unrealized P/L \(h.pnl ?? "unknown") · \(h.currency ?? "currency unknown")")
                Text("Pricing \(h.pricing) · Trading permission \(h.permission)")
                DisclosureGroup("Review actions · execution off") {
                    ForEach(OwnerRegistry.HoldingRow.labels, id: \.self) { label in
                        Text("\(label) · \(h.actions[label] ?? "Blocked")")
                    }
                }
            }.font(.footnote)
        }
    }

    func capitalSection(_ pair: [String: [UUID]]) -> some View {
        let suffix = String(pair["business"]?.last?.uuidString.suffix(6) ?? "unknown")
        return Section("Kraken · Personal and Business connection …" + suffix) {
            Text("STOPPED · No trading allocation. Legacy links are excluded from Auto Trader.")
            Button(reading ? "Reading Kraken…" : "Check both connections · Read only") {
                guard !reading, permitted else { return }
                reading = true
                capital = nil
                readFailed = false
                let version = revision
                Task {
                    defer { reading = false }
                    let value = try? await APIService.shared.krakenCapital(pair, generation: generation)
                    guard permitted, revision == version, registry?.krakenPairs.contains(pair) == true else { return }
                    capital = value
                    readFailed = value == nil
                }
            }.disabled(reading)
            if readFailed { Text("Read unavailable. No balances inferred. Allow one minute between checks.") }
            if let r = capital, r.bindings == pair {
                Text(r.same_account ? "Same Kraken account" : "Different Kraken account identifiers")
                Text(r.same_key ? "Same API key" : "Distinct keys · Review scopes separately")
                Text("Broker snapshot received \(r.funds_at ?? r.received_at)").font(.caption)
                Text("API permissions do not authorize Auto Trader.").font(.footnote)
                ForEach(r.permissions.indices, id: \.self) { i in
                    Text((i == 0 ? "Personal · " : "Business · ") + r.permissions[i].joined(separator: ", ")).font(.caption)
                }
                ForEach(["personal", "business"], id: \.self) { scope in
                    if let p = r.portfolios?[scope] {
                        portfolioDetails(scope, p)
                    } else {
                        Text(scope.capitalized + " · Unverified or excluded. No allocation.")
                    }
                }
            }
        }
    }

    @ViewBuilder
    func portfolioDetails(_ scope: String, _ r: KrakenCapitalReview.Portfolio) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(scope.capitalized + " · " + r.funds_at).bold()
            Text("Allocation 0 · Reserve and risk limit unapproved · Borrowing disabled")
            if let margin = r.margin {
                Text("USD free margin \(margin["mf"] ?? "unknown") · Used \(margin["m"] ?? "unknown")")
            }
            ForEach(r.attention.keys.sorted(), id: \.self) { symbol in
                if let a = r.attention[symbol] {
                    Text(symbol + " · " + a.state + " · " + a.qualification)
                    Text("\(a.direction) · \(a.setup) · Score \(a.score?.description ?? "unavailable")")
                    Text("Minimum \(a.min_base) · Spread \(a.spread_bps) bp")
                    Text(a.margin_listed == false ? "No listed leverage" : "Margin permission unknown")
                }
            }
            if let rows = r.inventory {
                Text("Broker balances · \(rows.count) rows · Select retained account above for valuation")
                holdingList(rows)
            } else {
                ForEach(r.holdings.keys.sorted(), id: \.self) { asset in
                    Text("\(asset) · Available \(r.holdings[asset]?.available ?? "unknown") · Held \(r.holdings[asset]?.held ?? "unknown")")
                }
            }
            if let checks = r.reconciliation {
                ForEach(checks.keys.sorted(), id: \.self) { key in
                    Text("24h ledger · " + (key == "ZUSD" ? "USD" : key) + " · " + (checks[key] ?? "UNKNOWN")).font(.caption)
                }
            }
            Text("Orders \(r.open_orders?.description ?? "unknown") · Margin positions \(r.margin_positions?.description ?? "unknown")")
            if let a = r.activity {
                Text("24h · \(a.rows) records · \(a.transfers) transfers · \(a.conversions) paired exchanges")
                ForEach(a.deposits_net.keys.sorted(), id: \.self) { asset in
                    Text("Net deposits \(asset) · \(a.deposits_net[asset] ?? "unknown") · Source unverified")
                }
            } else { Text("24h ledger incomplete") }
            Text("Minimum buy and immediate sale · Observed spread and taker fees only")
            ForEach(r.markets.keys.sorted(), id: \.self) { symbol in
                if let m = r.markets[symbol] {
                    Text("\(symbol) · \(m.quantity) · Entry \(m.debit) USDT · Round-trip cost \(m.friction) USDT · Taker \(m.taker_pct)% per leg")
                }
            }
        }
    }
}
