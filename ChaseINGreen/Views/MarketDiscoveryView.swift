import SwiftUI

@MainActor final class DiscoverFeed: ObservableObject {
    @Published private(set) var snapshots = [DiscoverSource: MovementSnapshot]()
    @Published private(set) var failed = Set<DiscoverSource>()
    @Published private(set) var source = DiscoverSource.yahoo
    @Published private(set) var direction = "Both"
    private var legacy = false
    private var retained = [String: MovementSnapshot.Quote]()
    private func merged(_ batch: MovementSnapshot) -> MovementSnapshot {
        let now = Date().timeIntervalSince1970
        retained = retained.filter { ($0.value.expires ?? 0) > now }
        for item in batch.up + batch.flat + batch.down + batch.unknown {
            if (item.quote.observed ?? 0) >= (retained[item.id]?.observed ?? 0) { retained[item.id] = item.quote }
        }
        let quotes = retained.values.sorted { $0.symbol < $1.symbol }
        return (try? MovementSnapshot(.init(provider: "kraken", candidates: [], instruments: quotes,
            executionAuthority: false), source: .kraken)) ?? batch
    }
    private(set) var owner: UInt64?
    private var denied = false
    func clear() {
        snapshots.removeAll()
        retained.removeAll()
        failed.removeAll()
        selectedByUser = false
        source = .yahoo
        direction = "Both"
        denied = false
        owner = nil
        legacy = false
    }
    #if DEBUG && os(macOS)
    var requestStart: Double?
    var started: (String, Double)?
    #endif
    func measure(_ action: String) {
        #if DEBUG && os(macOS)
        started = (action, ProcessInfo.processInfo.systemUptime)
        #endif
    }
    func chooseDirection(_ value: String) {
        measure("direction")
        direction = value
    }
    private var selectedByUser = false
    func select(_ value: DiscoverSource) { measure("exchange"); selectedByUser = true; source = value }

    func run(token: String, generation: UInt64, active: Bool) async {
        let auth = AuthSessionCoordinator.shared
        guard active, auth.capabilityProfile?.canUseMarketDiscovery == true else { return }
        if owner != generation {
            clear()
            owner = generation
        }
        guard !denied else { return }
        #if DEBUG && os(macOS)
        if snapshots.isEmpty { requestStart = ProcessInfo.processInfo.systemUptime }
        #endif
        await withTaskGroup(of: Void.self) { group in
            for provider in DiscoverSource.allCases {
                group.addTask { await self.poll(provider, token, generation) }
            }
            await group.waitForAll()
        }
    }

    private func poll(_ provider: DiscoverSource, _ token: String, _ generation: UInt64) async {
        let auth = AuthSessionCoordinator.shared
        while !denied && !Task.isCancelled && auth.isCurrentSession(generation) && auth.capabilityProfile?.canUseMarketDiscovery == true {
            // Another provider can report a 404 while this request is in flight.
            // Decide fallback from the route actually requested.
            let requestedLegacy = legacy
            if requestedLegacy && provider != .yahoo { return }
            do {
                let updates = try await Self.load(provider, token, generation, requestedLegacy)
                try Task.checkCancellation()
                guard !denied, auth.isCurrentSession(generation), auth.capabilityProfile?.canUseMarketDiscovery == true else { return }
                for key in [DiscoverSource.kraken, .yahoo, .crypto_com] {
                    guard let input = updates[key] else { continue }
                    let value = requestedLegacy && key == .kraken ? merged(input) : input
                    #if DEBUG && os(macOS)
                    if let requestStart, !(value.up.isEmpty && value.down.isEmpty && value.flat.isEmpty) {
                        let elapsed = (ProcessInfo.processInfo.systemUptime - requestStart) * 1000
                        print("[Navigation] count=0 elapsedMs=\(elapsed)")
                        fflush(nil)
                        self.requestStart = nil
                    }
                    #endif
                    if snapshots[key] != nil && value.up.isEmpty && value.flat.isEmpty && value.down.isEmpty && value.unknown.isEmpty {
                        continue
                    }
                    snapshots[key] = value
                    failed.remove(key)
                    if !selectedByUser && (snapshots[source].map { $0.up.isEmpty && $0.down.isEmpty && $0.flat.isEmpty } ?? true)
                        && !(value.up.isEmpty && value.down.isEmpty && value.flat.isEmpty) {
                        source = key
                    }
                }
            } catch {
                guard !Task.isCancelled, auth.isCurrentSession(generation) else { return }
                let e = error as NSError
                if e.domain == "APIService" && [401,403].contains(e.code) {
                    retained.removeAll()
                    denied = true
                    snapshots.removeAll()
                    failed = Set(DiscoverSource.allCases)
                    return
                }
                if e.domain == "APIService" && e.code == 404 && !requestedLegacy {
                    legacy = true
                    continue
                }
                failed.insert(provider)
            }
            let delay = failed.contains(provider) && snapshots.isEmpty ? 5 : (legacy ? 30 : provider == .yahoo ? 20 : 8)
            try? await Task.sleep(for: .seconds(delay))
        }
    }

    nonisolated private static func load(_ source: DiscoverSource, _ token: String, _ generation: UInt64,
                                         _ legacy: Bool) async throws -> [DiscoverSource: MovementSnapshot] {
        if legacy {
            let batch = try await APIService.shared.marketDiscovery(token: token, session: generation)
            let quotes = (batch.venueObservations ?? []).map {
                MovementSnapshot.Quote(native: $0.native, symbol: $0.symbol, currency: $0.currency, product: $0.product,
                    provider: $0.broker, price: $0.price, changePct: $0.changePct,
                    observed: $0.observed, expires: $0.expires, executionAuthority: false)
            }
            return try [.yahoo: MovementSnapshot(.init(provider: "yahoo", candidates: batch.candidates,
                instruments: [], executionAuthority: false), source: .yahoo),
                .kraken: MovementSnapshot(.init(provider: "kraken", candidates: [], instruments: quotes,
                    executionAuthority: false), source: .kraken)]
        }
        let bytes = try await APIService.shared.sendRequest(
            path: "/opportunity-screener/market/movements?provider=" + source.rawValue,
            method: "GET", accessToken: token, label: "discoverMovements", timeoutInterval: 10,
            expectedAuthGeneration: generation)
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        return [source: try MovementSnapshot(decoder.decode(MovementSnapshot.Payload.self, from: bytes), source: source)]
    }
}

struct MarketDiscoveryView: View {
    let accessToken: String
    let accounts: [BrokerAccountResponse]
    let initialAccount: String?
    @ObservedObject var feed: DiscoverFeed
    @ObservedObject private var session = AuthSessionCoordinator.shared
    var body: some View {
        if session.capabilityProfile?.canUseMarketDiscovery == true {
            VStack(spacing: 12) {
                VStack(spacing: 10) {
                    Picker("Exchange", selection: Binding(get: { feed.source }, set: { feed.select($0) })) {
                        ForEach(DiscoverSource.allCases.filter { $0 == feed.source || feed.snapshots[$0] != nil }, id: \.self) { Text($0.title).tag($0) }
                    }
                    #if os(macOS)
                    .pickerStyle(.segmented)
                    #else
                    .pickerStyle(.menu)
                    #endif
                    .accessibilityIdentifier("discover-exchange")
                    Picker("Direction", selection: Binding(get: { feed.direction }, set: { feed.chooseDirection($0) })) {
                        ForEach(["Long","Short","Both"], id: \.self) { Text($0).tag($0) }
                    }.pickerStyle(.segmented).accessibilityIdentifier("discover-direction")
                }
                .padding(.horizontal)
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 0) {
                        if feed.owner == session.sessionGeneration, let batch = feed.snapshots[feed.source] {
                            if batch.up.isEmpty && batch.down.isEmpty && batch.flat.isEmpty && batch.unknown.isEmpty {
                                Text("Prices unavailable")
                            }
                            if feed.direction != "Short" { section("↑ Going Up", batch.up) }
                            if feed.direction == "Both" { section("— Neutral", batch.flat) }
                            if feed.direction != "Long" { section("↓ Going Down", batch.down) }
                            if feed.direction == "Both" && !batch.unknown.isEmpty { section("", batch.unknown) }
                        } else if feed.failed.contains(feed.source) {
                            Text("Prices unavailable")
                        } else { ProgressView() }
                    }.padding(.horizontal)
                }.id(feed.source.rawValue + feed.direction)
            }
            .transaction { $0.animation = nil }
            .padding(.top, 12)
            #if os(macOS)
            .frame(maxWidth: 900)
            #endif
            #if DEBUG && os(macOS)
            .background(DiscoverDraw(feed: feed, key: feed.source.rawValue + feed.direction,
                loaded: feed.snapshots[feed.source].map { !$0.up.isEmpty || !$0.flat.isEmpty || !$0.down.isEmpty } ?? false))
            #endif
        }
    }

    private func section(_ title: String, _ items: [MovementSnapshot.Item]) -> some View {
        Section {
            if items.isEmpty { Text("—").foregroundStyle(.secondary) }
            ForEach(items) { item in
                NavigationLink { destination(item) } label: { MovementLabel(item: item) }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("discover-" + item.id)
                Divider()
            }
        } header: {
            if !title.isEmpty {
                Text(title).font(.headline).foregroundStyle(.secondary).padding(.top, 16).padding(.bottom, 6)
            }
        }
    }

    @ViewBuilder private func destination(_ item: MovementSnapshot.Item) -> some View {
        let q = item.quote
        let account = accounts.first { $0.isActive && $0.id.uuidString.lowercased() == initialAccount?.lowercased() }
        if let row = item.stock {
            let stockAccount = account?.isIBKRBridgeAccount == true ? account : nil
            MarketDetailView(requestSymbol: q.symbol, displayName: row.market.name ?? q.symbol,
                tradeSymbol: q.symbol, accessToken: accessToken, broker: q.provider,
                accountKey: stockAccount?.id.uuidString, instrumentID: q.native,
                discoveryRow: row, discoveryAccount: stockAccount)
        } else {
            let exact = account?.broker.lowercased() == q.provider ? account : nil
            TradingWorkspaceView(accessToken: accessToken, symbol: q.symbol, broker: q.provider,
                accountKey: exact?.brokerConnectionId,
                instrumentContext: BrokerInstrumentContext(provider: q.provider, connectionID: exact?.brokerConnectionId,
                    providerPair: q.native, canonicalSymbol: q.symbol, canonicalAsset: nil, displayName: q.native,
                    accountID: exact?.id.uuidString), followsTradeAlerts: false)
        }
    }
}

private struct MovementLabel: View {
    let item: MovementSnapshot.Item
    var body: some View {
        let q = item.quote
        HStack {
            Text(q.symbol).font(.headline).lineLimit(1).minimumScaleFactor(0.7)
            Spacer()
            TimelineView(.periodic(from: .now, by: 1)) { clock in
                VStack(alignment: .trailing) {
                    if let price = q.price {
                        Text(price.formatted(.number.precision(.significantDigits(2...10))) + " " + q.currency)
                        if let note = item.freshness(clock.date) { Text(note).font(.caption2).foregroundStyle(.secondary) }
                    } else { Text("—") }
                }
            }
            if let pct = q.changePct, q.price != nil {
                Text((pct > 0 ? "+" : "") + pct.formatted(.number.precision(.significantDigits(1...4))) + "%")
                    .foregroundStyle(pct > 0 ? Color.green : pct < 0 ? .red : .secondary)
                    .frame(minWidth: 65, alignment: .trailing)
            } else { Text("—").frame(minWidth: 65, alignment: .trailing) }
        }.monospacedDigit()
        .frame(minHeight: 44)
        .contentShape(Rectangle())
    }
}

#if DEBUG && os(macOS)
/// Time the native update through AppKit drawing. No account or instrument data.
private struct DiscoverDraw: NSViewRepresentable {
    let feed: DiscoverFeed
    let key: String
    let loaded: Bool
    func makeNSView(context: Context) -> Probe { Probe() }
    func updateNSView(_ view: Probe, context: Context) {
        view.feed = loaded ? feed : nil
        view.needsDisplay = true
    }
    final class Probe: NSView {
        weak var feed: DiscoverFeed?
        override func draw(_ dirtyRect: NSRect) {
            guard let feed, let (action, start) = feed.started else { return }
            feed.started = nil
            let elapsed = (ProcessInfo.processInfo.systemUptime - start) * 1000
            let events = ["cold-feed", "cold-open", "cached-open", "direction", "exchange"]
            if let index = events.firstIndex(of: action) {
                print("[Navigation] count=\(index) elapsedMs=\(elapsed)")
                fflush(nil)
            }
        }
    }
}
#endif
