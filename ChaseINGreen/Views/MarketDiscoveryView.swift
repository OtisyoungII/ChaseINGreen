import SwiftUI

@MainActor final class DiscoverFeed: ObservableObject {
    private(set) var snapshots = [DiscoverSource: MovementSnapshot]()
    @Published private(set) var failed = Set<DiscoverSource>()
    @Published private(set) var source = DiscoverSource.kraken
    @Published private(set) var direction = "Both"
    var visible = false
    private(set) var owner: UInt64?
    private var denied = false
    func clear() {
        snapshots.removeAll()
        failed.removeAll()
        selectedByUser = false
        source = .kraken
        direction = "Both"
        denied = false
        owner = nil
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
            for provider in DiscoverSource.providers.sorted(by: { $0.isPublicMarket && !$1.isPublicMarket }) {
                group.addTask(priority: provider.isPublicMarket ? .userInitiated : .utility) {
                    // Give each public request a transport slot before private catalog reads.
                    if !provider.isPublicMarket { try? await Task.sleep(for: .milliseconds(180)) }
                    await self.poll(provider, token, generation)
                }
            }
            await group.waitForAll()
        }
    }

    private func poll(_ provider: DiscoverSource, _ token: String, _ generation: UInt64) async {
        let auth = AuthSessionCoordinator.shared
        while !denied && !Task.isCancelled && auth.isCurrentSession(generation) && auth.capabilityProfile?.canUseMarketDiscovery == true {
            let foreground = visible && source == provider
            #if DEBUG && os(macOS)
            let began = ProcessInfo.processInfo.systemUptime
            #endif
            do {
                let value = try await Self.load(provider, auth.currentAccessToken ?? token, generation, foreground)
                try Task.checkCancellation()
                guard !denied, auth.isCurrentSession(generation),
                      auth.capabilityProfile?.canUseMarketDiscovery == true else { return }
                let changed = value.up.count + value.flat.count + value.down.count
                #if DEBUG && os(macOS)
                let tick = ProcessInfo.processInfo.systemUptime
                let rows = value.up + value.flat + value.down + value.unknown
                let priced = rows.filter { $0.quote.price != nil }.count
                let now = Date().timeIntervalSince1970
                let current = rows.filter { ($0.quote.observed ?? .infinity) <= now && ($0.quote.expires ?? 0) > now }.count
                let code = 10 + (DiscoverSource.providers.firstIndex(of: provider) ?? 7)
                print("[Navigation] count=\(code) included=\(rows.count) priced=\(priced) excluded=\(current) unpriced=\(rows.count-changed) elapsedMs=\((tick-began)*1000)")
                if let requestStart, changed > 0 {
                    print("[Navigation] count=0 elapsedMs=\((tick-requestStart)*1000)")
                    self.requestStart = nil
                }
                fflush(nil)
                #endif
                if provider == source { objectWillChange.send() }
                snapshots[provider] = value
                if failed.contains(provider) { failed.remove(provider) }
                if !selectedByUser && changed > 0 &&
                    (snapshots[source].map { $0.up.isEmpty && $0.down.isEmpty && $0.flat.isEmpty } ?? true) {
                    source = provider
                }
            } catch {
                guard !Task.isCancelled, auth.isCurrentSession(generation) else { return }
                let e = error as NSError
                #if DEBUG && os(macOS)
                let code = 10 + (DiscoverSource.providers.firstIndex(of: provider) ?? 7)
                print("[Navigation] count=\(code) statusCode=\(e.code) elapsedMs=\((ProcessInfo.processInfo.systemUptime-began)*1000)")
                fflush(nil)
                #endif
                if e.domain == "APIService" && e.code == 401 {
                    denied = true
                    snapshots.removeAll()
                    failed = Set(DiscoverSource.providers)
                    return
                }
                if provider == source { objectWillChange.send() }
                if !provider.isPublicMarket || (e.domain == "APIService" && [403,404].contains(e.code)) {
                    snapshots.removeValue(forKey: provider)
                }
                failed.insert(provider)
            }
            // Wake promptly when a user selects a broker with foreground-only reads.
            let seconds = provider == .aqua_perps ? 120 : provider.isPublicMarket ? 8 : foreground ? 10 : 60
            for _ in 0..<seconds {
                do { try await Task.sleep(for: .seconds(1)) } catch { return }
                if !foreground && visible && source == provider && !provider.isPublicMarket { break }
                if foreground && (!visible || source != provider) && !provider.isPublicMarket { break }
            }
        }
    }

    nonisolated private static func load(_ source: DiscoverSource, _ token: String, _ generation: UInt64,
                                         _ foreground: Bool) async throws -> MovementSnapshot {
        let query = source.rawValue + (foreground && (source == .match_trader || source == .robinhood) ? "&selected=true" : "")
        let bytes = try await APIService.shared.sendRequest(
            path: "/opportunity-screener/market/movements?provider=" + query,
            method: "GET", accessToken: token, label: "discoverMovements", timeoutInterval: 12,
            expectedAuthGeneration: generation)
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        return try MovementSnapshot(decoder.decode(MovementSnapshot.Payload.self, from: bytes), source: source)
    }
}

struct MarketDiscoveryView: View {
    let accessToken: String
    let accounts: [BrokerAccountResponse]
    let initialAccount: String?
    @State private var selected: MovementSnapshot.Item?
    @ObservedObject var feed: DiscoverFeed
    @ObservedObject private var session = AuthSessionCoordinator.shared
    var body: some View {
        if session.capabilityProfile?.canUseMarketDiscovery == true {
            VStack(spacing: 12) {
                VStack(spacing: 10) {
                    Picker("Provider", selection: Binding(get: { feed.source }, set: { feed.select($0) })) {
                        ForEach(DiscoverSource.providers, id: \.self) { Text($0.title).tag($0) }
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
                #if os(macOS)
                if feed.owner == session.sessionGeneration, let batch = feed.snapshots[feed.source] {
                    MovementTable(batch: batch, key: feed.source.rawValue + feed.direction,
                                  direction: feed.direction) { selected = $0 }
                        .padding(.horizontal)
                } else if feed.failed.contains(feed.source) {
                    Text("Prices unavailable").frame(maxHeight: .infinity)
                } else { ProgressView().frame(maxHeight: .infinity) }
                #else
                ScrollViewReader { reader in
                    ScrollView {
                        LazyVStack(alignment: .leading, spacing: 0) {
                            Color.clear.frame(height: 1).id("discover-start")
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
                    }
                    .onChange(of: feed.source.rawValue + feed.direction) { _, _ in
                        reader.scrollTo("discover-start", anchor: .top)
                    }
                }
                #endif
            }
            .navigationDestination(isPresented: Binding(get: { selected != nil }, set: { if !$0 { selected = nil } })) {
                if let selected, feed.owner == session.sessionGeneration { destination(selected) }
            }
            .transaction { $0.animation = nil }
            .padding(.top, 12)
            .onAppear { feed.visible = true }
            .onDisappear { feed.visible = false }
            #if os(macOS)
            .frame(maxWidth: 1040)
            #endif
            #if DEBUG && os(macOS)
            .background(DiscoverDraw(feed: feed, key: feed.source.rawValue + feed.direction,
                loaded: feed.snapshots[feed.source] != nil))
            #endif
        }
    }

    #if !os(macOS)
    private func section(_ title: String, _ items: [MovementSnapshot.Item]) -> some View {
        Group {
            if !title.isEmpty {
                Text(title).font(.headline).foregroundStyle(.secondary).padding(.top, 16).padding(.bottom, 6)
            }
            if items.isEmpty { Text("—").foregroundStyle(.secondary) }
            ForEach(items) { item in
                Button { selected = item } label: { MovementLabel(item: item) }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("discover-" + item.id)
            }
        }
    }

    #endif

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
            let exact = accounts.first { a in
                a.isActive && a.id == q.accountId && a.brokerConnectionId?.lowercased() == q.connectionId?.uuidString.lowercased()
                    && (a.broker.lowercased() == q.provider || (q.provider == "match_trader" && ProviderRefreshPolicy.identity(a.broker) == "aqua"))
            }
            TradingWorkspaceView(accessToken: accessToken, symbol: q.symbol, broker: q.provider,
                accountKey: exact?.id.uuidString,
                instrumentContext: BrokerInstrumentContext(provider: q.provider, connectionID: exact?.brokerConnectionId,
                    providerPair: q.native, canonicalSymbol: q.symbol, canonicalAsset: nil, displayName: q.native,
                    accountID: exact?.id.uuidString), followsTradeAlerts: false)
        }
    }
}

#if !os(macOS)
private struct MovementLabel: View {
    let item: MovementSnapshot.Item
    var body: some View {
        let q = item.quote
        HStack {
            Text(q.symbol).font(.headline).lineLimit(1).minimumScaleFactor(0.7)
            Spacer()
            TimelineView(.explicit([Date(), Date(timeIntervalSince1970: q.expires ?? 0)].sorted())) { clock in
                VStack(alignment: .trailing) {
                    if let price = q.price {
                        Text(price.formatted(.number.precision(.significantDigits(2...10))) + " " + q.currency)
                        if let note = item.freshness(max(Date(), clock.date)) { Text(note).font(.caption2).foregroundStyle(.secondary) }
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
        .overlay(alignment: .bottom) { Divider() }
        .contentShape(Rectangle())
    }
}

#endif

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

#if os(macOS)
private struct MovementTable: NSViewRepresentable {
    typealias Item = MovementSnapshot.Item
    let batch: MovementSnapshot
    let key: String
    let direction: String
    let open: (Item) -> Void

    func makeCoordinator() -> Rows { Rows() }
    func makeNSView(context: Context) -> NSScrollView {
        let scroll = NSScrollView()
        let table = NSTableView()
        let column = NSTableColumn(identifier: .init("movement"))
        column.resizingMask = .autoresizingMask
        table.addTableColumn(column)
        table.headerView = nil
        table.backgroundColor = .clear
        table.rowHeight = 44
        table.selectionHighlightStyle = .none
        table.allowsEmptySelection = true
        table.columnAutoresizingStyle = .lastColumnOnlyAutoresizingStyle
        table.delegate = context.coordinator
        table.dataSource = context.coordinator
        scroll.hasVerticalScroller = true
        scroll.drawsBackground = false
        scroll.documentView = table
        return scroll
    }
    func updateNSView(_ scroll: NSScrollView, context: Context) {
        guard let table = scroll.documentView as? NSTableView else { return }
        let rows = context.coordinator
        rows.open = open
        rows.data.removeAll(keepingCapacity: true)
        func append(_ title: String, _ items: [Item]) {
            if !title.isEmpty { rows.data.append((title,nil)) }
            for item in items { rows.data.append(("",item)) }
        }
        if batch.up.isEmpty && batch.down.isEmpty && batch.flat.isEmpty && batch.unknown.isEmpty {
            append("Prices unavailable", [])
        } else {
            if direction != "Short" { append("↑ Going Up", batch.up) }
            if direction == "Both" { append("— Neutral", batch.flat) }
            if direction != "Long" { append("↓ Going Down", batch.down) }
            if direction == "Both" { append("", batch.unknown) }
        }
        table.reloadData()
        if rows.key != key {
            rows.key = key
            table.scrollRowToVisible(0)
        }
    }

    @MainActor final class Rows: NSObject, NSTableViewDataSource, NSTableViewDelegate {
        var data = [(String, Item?)]()
        var key = ""
        var open: ((Item) -> Void)?
        func tableView(_ tableView: NSTableView, shouldSelectRow row: Int) -> Bool { false }
        func numberOfRows(in tableView: NSTableView) -> Int { data.count }
        func tableView(_ tableView: NSTableView, viewFor tableColumn: NSTableColumn?, row: Int) -> NSView? {
            let (title,item) = data[row]
            guard let item else {
                let header = NSTextField(labelWithString: title)
                header.font = .preferredFont(forTextStyle: .headline)
                header.textColor = .secondaryLabelColor
                return header
            }
            let ident = NSUserInterfaceItemIdentifier("quote")
            let cell = tableView.makeView(withIdentifier: ident, owner: nil) as? Cell ?? Cell()
            cell.identifier = ident
            cell.configure(item) { [weak self] in self?.open?(item) }
            return cell
        }
    }

    @MainActor final class Cell: NSView {
        private let ticker = NSTextField(labelWithString: "")
        private let price = NSTextField(labelWithString: "")
        private let movement = NSTextField(labelWithString: "")
        private let button = NSButton()
        private var expiry: Task<Void, Never>?
        private var open: (() -> Void)?
        @objc private func activate() { open?() }
        init() {
            super.init(frame: .zero)
            for field in [ticker,price,movement] {
                addSubview(field)
                field.setAccessibilityElement(false)
                field.lineBreakMode = .byTruncatingTail
                field.alignment = field === ticker ? .left : .right
                field.font = .monospacedDigitSystemFont(ofSize: NSFont.systemFontSize,
                    weight: field === ticker ? .semibold : .regular)
            }
            button.title = ""
            button.isBordered = false
            button.target = self
            button.action = #selector(activate)
            addSubview(button)
        }
        required init?(coder: NSCoder) { nil }
        override func layout() {
            super.layout()
            let w = bounds.width
            ticker.frame = CGRect(x: 0, y: 12, width: w * 0.33, height: 20)
            price.frame = CGRect(x: w * 0.33, y: 12, width: max(0,w * 0.67 - 100), height: 20)
            movement.frame = CGRect(x: w - 96, y: 12, width: 96, height: 20)
            button.frame = bounds
        }
        func configure(_ item: Item, action: @escaping () -> Void) {
            expiry?.cancel()
            open = action
            let q = item.quote
            ticker.stringValue = q.symbol
            button.setAccessibilityIdentifier("discover-" + item.id)
            if let n = q.changePct, q.price != nil {
                movement.stringValue = (n > 0 ? "+" : "") + n.formatted(.number.precision(.significantDigits(1...4))) + "%"
                movement.textColor = n > 0 ? .systemGreen : n < 0 ? .systemRed : .secondaryLabelColor
            } else {
                movement.stringValue = "—"
                movement.textColor = .secondaryLabelColor
            }
            refresh(item)
            if let end = q.expires {
                let delay = end - Date().timeIntervalSince1970
                if delay > 0 && delay < 86400 {
                    expiry = Task { [weak self] in
                        do { try await Task.sleep(for: .seconds(delay)) } catch { return }
                        self?.refresh(item)
                    }
                }
            }
        }
        private func refresh(_ item: Item) {
            let q = item.quote
            let amount = q.price.map { $0.formatted(.number.precision(.significantDigits(2...10))) + " " + q.currency } ?? "—"
            price.stringValue = amount + (item.freshness(Date()).map { " · " + $0 } ?? "")
            button.setAccessibilityLabel([q.symbol, price.stringValue, movement.stringValue].joined(separator: ", "))
        }
    }
}
#endif
