import SwiftUI

struct RossCards: View {
    let data: RossReview
    let label: String
    let now: Date
    var diagnostics = true

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label("Market signals", systemImage: "waveform.path.ecg").font(.title2.bold())
                Spacer()
                Text("STOPPED").font(.caption.bold()).foregroundStyle(.red)
            }
            Text(label).font(.subheadline.weight(.semibold))
            Text("Observation only · No eligible account for execution").font(.caption)
            if diagnostics, let metrics = data.latency {
                RossTiming(metrics: metrics)
            } else if diagnostics {
                Text("Execution latency unavailable · No broker trace attached").font(.caption)
            }
            if data.rows.isEmpty { Text("No ranked observations available.") }
            ForEach(data.rows) { pick in
                let current = pick.fresh && now.timeIntervalSince1970 >= data.as_of && now.timeIntervalSince1970 < pick.expires
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text("#\(pick.rank)").bold().foregroundStyle(.teal)
                        Text(pick.identity).font(.headline)
                        Spacer()
                        Text(pick.lifecycle).font(.caption.bold()).foregroundStyle(.orange)
                    }
                    Text("\(pick.price.formatted())  ·  Score \(pick.score?.formatted() ?? "unknown")  ·  \(current ? "Fresh" : "Expired or unverified")")
                    Text(Date(timeIntervalSince1970: pick.source).formatted(date: .abbreviated, time: .standard))
                    Text("Setup · " + (pick.families.isEmpty ? "No signal" : pick.families.joined(separator: ", ")))
                    Text("Strategy · " + (pick.strategy.isEmpty ? "No compatible family" : pick.strategy.joined(separator: ", ")))
                    if let floor = pick.minimum_reference { Text("Minimum at last price · $\(floor) before fees") }
                    Text("Required USD · \(pick.capital_required ?? "Unknown")    Risk limit · \(pick.risk_limit ?? "Unknown")")
                    Text("Entry and protection withheld")
                    Text(pick.reasons.map { $0.replacingOccurrences(of: "_", with: " ").lowercased() }.joined(separator: " · "))
                        .foregroundStyle(.secondary)
                    Text(pick.provenance.components(separatedBy: "@").first ?? "").font(.caption2)
                }.font(.caption).padding(12).background(.quaternary, in: RoundedRectangle(cornerRadius: 12))
            }
        }.monospacedDigit()
    }
}

struct RossTiming: View {
    let metrics: RossReview.Latency
    func number(_ x: Double?) -> String {
        x?.formatted(.number.precision(.fractionLength(0...2))) ?? "—"
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Transaction latency").font(.headline)
            Text("\(metrics.source) · \(metrics.count) records").foregroundStyle(.secondary)
            Grid(alignment: .leading, horizontalSpacing: 8) {
                GridRow { Text("Stage (ms)"); Text("N"); Text("p50"); Text("p95"); Text("p99"); Text("Max") }.bold()
                ForEach(metrics.milliseconds.keys.sorted(), id: \.self) { key in
                    if let sample = metrics.milliseconds[key] {
                        GridRow {
                            Text(key.replacingOccurrences(of: "_", with: " "))
                            Text(String(sample.n))
                            Text(number(sample.p50))
                            Text(number(sample.p95))
                            Text(number(sample.p99))
                            Text(number(sample.maximum))
                        }
                    }
                }
            }
            Text("Median slippage (bp) · " + number(metrics.slippage_bps.p50))
            ForEach(metrics.rates.keys.sorted(), id: \.self) { name in
                if let rate = metrics.rates[name] {
                    LabeledContent(name.replacingOccurrences(of: "_", with: " "),
                        value: rate.fraction?.formatted(.percent.precision(.fractionLength(1))) ?? "Unknown")
                }
            }
            Text("— = insufficient evidence. Transport and provider delay are combined.").foregroundStyle(.secondary)
        }.font(.caption).padding(12).background(.quaternary, in: RoundedRectangle(cornerRadius: 12))
    }
}

/// Keeps the selected broker identity through all reads. Never creates orders or starts a price reader.
struct RossAccountEvidence: View {
    let account: BrokerAccountResponse
    let connection: UUID
    let token: String
    let generation: UInt64
    var diagnostics = true
    @ObservedObject private var session = AuthSessionCoordinator.shared
    @State private var review: RossReview?
    @State private var exits: [LoggedTradeResponse] = []
    @State private var loading = false
    @State private var failedHistory = false
    private var allowed: Bool {
        session.isCurrentSession(generation) && session.capabilityProfile?.canUseDiscovery == true &&
        EpisodeReplayAccess.permits(session.capabilityProfile) && account.isActive &&
        account.brokerConnectionId.flatMap(UUID.init(uuidString:)) == connection
    }

    var body: some View {
        Group {
            if allowed {
                List {
                    Section {
                        if let review {
                            TimelineView(.periodic(from: .now, by: 15)) { tick in
                                RossCards(data: review, label: account.preferredDisplayName, now: tick.date, diagnostics: diagnostics)
                            }
                        } else if loading { ProgressView("Reading account evidence") }
                        else { Text("Account qualification and transaction timings unavailable. No execution authority.") }
                    }
                    if let records = review?.exit_reviews, !records.isEmpty {
                        Section("Reentry watch · verified closures") {
                            ForEach(records, id: \.intent_id) { record in exitReview(record) }
                        }
                    }
                    Section("Confirmed exits · last 100 account-history records") {
                        if failedHistory { Text("Broker-confirmed history unavailable.") }
                        else if exits.isEmpty && !loading { Text("No confirmed exits matched this account and connection.") }
                        ForEach(exits) { trade in
                            DisclosureGroup(trade.providerSymbol ?? trade.symbol) {
                                Text(trade.closedAt ?? "Time unavailable")
                                Text("Exit " + (trade.exitPrice?.formatted() ?? "—"))
                                if let notes = trade.notes { Text(notes) }
                            }
                        }
                    }
                }.refreshable { await load() }.task(id: generation) { await load() }
            } else if !session.isCurrentSession(generation) || !EpisodeReplayAccess.permits(session.capabilityProfile) {
                ContentUnavailableView("Owner session required", systemImage: "lock")
            } else if !account.isActive {
                ContentUnavailableView("Inactive account", systemImage: "link.badge.plus",
                    description: Text("Check this account’s connection in Broker Room. Retained balances are historical."))
            } else {
                ContentUnavailableView("Account verification required", systemImage: "exclamationmark.shield")
            }
        }.navigationTitle("Account evidence")
        .toolbar { Button("Refresh", systemImage: "arrow.clockwise") { Task { await load() } }.disabled(!allowed || loading) }
    }

    private func exitReview(_ match: RossExitReview) -> some View {
        DisclosureGroup {
            Text(Date(timeIntervalSince1970: match.closed).formatted())
            TimelineView(.periodic(from: .now, by: 5)) { tick in
                VStack(alignment: .leading) {
                    if match.invalidated == true { Text("Setup invalidated").foregroundStyle(.orange) }
                    else if match.invalidated == false, match.state == "REQUALIFICATION",
                            let expires = match.expires, expires > tick.date.timeIntervalSince1970,
                            let risk = match.remaining_risk, let amount = Double(risk), amount.isFinite, amount > 0 {
                        Text("Fresh review · remaining risk " + risk).bold()
                        if match.improved == true { Text("Improved price observed") }
                    } else { Text("No current requalification") }
                    ForEach(RossExitReview.checkpoints, id: \.self) { seconds in
                        let label = seconds < 60 ? "\(seconds)s" : "\(seconds / 60)m"
                        if let price = match.price(seconds, now: tick.date) {
                            let move = (price - match.exit_price) * (match.side == "SELL" ? -1 : 1)
                            LabeledContent(label, value: price.formatted() + " · " + (move == 0 ? "Flat" : move > 0 ? "Continuation" : "Reversal"))
                        } else { LabeledContent(label, value: "No sample") }
                    }
                }
            }
            Text("Reentry requires separate review and broker confirmation.").foregroundStyle(.secondary)
        } label: {
            LabeledContent(match.symbol + " · " + match.side, value: "Exit " + match.exit_price.formatted())
        }
    }

    @MainActor private func load() async {
        guard allowed, !loading else { return }
        loading = true
        defer { loading = false }
        let feed = try? await APIService.shared.rossReview(accessToken: token, generation: generation, account: account.id, connection: connection)
        guard allowed, !Task.isCancelled else { return }
        review = feed
        let trades = try? await APIService.shared.fetchClosedTrades(limit: 100, accessToken: token)
        guard allowed, !Task.isCancelled else { return }
        failedHistory = trades == nil
        exits = (trades ?? []).filter {
            !$0.isOpen && $0.brokerConfirmed == true && $0.exitPriceConfirmed && ($0.exitPrice ?? 0) > 0 &&
            $0.canonicalAccountId.flatMap(UUID.init(uuidString:)) == account.id &&
            $0.connectionId.flatMap(UUID.init(uuidString:)) == connection
        }
    }
}
