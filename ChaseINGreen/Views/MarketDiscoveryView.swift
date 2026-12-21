import SwiftUI

struct DiscoveryBrokerSection: View {
    let token: String
    let account: BrokerAccountResponse?
    @ObservedObject private var session = AuthSessionCoordinator.shared
    var body: some View {
        if let account, let connection = account.brokerConnectionId.flatMap(UUID.init(uuidString:)) {
            Section {
                Text(account.broker + " · " + account.preferredDisplayName).font(.headline)
                if account.stale == false {
                    LabeledContent("Buying power", value: account.buyingPower?.formatted() ?? "Unknown")
                    LabeledContent("Available funds", value: account.availableFunds?.formatted() ?? "Unknown")
                    Text("Account snapshot · \(account.currency ?? "Currency unknown") · \(account.lastSuccessfulSync ?? "Time unknown")").font(.caption)
                } else { Text("Capital unverified. Discovery remains available.") }
                if account.isActive, ["ibkr","kraken","robinhood"].contains(account.broker.lowercased()) {
                    DiscoverAccountDetails(account: account.id, connection: connection,
                        broker: account.broker.lowercased(), token: token, generation: session.sessionGeneration)
                        .id("discovery|\(session.sessionGeneration)|\(account.id)|\(connection)")
                }
                if EpisodeReplayAccess.permits(session.capabilityProfile) {
                    NavigationLink("Qualification & reentry") {
                        RossAccountEvidence(account: account, connection: connection, token: token, generation: session.sessionGeneration, diagnostics: false)
                    }
                }
                if ManualPositionManagementPolicy.permits(session.capabilityProfile),
                   account.isActive, account.accountMode?.lowercased() == "live",
                   account.broker.lowercased().contains("aqua") || account.broker.lowercased().contains("match") {
                    NewTradeButton(accessToken: token, accountID: account.id)
                    NavigationLink("Positions, protection, close & reconcile") {
                        ManualPositionManagementView(account: account, connection: connection, accessToken: token)
                            .id("ross-management|\(session.sessionGeneration)|\(account.id)|\(connection)")
                    }
                    Text("Manage pending orders or revoke authorization in position management. Revoking access does not close exposure.")
                        .font(.caption).foregroundStyle(.secondary)
                }
            } header: { Text("Broker workspace") } footer: { Text("Select the exact broker instrument in the existing ticket. Scanner observations cannot supply an order price.") }
        } else if BrokerRoomAccessPolicy.permits(session.capabilityProfile) {
            Section {
                NewTradeButton(accessToken: token)
            }
        }
    }
}

struct MarketDiscoveryView: View {
    let accessToken: String
    let watchSymbols: [String]
    let accounts: [BrokerAccountResponse]
    let initialAccount: String?
    @ObservedObject private var session = AuthSessionCoordinator.shared
    @Environment(\.scenePhase) private var phase
    @State private var selected: UUID?
    @State private var filters = MarketFilters()
    @State private var localScans: [MarketScan] = []
    @State private var scan: MarketScan?
    @State private var loading = false
    @State private var failed = false
    @State private var cashOnly = false
    @State private var ascending = false
    @State private var order = MarketScan.Order.focus
    @State private var now = Date()
    @State private var expanded = false
    @State private var showHistory = false
    @State private var context: [String: MarketContextRead] = [:]
    @State private var reading: String?
    @State private var errorID: String?
    private var permitted: Bool { session.capabilityProfile?.canUseMarketDiscovery == true }
    private var account: BrokerAccountResponse? { accounts.first { $0.id == selected && $0.isActive } }
    private var budget: Double? {
        guard let a = account, filters.broker == "ALL" || filters.broker == a.broker.lowercased(), a.stale == false, a.currency == "USD",
              a.accountMode?.lowercased() == "live", a.brokerConnectionId.flatMap(UUID.init(uuidString:)) != nil,
              let stamp = screenerDate(a.lastSuccessfulSync), (0...120).contains(now.timeIntervalSince(stamp)),
              let power = a.buyingPower, let funds = a.availableFunds else { return nil }
        return max(0, min(power, funds))
    }

    var body: some View {
        Group {
            if permitted {
                List {
                    Section {
                        HStack {
                            Label("OES Discover", systemImage: "waveform.path.ecg").font(.headline).foregroundStyle(AppTheme.gold)
                            Spacer()
                            if loading { ProgressView().controlSize(.small) }
                            if let scan { Text(stamp(scan.evaluatedAt)).font(.caption2).foregroundStyle(.secondary) }
                        }
                        Picker("Direction", selection: $filters.direction) {
                            Text("Long").tag("LONG")
                            Text("Short").tag("SHORT")
                            Text("Both").tag("BOTH")
                        }.pickerStyle(.segmented).accessibilityIdentifier("discover-direction")
                        HStack {
                            field("Min $", $filters.minimum)
                            field("Max $", $filters.maximum)
                        }
                        Picker("Broker", selection: $filters.broker) {
                            Text("All sources").tag("ALL")
                            Text("Kraken").tag("kraken")
                            Text("Interactive Brokers").tag("ibkr")
                            Text("Robinhood").tag("robinhood")
                        }
                        Picker("Asset", selection: $filters.asset) {
                            Text("All assets").tag("ALL")
                            Text("Stocks & ETFs").tag("STOCK")
                            Text("Spot crypto").tag("CRYPTO")
                            Text("Futures").tag("FUTURE")
                            Text("Currencies").tag("FX")
                            Text("Commodities").tag("COMMODITY")
                        }
                        Picker("Session", selection: $filters.session) {
                            Text("All sessions").tag("ALL")
                            Text("Premarket").tag("PRE")
                            Text("Regular").tag("REGULAR")
                            Text("After hours").tag("POST")
                            Text("Continuous market").tag("24h")
                        }.pickerStyle(.menu)
                        if !accounts.isEmpty {
                            Picker("Account", selection: $selected) {
                                Text("Market only").tag(UUID?.none)
                                ForEach(accounts.filter(\.isActive)) { a in Text(a.ticketAccountLabel).tag(Optional(a.id)) }
                            }
                        }
                        if let budget {
                            Text("Cash screen · " + budget.formatted(.currency(code: "USD")) + " before costs. Verify size and terms in the ticket.").font(.caption)
                        } else { Text("Buying capacity unverified · market data only").font(.caption).foregroundStyle(.secondary) }
                    }
                    if let account, filters.broker != "ALL", account.broker.lowercased() != filters.broker {
                        Text("Broker filter differs from your selected account. Your account has not changed.").font(.caption)
                    }
                    connectedExposure
                    if let scan {
                        sections(scan)
                    } else if !loading {
                        ContentUnavailableView("Market feed unavailable", systemImage: "antenna.radiowaves.left.and.right.slash",
                            description: Text("The connected service did not return broad market data. Refresh to retry."))
                    }
                    if session.capabilityProfile?.canUseDiscovery == true {
                        Section {
                            NavigationLink {
                                RecentDiscoverView(token: accessToken, account: account, scans: localScans)
                                    .id(session.sessionGeneration)
                            } label: {
                                Label("Recent opportunities", systemImage: "clock.arrow.circlepath")
                                    .foregroundStyle(AppTheme.gold)
                            }
                        }
                    }
                    DiscoveryBrokerSection(token: accessToken, account: account)
                    if session.capabilityProfile?.canUseDiscovery == true {
                        Section { NavigationLink("Ranked setups") { OpportunityScreenerView(accessToken: accessToken) } }
                    }
                }
                .refreshable { await refresh() }
                .toolbar {
                    Button("Refresh markets", systemImage: "arrow.clockwise") { Task { await refresh() } }.disabled(loading)
                }
                .task(id: phase) {
                    guard phase == .active else { return }
                    now = Date()
                    if scan == nil { selected = initialAccount.flatMap(UUID.init(uuidString:)) }
                    if (screenerDate(scan?.expiresAt) ?? .distantPast) <= now { await refresh() }
                    while !Task.isCancelled {
                        do { try await Task.sleep(for: .seconds(15)) } catch { return }
                        now = Date()
                        if !failed, let expiry = screenerDate(scan?.expiresAt), expiry <= now {
                            await refresh()
                        }
                    }
                }
            } else { ContentUnavailableView("Unavailable", systemImage: "lock") }
        }
        .onChange(of: selected) { cashOnly = false }
        .onChange(of: budget) { if budget == nil { cashOnly = false } }
        .onChange(of: permitted) { if !permitted { scan = nil; localScans.removeAll(); context.removeAll(); selected = nil } }
    }

    @MainActor private func refresh() async {
        guard permitted, !loading else { return }
        let generation = session.sessionGeneration
        loading = true
        defer { loading = false }
        do {
            let batch = try await APIService.shared.marketDiscovery(token: accessToken, session: generation)
            guard !Task.isCancelled, permitted, session.isCurrentSession(generation) else { return }
            if batch.evaluatedAt != scan?.evaluatedAt { context.removeAll() }
            if localScans.first?.evaluatedAt != batch.evaluatedAt {
                localScans = [batch] + Array(localScans.prefix(7))
            }
            scan = batch
            errorID = nil
            now = Date()
            failed = false
        } catch { if !Task.isCancelled { failed = true } }
    }

    private var connected: [BrokerAccountResponse] {
        accounts.filter { a in
            a.isActive && a.brokerConnectionId.flatMap(UUID.init(uuidString:)) != nil
            && ["kraken", "robinhood", "ibkr"].contains(a.broker.lowercased())
            && (filters.broker == "ALL" || a.broker.lowercased() == filters.broker)
        }
    }

    @ViewBuilder private var connectedExposure: some View {
        if !connected.isEmpty {
            DisclosureGroup("Connected accounts · holdings") {
                ForEach(connected) { a in
                    Text(a.ticketAccountLabel).font(.headline)
                    if !failed, a.stale == false, let state = a.brokerCurrentState,
                       state.snapshotFresh == true, state.membershipComplete == true,
                       let stamp = screenerDate(state.snapshotReceivedAt),
                       let ttl = state.snapshotMaxAgeSeconds, let count = state.currentHoldingCount,
                       count >= 0, now >= stamp, now.timeIntervalSince(stamp) < min(120, ttl) {
                        Text("Holdings · " + String(count))
                        if count > 0, let value = state.currentHoldingsMarketValue,
                           value.isFinite, let currency = a.currency, currency.count == 3 {
                            Text("Market value · " + value.formatted(.currency(code: currency)))
                        }
                        ForEach(Array((state.acceptedValuations ?? []).prefix(8).enumerated()), id: \.offset) { _, item in
                            if item.state(at: now) == "fresh", let name = item.instrument, let price = item.price {
                                Text(name + " · " + price.formatted() + " · reference only").font(.caption)
                            }
                        }
                    } else { Text("Current holdings unverified") }
                }
                Text("Account totals are separate. Check instrument permission in the ticket.").font(.caption)
            }
        }
    }

    @ViewBuilder private func sections(_ batch: MarketScan) -> some View {
        let stale = failed || (screenerDate(batch.expiresAt) ?? .distantPast) <= now
        let pinned = batch.candidates.filter { $0.gold || $0.instrument.symbol == "SKM" }
        let saved = Set(watchSymbols.map { $0.uppercased() })
        let watched = batch.candidates.filter { saved.contains($0.instrument.symbol) && !$0.gold && $0.instrument.symbol != "SKM" }
        let buyingLimit = cashOnly ? budget : nil
        let matches = batch.ranked(filters, order: order, ascending: ascending, now: now, stale: stale)
            .filter { row in buyingLimit.map { row.observation.price <= $0 } ?? true }
        let history = batch.candidates.filter { $0.market.source != "Founder" && filters.matches($0) &&
            ["Historical","Stale"].contains($0.delivery(at: now, expired: stale)) }
        Section {
            if budget != nil {
                Toggle("One share within cash screen", isOn: $cashOnly)
            }
            DisclosureGroup("Advanced filters", isExpanded: $expanded) {
                Text("Relative volume compares activity at the same time on earlier days. Float is the estimated number of shares available to trade. Missing values are excluded when filtered.").font(.caption)
                Text(coverage(batch, stale: stale)).font(.caption)
                field("Min change %", $filters.momentum)
                field("Min gap %", $filters.gap)
                field("Min regular volume", $filters.shares)
                field("Min 10-day average volume", $filters.liquidity)
                field("Max float · shares", $filters.floatLimit)
                field("Min same-time RVOL", $filters.relative)
                Button("Clear filters") { filters = MarketFilters(); cashOnly = false; order = .focus; ascending = false }
            }
            if !filters.valid { Text("Check the numeric limits and price range.").foregroundStyle(.orange) }
            HStack {
                Picker("Rank by", selection: $order) {
                    ForEach(MarketScan.Order.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                }
                Button(ascending ? "Ascending" : "Descending", systemImage: ascending ? "arrow.up" : "arrow.down") {
                    ascending.toggle()
                }.buttonStyle(.borderless).labelStyle(.iconOnly)
            }
        } footer: {
            if !batch.missing.isEmpty { Text("Partial market coverage").foregroundStyle(.orange) }
            if !stale, let count = batch.krakenCatalog?.count(at: now, for: "kraken") {
                Text("Kraken · \(count) USD spot pairs listed. Recent trades shown for a sample.")
            }
            if !stale, let catalog = batch.venueCatalog, let count = catalog.count(at: now, for: "crypto_com"),
               let quoted = catalog.freshTickers, let unknown = catalog.withoutVerifiedQuote,
               quoted >= 0, quoted <= count, unknown == count - quoted {
                Text("Crypto.com · \(count) listed. At last scan, \(quoted) had verified quotes and \(unknown) did not.")
            }
        }
        let venues = (batch.venueObservations ?? []).filter { filters.acceptsVenue($0, at: now) }
        if !venues.isEmpty && !failed && !(cashOnly && budget != nil) {
            Section("Venue activity · informational") {
                ForEach(venues) { row in
                    VStack(alignment: .leading) {
                        Text(row.symbol + " · " + row.broker.capitalized + " · spot").font(.headline)
                        Text(row.price.formatted(.currency(code: row.currency)) + " · last trade " +
                             Date(timeIntervalSince1970: row.observed).formatted(date: .omitted, time: .standard))
                        if let move = row.changePct {
                            Text(move.formatted(.number.precision(.fractionLength(2))) + "% since midnight UTC")
                        }
                        if let volume = row.volume24H {
                            Text("24h volume · " + volume.formatted()).font(.caption)
                        }
                        if let relative = row.relativePp, let until = row.relativeUntil,
                           until > now.timeIntervalSince1970, let benchmark = row.benchmark {
                            Text(relative.formatted(.number.precision(.fractionLength(2))) + " percentage points vs " + benchmark).font(.caption)
                        }
                        Text("No executable quote. Account support unverified.").font(.caption)
                    }
                }
            }
        } else if filters.broker != "ALL" || filters.asset == "CRYPTO" || filters.session == "24h" {
            Text("No verified venue observations match. Account permissions remain unverified.")
        }
        if filters.broker == "ALL" && filters.asset != "CRYPTO" && filters.session != "24h" && !batch.candidates.isEmpty {
        Section {
            if stale { Text("Snapshot expired or disconnected. Refresh to rank again.").foregroundStyle(.orange) }
            else if matches.isEmpty { Text("No current observations match. Try Both or widen the price range.") }
            ForEach(matches.prefix(5)) { row in quote(row, false) }
        } header: {
            Text(matches.contains { $0.insight != nil } || order != .focus ? "Opportunities · \(matches.count)" : "Movers by size of change · \(matches.count)")
        } footer: {
            Text("Direction describes movement. Verify price and permissions in New Trade.")
        }
        if filters.asset == "ALL" && filters.session == "ALL" {
        Section("Pinned") {
            ForEach(pinned) { row in quote(row, stale) }
            if !pinned.contains(where: \.gold) { Text("Gold futures unavailable") }
            if !pinned.contains(where: { $0.instrument.symbol == "SKM" }) { Text("SKM unavailable") }
            if !saved.isEmpty {
                DisclosureGroup("Watchlist · \(watched.count) additional matches") {
                    ForEach(watched) { row in quote(row, stale) }
                    Text("Matches from your selected list within this scan.").font(.caption)
                }
            }
        }
        }
        if matches.count > 5 {
            Section("More opportunities") {
                ForEach(matches.dropFirst(5)) { row in quote(row, false) }
            }
        }
        if !history.isEmpty {
            Section {
                DisclosureGroup("Historical & stale · \(history.count)", isExpanded: $showHistory) {
                    ForEach(history) { row in quote(row, stale) }
                }
            }
        }
        }
    }

    private func coverage(_ batch: MarketScan, stale: Bool) -> String {
        let rows = batch.candidates.filter { !["Historical", "Stale"].contains($0.delivery(at: now, expired: stale)) }
        let floats = rows.filter { $0.market.float != nil }.count
        let ratios = rows.filter { $0.market.rvol != nil }.count
        let floatLabel = floats == 0 ? "Float unavailable" : "Float on \(floats)"
        let ratioLabel = ratios == 0 ? "Current RVOL unavailable" : "Current RVOL on \(ratios)"
        return floatLabel + " · " + ratioLabel + " · " + (batch.news ? "News on request" : "No news feed")
    }
    private func field(_ name: String, _ binding: Binding<String>) -> some View {
        LabeledContent(name) {
            TextField("Any", text: binding).frame(maxWidth: 115).multilineTextAlignment(.trailing)
                .textFieldStyle(.roundedBorder).accessibilityLabel(name)
        }
    }
    private func stamp(_ value: String) -> String {
        screenerDate(value)?.formatted(date: .abbreviated, time: .standard) ?? "Time unavailable"
    }
    private func number(_ x: Double?) -> String {
        x?.formatted(.number.precision(.fractionLength(0...4))) ?? "—"
    }
    private func percent(_ x: Double?) -> String {
        x.map { ($0/100).formatted(.percent.precision(.fractionLength(2)).sign(strategy: .always())) } ?? "—"
    }

    private func quote(_ row: MarketScan.Row, _ stale: Bool) -> some View {
        let i = row.instrument, m = row.market, o = row.observation
        let delivery = row.delivery(at: now, expired: stale)
        let current = !["Stale", "Historical"].contains(delivery)
        return VStack(alignment: .leading, spacing: 7) {
            NavigationLink {
                MarketDetailView(requestSymbol: i.symbol, displayName: m.name ?? i.symbol,
                    tradeSymbol: i.symbol, accessToken: accessToken, broker: i.provider,
                    accountKey: account?.id.uuidString,
                    instrumentID: i.symbol, discoveryRow: row, discoveryAccount: account)
            } label: {
                HStack(alignment: .firstTextBaseline) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(row.gold ? "Gold · GC=F" : i.symbol).font(.headline)
                        Text((o.session == "PRE" ? "Premarket" : o.session == "POST" ? "After hours" : o.session.capitalized) + " · " + delivery).font(.caption).foregroundStyle(.secondary)
                    }
                    Spacer()
                    VStack(alignment: .trailing, spacing: 3) {
                        Text("$" + number(o.price)).font(.headline)
                        if let move = m.momentumPct {
                            Text(percent(move)).foregroundStyle(move >= 0 ? .green : .orange)
                        }
                    }
                }
            }.buttonStyle(.plain)
            if row.gold { Text("Continuous futures series · verify the contract separately").font(.caption) }
            else {
                if current {
                    Text(row.explanation).font(.caption).foregroundStyle(.secondary)
                    if row.exactStock, let account, account.isActive, account.isIBKRBridgeAccount {
                        NewTradeButton(accessToken: accessToken, accountID: account.id,
                            symbol: i.symbol, discoveryRow: row, discoveryAccount: account)
                    }
                }
                if current, let budget {
                    Text(o.price <= budget ? "One share within cash screen · broker unverified" : "One share above cash screen")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
            DisclosureGroup("Setup & activity") {
                Text("Gap " + percent(m.gap) + " · Regular volume " + number(m.volume))
                Text("Same-time relative volume " + (m.rvol.map { number($0) + "×" } ?? "unavailable"))
                VStack(alignment: .leading, spacing: 5) {
                    Text([m.name, i.venue, stamp(o.observedAt)].compactMap { $0 }.joined(separator: " · "))
                    Text("Regular range \(number(m.low)) – \(number(m.high))")
                    if let ratio = m.dailyRatio {
                        Text("Regular volume / 10-day daily average · " + number(ratio) + "×")
                    }
                    if let volume = m.sessionVolume { Text("Session volume " + number(volume)) }
                    if let prior = m.completedRegularRvol, let cutoff = m.completedRegularCutoff {
                        Text("Prior regular close RVOL " + number(prior) + "× · " + stamp(cutoff))
                    }
                    Text("10-day average \(number(m.avg)) · Float \(number(m.float))")
                    if current, let until = m.signalUntil, until > now.timeIntervalSince1970, let status = m.phase {
                        Text(status + " · " + (m.families ?? []).joined(separator: " · ")).bold()
                        Text("Signal price " + number(m.signalPrice))
                        if let rank = m.signalRank { Text("Setup rank #\(rank)") }
                    } else {
                        Text(current ? "No current confirmed setup. Broker quote and protection required." : "Excluded from ranking · \(delivery.lowercased()) evidence.")
                    }
                    if current && !row.gold {
                        if let detail = context[row.id] {
                            if let end = detail.end {
                                Text("Closed bars through " + stamp(end) + " · 15m " + percent(detail.momentum))
                                Text("Premarket range \(number(detail.low)) – \(number(detail.high))")
                            }
                            closedStructure(detail, premarket: row.premarket)
                            if let ratio = detail.rvol { Text("Same-time RVOL " + number(ratio)) }
                            ForEach([detail.confirmation, detail.invalidation, detail.participation].compactMap { $0 } + (detail.reasons ?? []), id: \.self) {
                                Text($0.replacingOccurrences(of: "_", with: " "))
                            }
                            if detail.end == nil && detail.reasons == nil { Text("Insufficient closed bars.") }
                            ForEach(detail.news ?? [], id: \.headline) { item in
                                Text(item.headline).bold()
                                Text(item.source + " · " + stamp(item.at))
                            }
                            if scan?.news == true && detail.news?.isEmpty != false { Text("No verified headlines available.") }
                        } else {
                            if errorID == row.id { Text("Evidence changed or unavailable. Refresh to retry.") }
                            Button(reading == row.id ? "Loading…" : (scan?.news == true ? "Check bars & catalysts" : "Check closed bars")) {
                                Task { await read(row) }
                            }.buttonStyle(.borderless).disabled(reading != nil)
                        }
                    }
                }.font(.caption).frame(maxWidth: .infinity, alignment: .leading)
            }.font(.caption).foregroundStyle(.secondary)
        }.monospacedDigit().padding(.vertical, 5)
    }

    @ViewBuilder private func closedStructure(_ detail: MarketContextRead, premarket: Bool) -> some View {
        if let time = detail.structureAt, let at = screenerDate(time), let breakout = detail.breakout {
            let current = (0..<(premarket ? 300.0 : 900.0)).contains(now.timeIntervalSince(at))
            Text((current ? "Closed-bar evidence · " : "Historical bars · ") + stamp(time))
                .fontWeight(.semibold)
            Text("Direction · " + (detail.direction ?? "unresolved").capitalized)
            Text(breakout == "none" ? "No breakout" : breakout.replacingOccurrences(of: "_", with: " ").capitalized)
            if let stage = detail.pullback, let side = detail.primary {
                Text(side.capitalized + " pullback · " + stage)
                Text("Origin " + number(detail.origin) + " · Adverse extreme " + number(detail.adverseExtreme))
            }
        }
    }

    @MainActor private func read(_ row: MarketScan.Row) async {
        guard permitted, reading == nil else { return }
        let sessionID = session.sessionGeneration, snapshot = scan?.evaluatedAt
        reading = row.id
        defer { reading = nil }
        let data = try? await APIService.shared.marketContext(row.instrument.symbol, token: accessToken, session: sessionID)
        guard permitted, session.isCurrentSession(sessionID), snapshot == scan?.evaluatedAt else { return }
        guard let data, data.symbol == row.instrument.symbol, data.observedAt == row.observation.observedAt else {
            errorID = row.id
            return
        }
        scan?.apply(data, to: row.id, at: Date())
        context[row.id] = data
    }
}

private struct RecentDiscoverView: View {
    let token: String
    let account: BrokerAccountResponse?
    let scans: [MarketScan]
    @State private var sessionOnly = false
    @ObservedObject private var session = AuthSessionCoordinator.shared
    @State private var page: Page?
    @State private var cursors: [Int] = []
    @State private var failed = false
    @State private var busy = false
    @State private var search = ""

    struct Page: Decodable {
        let items: [Record]
        let before: Int?
    }
    struct Record: Decodable, Identifiable {
        let id: Int
        let detected, expires: String
        let evidence: MarketScan.Row
        let latest: MarketScan.Observation
        let reason: String?
    }

    var body: some View {
        List {
            Section {
                Text(sessionOnly ? "Recent observations · this session" : "Historical observations · last 7 days").foregroundStyle(AppTheme.gold)
                Text("Prices are scanner evidence. Open the ticket for a fresh IBKR quote.").font(.caption)
                if let account { Text(account.ticketAccountLabel) }
                if busy { ProgressView() }
                if failed { Text("Recent observations unavailable").foregroundStyle(.orange) }
                Button("Refresh history") { Task { await load([]) } }.disabled(busy)
            }
            if let page {
                if page.items.isEmpty { Text("No observations recorded") }
                ForEach(page.items.filter { search.isEmpty || $0.evidence.instrument.symbol.localizedCaseInsensitiveContains(search) }) { item in
                    card(item)
                }
                HStack {
                    if !cursors.isEmpty {
                        Button("Newer") { Task { await load(Array(cursors.dropLast())) } }
                    }
                    Spacer()
                    if let before = page.before {
                        Button("Older") { Task { await load(cursors + [before]) } }
                    }
                }.buttonStyle(.bordered).disabled(busy)
            }
        }
        .navigationTitle("Recent opportunities")
        .searchable(text: $search, prompt: "Symbol on this page")
        .task { await load([]) }
    }

    private func card(_ item: Record) -> some View {
        let row = item.evidence, market = row.market
        let first = row.observation.price
        let movement = (item.latest.price / first - 1).formatted(.percent.precision(.fractionLength(2)).sign(strategy:.always()))
        return VStack(alignment:.leading,spacing:6) {
            HStack {
                Text(row.instrument.symbol).font(.headline).foregroundStyle(AppTheme.gold)
                Text(row.instrument.venue ?? "Venue unavailable").font(.caption)
                Spacer()
                Text(movement).monospacedDigit()
            }
            Text("Detected " + stamp(item.detected) + " · USD " + metric(first))
            Text("Last observed " + stamp(item.latest.observedAt) + " · USD " + metric(item.latest.price))
            Text("Momentum " + (market.momentumPct.map { metric($0)+"%" } ?? "—")
                 + " · Session volume " + metric(market.sessionVolume))
            Text("Regular volume " + metric(market.volume) + " · RVOL " + metric(market.rvol))
            Text(item.reason ?? ("Observation expires " + stamp(item.expires))).foregroundStyle(.secondary)
            if let account, account.isIBKRBridgeAccount, row.instrument.assetClass == "STOCK" {
                NewTradeButton(accessToken:token,accountID:account.id,symbol:row.instrument.symbol,
                               discoveryRow:row,discoveryAccount:account)
            } else if row.instrument.assetClass == "STOCK" {
                Text("Select an active IBKR account in Discover to open the ticket.").foregroundStyle(.secondary)
            }
        }.font(.subheadline).padding(.vertical,5)
    }

    private func metric(_ x: Double?) -> String {
        x?.formatted(.number.precision(.fractionLength(0...5))) ?? "—"
    }
    private func stamp(_ s: String) -> String {
        screenerDate(s)?.formatted(date:.abbreviated,time:.standard) ?? "—"
    }

    @MainActor private func load(_ stack: [Int]) async {
        guard !busy, session.capabilityProfile?.canUseMarketDiscovery == true else { return }
        busy = true
        defer { busy = false }
        let generation = session.sessionGeneration
        do {
            let path = "/opportunity-screener/market/recent" + (stack.last.map { "?before=\($0)" } ?? "")
            let data = try await APIService.shared.sendRequest(path:path,method:"GET",accessToken:token,
                label:"recentDiscover",expectedAuthGeneration:generation)
            let decoder = JSONDecoder()
            decoder.keyDecodingStrategy = .convertFromSnakeCase
            let next = try decoder.decode(Page.self,from:data)
            guard session.isCurrentSession(generation), !Task.isCancelled else { return }
            guard next.items.count <= 50, Set(next.items.map(\.id)).count == next.items.count,
                  next.items.allSatisfy({ item in
                      let row = item.evidence
                      return !row.executionAuthority && row.instrument.provider == "yahoo"
                        && row.instrument.currency == "USD" && row.id == "yahoo:" + row.instrument.symbol
                        && row.observation.price > 0 && item.latest.price > 0
                  }) else { throw URLError(.cannotParseResponse) }
            sessionOnly = false
            page = next
            cursors = stack
            failed = false
        } catch {
            guard !Task.isCancelled, session.isCurrentSession(generation) else { return }
            guard [404,503].contains((error as NSError).code), !scans.isEmpty else {
                page = nil
                failed = true
                return
            }
            sessionOnly = true
            failed = false
            var seen = Set<String>()
            var records: [Record] = []
            for batch in scans.reversed() {
                guard let at = screenerDate(batch.evaluatedAt) else { continue }
                for row in batch.ranked(MarketFilters(), order: .change, ascending: false, now: at, stale: false) {
                    guard seen.insert(row.id).inserted else { continue }
                    let latest = scans.first?.candidates.first { $0.id == row.id && $0.instrument.venue == row.instrument.venue }
                    records.append(Record(id: records.count, detected: batch.evaluatedAt, expires: batch.expiresAt,
                        evidence: row, latest: (latest.flatMap { (screenerDate($0.observation.observedAt) ?? .distantPast) >= (screenerDate(row.observation.observedAt) ?? .distantFuture) ? $0.observation : nil } ?? row.observation), reason: latest == nil ? "Outside latest scan" : "Historical observation"))
                    if records.count == 400 { break }
                }
                if records.count == 400 { break }
            }
            cursors = []
            page = Page(items: records, before: nil)
        }
    }
}


private struct DiscoverAccountDetails: View {
    let account, connection: UUID
    let broker, token: String
    let generation: UInt64
    @State private var expanded = false
    @State private var evidence: DiscoverAccountRead?
    @State private var loading = false
    @ObservedObject private var session = AuthSessionCoordinator.shared
    @Environment(\.scenePhase) private var phase
    @State private var revision = 0
    @State private var deadline: ContinuousClock.Instant?
    @State private var verifiedSelection = false
    @State private var syncing = false
    @State private var notice: String?

    var body: some View {
        DisclosureGroup("Account coverage", isExpanded: $expanded) {
            if loading || syncing {
                ProgressView()
            } else if let evidence, phase == .active, let deadline, ContinuousClock.now < deadline,
                      session.isCurrentSession(generation),
                      evidence.matches(account: account, connection: connection, broker: broker, now: Date()) {
                LabeledContent("Holdings", value: evidence.holdingsCount.map(String.init) ?? "Unknown")
                LabeledContent("Listed instruments", value: evidence.instrumentCount.map(String.init) ?? "Unknown")
                Text("Execution permissions and protection remain unverified.").font(.caption)
            } else {
                Text(notice ?? "Current account coverage unavailable.").font(.caption)
                if broker == "robinhood" && verifiedSelection {
                    Button("Sync Robinhood · read only") { Task { await syncRobinhood() } }
                        .buttonStyle(.bordered)
                } else {
                    Button("Check saved coverage") { revision += 1 }.buttonStyle(.bordered)
                }
            }
        }
        .task(id: "\(expanded)|\(phase)|\(revision)|\(generation)") {
            evidence = nil
            deadline = nil
            verifiedSelection = false
            guard expanded, phase == .active, session.isCurrentSession(generation) else { return }
            await readSaved()
        }
    }

    @MainActor private func readSaved() async {
        var prior: Double?
        while !Task.isCancelled && expanded && phase == .active && session.isCurrentSession(generation) {
            loading = true
            let started = ContinuousClock.now
            let result = try? await APIService.shared.discoverAccount(account, connection: connection,
                                                                       token: token, session: generation)
            guard !Task.isCancelled, session.isCurrentSession(generation) else { return }
            guard let read = result, read.accountId == account, read.connectionId == connection,
                  read.provider == broker, read.action == "NO_TRADE", !read.executionAuthority,
                  !read.executionEligible else { loading = false; return }
            verifiedSelection = true
            guard let wait = read.receiptWait(at: Date()), read.available else { loading = false; return }
            if wait > 0 { try? await Task.sleep(for: .seconds(wait)) }
            guard !Task.isCancelled, session.isCurrentSession(generation) else { return }
            loading = false
            let elapsed = started.duration(to: .now).components
            let seconds = Double(elapsed.seconds) + Double(elapsed.attoseconds) / 1e18
            let now = Date()
            guard let remaining = read.remaining(at: now, roundTrip: seconds),
                  read.matches(account: account, connection: connection, broker: broker, now: now),
                  let receipt = read.receivedAt, receipt > (prior ?? 0) else { return }
            prior = receipt
            notice = nil
            let end = ContinuousClock.now.advanced(by: .seconds(remaining))
            deadline = end
            evidence = read
            do { try await Task.sleep(until: end, clock: .continuous) } catch { return }
            evidence = nil
            // Only the existing IBKR bridge collects. Re-read its saved generation
            // at expiry while this disclosure is on screen. Stop on any miss.
            guard broker == "ibkr" else { return }
        }
    }

    @MainActor private func syncRobinhood() async {
        guard broker == "robinhood", verifiedSelection, expanded, !syncing,
              phase == .active, session.isCurrentSession(generation) else { return }
        let coordinator = AppRefreshCoordinator.shared
        let key = "\(connection):\(account)"
        guard coordinator.beginProviderRefresh(provider: broker, connectionID: key, accessToken: token,
            maximumAge: 60, failureCooldown: 120, owner: "Discover", reason: "owner-sync",
            scope: .provider(broker)) else {
            notice = coordinator.providerRefreshStatus(provider: broker, connectionID: key, accessToken: token, maximumAge: 60)
            revision += 1
            return
        }
        syncing = true
        var success = false
        defer {
            coordinator.finishProviderRefresh(provider: broker, connectionID: key, accessToken: token,
                                              success: success, owner: "Discover", reason: "owner-sync")
            syncing = false
        }
        do {
            _ = try await APIService.shared.sendRequest(
                path: "/crypto-brokers/robinhood/connections/\(connection)/refresh", method: "POST",
                accessToken: token, label: "Discover Robinhood read", expectedAuthGeneration: generation)
            guard session.isCurrentSession(generation) else { return }
            success = true
            notice = nil
        } catch {
            notice = "Sync unavailable. Saved coverage will be checked again."
        }
        revision += 1
    }
}
