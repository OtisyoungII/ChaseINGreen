import SwiftUI

/// Native translation of brokers-room.html. One persistent surface per provider;
/// entering changes that surface's geometry rather than navigating to a copy.
struct BrokerRoomView: View {
    let accessToken: String
    var initialProvider: String? = nil
    var initialAccountID: UUID? = nil
    @State private var appliedInitialHint = false
    @State private var requiresAccountChoice: Set<String> = []
    @ObservedObject private var session = AuthSessionCoordinator.shared
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    @State private var selected = 0
    @State private var expanded = false
    @State private var roomVisible = false
    @State private var accounts: [BrokerAccountResponse] = []
    @State private var positions: [LoggedTradeResponse] = []
    @State private var selectedAccounts: [String: UUID] = [:]
    @State private var aquaReads: [UUID: AquaRoomRead] = [:]
    @State private var syncingAccountID: UUID?
    @State private var robinhoodRefresh: RHTruth?
    @State private var robinhoodFailure: [UUID: String] = [:]
    @State private var syncMessages: [UUID: String] = [:]
    @State private var error: String?
    @State private var loaded = false
    @State private var rosterRequest: UUID?
    private var loading: Bool { rosterRequest != nil }
    @State private var loadedSessionGeneration: UInt64?
    @State private var lastRead: Date?
    @State private var positionReadFailed = false
    @State private var positionsLoaded = false
    @State private var showingUniversal = false
    @State private var showingWatchlist = false
    @State private var watchSymbol: String?
    @State private var showingMarket = false
    @State private var selectedInstruments: [UUID: String] = [:]
    @State private var selectedTimeframes: [UUID: String] = [:]
    @State private var groups: [String: String] = [:]
    @State private var selectedGroup = "All groups"
    @State private var organizingAccount: BrokerAccountResponse?
    private var internalAccess: Bool { session.capabilityProfile?.canAccessBatCave == true }
    private var ownerScope: String { APIRefreshKey.ownerScope(accessToken: accessToken) }
    private let brokers = RoomBroker.allCases
    private var broker: RoomBroker { brokers[selected] }
    private var permitted: Bool { BrokerRoomAccessPolicy.permits(session.capabilityProfile) }

    var body: some View {
        Group {
            if permitted { room }
            else { ContentUnavailableView("Workspace unavailable", systemImage: "lock", description: Text("Your current account does not have access to this workspace.")) }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background { BrokerRoomEnvironment(accent: broker.accent).ignoresSafeArea() }
        #if os(iOS)
        .toolbarColorScheme(.dark, for: .navigationBar)
        #endif
        #if os(macOS)
        .navigationTitle("")
        #else
        .navigationTitle("Batcave")
        #endif
        .appInlineNavigationTitle()
        #if os(iOS)
        .toolbarBackground(.hidden, for: .navigationBar)
        #endif
        .navigationBarBackButtonHidden(expanded)
        .simultaneousGesture(DragGesture(minimumDistance: 24).onEnded { gesture in
            if expanded && gesture.startLocation.x < 24 && gesture.translation.width > 70
                && abs(gesture.translation.height) < 70 {
                animate { expanded = false }
            }
        })
        .toolbar {
            #if os(macOS)
            ToolbarItem(placement: .principal) {
                Text("Batcave").font(.headline).foregroundStyle(.white)
            }
            #endif
            if expanded {
                ToolbarItem(placement: AppToolbar.leading) {
                    Button { animate { expanded = false } } label: {
                        Label("Back", systemImage: "chevron.left")
                    }.accessibilityIdentifier("broker-room-back")
                }
            }
            if permitted && session.capabilityProfile?.canReviewCopyQualification == true {
                ToolbarItem(placement: AppToolbar.secondary) {
                    NavigationLink {
                        CopyTraderQualificationView(accounts: accounts.filter { eligible($0, provider: "matchtrader") }, accessToken: accessToken)
                    } label: { Label("Copy Trader · qualification", systemImage: "arrow.triangle.branch") }
                    .buttonStyle(.bordered)
                    .accessibilityIdentifier("broker-room-copy-trader")
                }
            }
            if permitted {
                ToolbarItem(placement: AppToolbar.trailing) {
                    Menu {
                        Button("All Positions · Universal", systemImage: "globe") { showingUniversal = true }
                        Button("Watchlist", systemImage: "star") { showingWatchlist = true }
                        NavigationLink { TradingCalendarView(accessToken: accessToken) } label: { Label("Journal & performance", systemImage: "calendar") }
                        if EpisodeReplayAccess.permits(session.capabilityProfile) {
                            NavigationLink { AdminEpisodeHistoryView(accessToken: accessToken) } label: {
                                Label("Decision Replay · recorded shadow episodes", systemImage: "play.rectangle")
                            }
                            NavigationLink {
                                OwnerRegistryView(accessToken: accessToken, generation: session.sessionGeneration)
                            } label: {
                                Label("Auto Trader · Account registry", systemImage: "lock.shield")
                            }
                            NavigationLink { AdvancedAdminOperationsView(accessToken: accessToken) } label: {
                                Label("Observer & system diagnostics", systemImage: "waveform.path")
                            }
                            NavigationLink { AdminHomeView(accessToken: accessToken) } label: {
                                Label("People, Research & Learning", systemImage: "person.2")
                            }
                        }
                        Button("Refresh retained truth", systemImage: "arrow.clockwise") { Task { await load(force: true) } }.disabled(loading)
                    } label: { Label("Tools", systemImage: "globe").labelStyle(.titleAndIcon).accessibilityLabel("Workstation destinations") }
                }
            }
        }
        .sheet(item: $organizingAccount) { account in
            AccountOrganizationSheet(account: account, accessToken: accessToken,
                group: groups[account.id.uuidString] ?? "") { group in
                guard accounts.contains(where: { $0.id == account.id && $0.userId == account.userId }) else { return }
                groups[account.id.uuidString] = group.isEmpty ? nil : group
                WorkspaceAccountGroups.save(groups, owner: ownerScope)
                await load(force: true)
            }
        }
        .sheet(isPresented: $showingUniversal) {
            NavigationStack {
                if permitted { universal }
                else { Text("Workspace access unavailable") }
            }
        }
        .sheet(isPresented: $showingWatchlist, onDismiss: { showingMarket = watchSymbol != nil && permitted }) {
            if permitted {
                NavigationStack {
                    WatchlistView(accessToken: accessToken) { symbol in
                        watchSymbol = symbol
                        showingWatchlist = false
                    }
                }
            }
        }
        .navigationDestination(isPresented: $showingMarket) {
            if permitted, let symbol = watchSymbol {
                MarketDetailView(requestSymbol: symbol, displayName: symbol, tradeSymbol: symbol, accessToken: accessToken)
            }
        }
        .onAppear { roomVisible = true }
        .onDisappear { roomVisible = false }
        // Selection changes cancel only the provider view, never the shared account request.
        .task(id: "\(session.sessionGeneration):\(scenePhase):\(roomVisible):\(permitted)") {
            if loadedSessionGeneration != session.sessionGeneration {
                accounts = []; positions = []; selectedAccounts = [:]; aquaReads = [:]; syncMessages = [:]; robinhoodRefresh = nil; robinhoodFailure = [:]
                groups = WorkspaceAccountGroups.read(owner: ownerScope); selectedGroup = "All groups"
                selectedInstruments = [:]; selectedTimeframes = [:]
                organizingAccount = nil
                rosterRequest = nil; lastRead = nil; loaded = false; positionsLoaded = false; error = nil
                loadedSessionGeneration = session.sessionGeneration
            }
            guard scenePhase == .active, roomVisible, permitted else { return }
            rosterRequest = nil
            await load()
            await refreshSelectedAccount()
            while !Task.isCancelled && scenePhase == .active && roomVisible {
                do { try await Task.sleep(for: .seconds(30)) } catch { return }
                guard !Task.isCancelled, scenePhase == .active else { return }
                await load()
                await refreshSelectedAccount()
            }
        }
        .task(id: "\(session.sessionGeneration):\(scenePhase):\(roomVisible):\(expanded):\(broker.rawValue):\(selectedAccounts[broker.rawValue]?.uuidString ?? "none")") {
            guard loadedSessionGeneration == session.sessionGeneration, loaded, error == nil else { return }
            await refreshSelectedAccount()
        }
        .onReceive(NotificationCenter.default.publisher(for: .ledgerTruthDidChange)) { _ in
            Task { await load(force: true) }
        }
        .onChange(of: session.capabilityProfile) { _, _ in
            if !permitted { rosterRequest = nil; lastRead = nil; accounts = []; positions = []; aquaReads = [:]; selectedAccounts = [:]; syncMessages = [:]; robinhoodRefresh = nil; robinhoodFailure = [:]; loaded = false; expanded = false; showingUniversal = false; showingWatchlist = false; showingMarket = false; watchSymbol = nil }
        }
    }

    private var room: some View {
        GeometryReader { geometry in
            ScrollView(.vertical) {
                VStack(spacing: 12) {
                    if !expanded {
                        VStack(spacing: 10) {
                            Text("THE BROKER ROOM").font(.caption2.bold()).tracking(3).foregroundStyle(broker.accent)
                            Text("Choose your vantage point.").font(.system(size: 31, weight: .semibold, design: .rounded)).tracking(-1.4).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
                            Text("Move through the room. Tap the closest surface to step inside.")
                                .font(.caption).foregroundStyle(.white.opacity(0.65)).multilineTextAlignment(.center)
                        }.padding(.horizontal, 32).padding(.top, 16)
                    }
                    stage(size: CGSize(width: geometry.size.width, height: WorkspaceLayoutPolicy.brokerRoomHeight(availableHeight: geometry.size.height, expanded: expanded)))
                    if !expanded {
                        HStack(spacing: 25) {
                            rotationButton(-1)
                            HStack(spacing: 7) {
                                ForEach(brokers.indices, id: \.self) { index in
                                    Capsule().fill(index == selected ? broker.accent : .white.opacity(0.3))
                                        .frame(width: index == selected ? 22 : 5, height: 5)
                                }
                            }
                            rotationButton(1)
                        }
                        Text("SWIPE TO ROTATE · TAP THE CLOSEST SURFACE")
                            .font(.system(size: 9, weight: .semibold)).tracking(1.1).foregroundStyle(.white.opacity(0.5))
                            .padding(.bottom, 12)
                    }
                }
            }
            .scrollDisabled(expanded)
            .foregroundStyle(.white)
        }
    }

    private func stage(size: CGSize) -> some View {
        #if os(macOS)
        let height = expanded ? max(300, size.height - 12) : 380
        let width = min(300, size.width * 0.72)
        let expandedWidth = min(1000, max(0, size.width - 32))
        let neighborDistance = min(size.width * 0.525, 330)
        #else
        let height = expanded ? max(300, size.height - 12) : max(330, size.height - 240)
        let width = min(280, size.width * 0.72)
        let expandedWidth = size.width - 24
        let neighborDistance = size.width * 0.525
        #endif
        return ZStack {
            ForEach(brokers.indices, id: \.self) { index in
                let offset = roomOffset(index)
                let front = offset == 0
                let item = brokers[index]
                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        surfaceHeader(item, index: index)
                        BrokerRoomOrb(glyph: item.glyph, accent: broker.accent)
                            .frame(height: expanded && front ? 190 : 135)
                        Text(item.scope.uppercased()).font(.system(size: 10, weight: .bold)).tracking(1.5).foregroundStyle(broker.accent)
                        Text(item.headline).font(.system(size: expanded && front ? 43 : 29, weight: .medium, design: .rounded)).tracking(-1.3)
                        Divider().overlay(.white.opacity(0.2))
                        if expanded && front {
                            BrokerRoomContent { AnyView(details(item)) }
                        } else {
                            HStack {
                                Text(summary(item)).font(.caption2).foregroundStyle(.white.opacity(0.75))
                                Spacer()
                                Image(systemName: "arrow.up.right").foregroundStyle(broker.accent)
                            }
                        }
                    }.padding(expanded && front ? 25 : 22)
                }
                .scrollDisabled(!expanded || !front)
                .frame(width: expanded && front ? expandedWidth : width, height: height)
                .background(surfaceBackground)
                .clipShape(RoundedRectangle(cornerRadius: 25))
                .overlay(RoundedRectangle(cornerRadius: 25).stroke(.white.opacity(0.27), lineWidth: 1))
                .shadow(color: .black.opacity(0.4), radius: 24, y: 24)
                .scaleEffect(front ? 1 : 0.70, anchor: .bottom)
                .rotation3DEffect(.degrees(front ? 0 : Double(-offset) * 20), axis: (x: 0, y: 1, z: 0), perspective: 0.35)
                .offset(x: front ? 0 : CGFloat(offset) * neighborDistance, y: front ? 0 : -20)
                .opacity(expanded && !front || abs(offset) > 1 ? 0 : front ? 1 : 0.9)
                .zIndex(front ? 5 : 1)
                .allowsHitTesting(!expanded || front)
                .onTapGesture {
                    guard !expanded else { return }
                    appliedInitialHint = true
                    animate { if front { expanded = true } else { selected = index } }
                    if front {
                        #if DEBUG
                        print("[BrokerRoomIntent] layer=enter work=retained-account-read")
                        #endif
                        Task { await load() }
                    }
                }
                .accessibilityIdentifier("broker-room-\(item.rawValue)")
            }
        }
        .frame(maxWidth: .infinity).frame(height: height)
        .simultaneousGesture(DragGesture(minimumDistance: 35).onEnded { value in
            guard !expanded, abs(value.translation.width) > abs(value.translation.height) * 1.2 else { return }
            rotate(value.translation.width < 0 ? 1 : -1)
        })
    }

    private var surfaceBackground: some View {
        ZStack {
            Color(red: 0.035, green: 0.045, blue: 0.075)
            broker.accent.opacity(0.12)
            LinearGradient(colors: [.white.opacity(0.10), .clear], startPoint: .topLeading, endPoint: .bottomTrailing)
            RadialGradient(colors: [broker.accent.opacity(0.15), .clear], center: .topTrailing, startRadius: 0, endRadius: 350)
        }
    }

    private func surfaceHeader(_ item: RoomBroker, index: Int) -> some View {
        HStack(spacing: 10) {
            Text(item.glyph).font(.headline).foregroundStyle(.black)
                .frame(width: 33, height: 33).background(broker.accent, in: RoundedRectangle(cornerRadius: 11))
            Text(item.title).font(.headline).lineLimit(2).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 2)
            Text(String(format: "%02d / %02d", index + 1, brokers.count)).font(.system(size: 9, weight: .bold)).foregroundStyle(.white.opacity(0.5))
        }
    }

    @ViewBuilder private func details(_ item: RoomBroker) -> some View {
        if let error { Text(error).font(.caption).foregroundStyle(.orange) }
        if !loaded { ProgressView("Loading retained broker truth…") }
        if item == .robinhood {
            Text("Crypto connection only. Equities, options and the total Robinhood portfolio are not covered. Empty crypto holdings do not mean your investment portfolio is empty.")
                .font(.callout).foregroundStyle(.white.opacity(0.75))
        }
        accountFilters
        let list = brokerAccounts(item)
        if list.isEmpty && loaded {
            Text("No current accounts in this group. Check your connection below.").font(.callout)
            if item == .robinhood {
                NavigationLink("Check saved Robinhood Crypto connections") {
                    RobinhoodConnectionView(accessToken: accessToken)
                }
            }
        }
        if !list.isEmpty {
            Picker("Account", selection: Binding<UUID?>(get: { selectedAccounts[item.rawValue] }, set: { chooseAccount($0, for: item) })) {
                Text("Choose an account").tag(UUID?.none)
                ForEach(list) { account in Text(accountName(account)).tag(Optional(account.id)) }
            }.tint(broker.accent)
        }
        if let account = list.first(where: { $0.id == selectedAccounts[item.rawValue] }) {
            if EpisodeReplayAccess.permits(session.capabilityProfile),
               let connection = account.brokerConnectionId.flatMap(UUID.init(uuidString:)) {
                NavigationLink("Execution diagnostics") {
                    RossAccountEvidence(account: account, connection: connection, token: accessToken,
                                        generation: session.sessionGeneration)
                }
            }
            if item == .aqua {
                NewTradeButton(accessToken: accessToken, accountID: account.id, symbol: selectedInstruments[account.id])
            }
            BrokerRoomContent { accountNavigation(account, item: item) }
            accountDetails(account)
            if eligible(account, provider: item.rawValue),
               account.brokerConnectionId != nil {
                Button {
                    Task { await syncAccount(account, provider: item.rawValue) }
                } label: {
                    Label(syncingAccountID == account.id ? "Reading account…" : (item == .aqua ? "Sync this Aqua account" : item == .ibkr ? "Refresh uploaded IBKR account" : "Sync this \(item.title) account"),
                          systemImage: "arrow.clockwise")
                }
                .buttonStyle(.borderedProminent)
                .disabled(syncingAccountID != nil)
                .accessibilityIdentifier("broker-account-provider-sync")
                Text(item == .ibkr ? "Reads the latest uploaded account evidence; does not restart or contact your Gateway." : "Read this account from its provider. Retained values keep their source timestamps; no trades are submitted.")
                    .font(.caption).foregroundStyle(.secondary)
                if let message = syncMessages[account.id] { Text(message).font(.caption) }
            }
            if ManualPositionManagementPolicy.permits(session.capabilityProfile),
               account.broker.lowercased().contains("aqua") || account.broker.lowercased().contains("match"),
               let rawConnection = account.brokerConnectionId, let connection = UUID(uuidString: rawConnection) {
                NavigationLink {
                    ManualPositionManagementView(account: account, connection: connection, accessToken: accessToken)
                        .id("manual|\(session.sessionGeneration)|\(account.id)|\(connection)")
                } label: { Label("Manage live positions & pending orders", systemImage: "slider.horizontal.3") }
                .buttonStyle(.bordered)
            }
            BrokerTradingSurface(accessToken: accessToken, account: account, positions: accountPositions(account),
                selected: Binding(get: { selectedInstruments[account.id] }, set: { selectedInstruments[account.id] = $0 }),
                timeframe: Binding(get: { selectedTimeframes[account.id] }, set: { selectedTimeframes[account.id] = $0 }))
                .id("\(session.sessionGeneration)|\(account.id)")
        } else if list.count > 1 {
            Text("Select the account to view its own positions and balances.").font(.caption)
        }
        Divider().overlay(.white.opacity(0.2))
        NavigationLink {
            ScrollView {
                BrokerManagementPanel(
                    selectedSymbol: "", accessToken: accessToken,
                    focusedProvider: item.rawValue, focusedAccountID: nil,
                    onProviderSelected: { _ in }, onAccountSelected: { _, _, _ in },
                    onConnectionDisconnected: { _, _ in }, onSyncComplete: { await load(force: true) }
                ).padding()
            }.navigationTitle("Broker Management").appInlineNavigationTitle()
            #if os(macOS)
            .safeAreaInset(edge: .top, spacing: 0) { BrokerRoomReturn() }
            #endif
        } label: { Label("Connect / manage broker", systemImage: "link") }
        NavigationLink { BrokerAccountsView(accessToken: accessToken, initialBroker: BrokerPreset.from(item.rawValue)) } label: { Label("Account records & settings", systemImage: "building.columns") }
        Text("Connection capability does not grant execution authority. Existing trade confirmation and authorization remain required.")
            .font(.caption).foregroundStyle(.white.opacity(0.55))
    }

    private func accountNavigation(_ account: BrokerAccountResponse, item: RoomBroker) -> AnyView {
        return AnyView(LazyVGrid(columns: [GridItem(.adaptive(minimum: 110), spacing: 8)], spacing: 8) {
                NavigationLink {
                    List { ForEach(accountPositions(account)) { position in positionRow(position) } }
                        .navigationTitle("Positions · \(account.accountId)")
                } label: { Label("Positions", systemImage: "chart.bar") }
                if item == .aqua, ManualPositionManagementPolicy.permits(session.capabilityProfile),
                   let raw = account.brokerConnectionId, let connection = UUID(uuidString: raw) {
                    NavigationLink {
                        ManualPositionManagementView(account: account, connection: connection, accessToken: accessToken, pendingOnly: true)
                            .id("orders|\(session.sessionGeneration)|\(account.id)|\(connection)")
                    } label: { Label("Orders", systemImage: "list.bullet") }
                }
                NavigationLink {
                    TradingCalendarView(accessToken: accessToken, accountKey: account.id.uuidString)
                } label: { Label("History", systemImage: "calendar") }
        }.buttonStyle(.bordered).lineLimit(1).minimumScaleFactor(0.85))
    }

    private var accountFilters: some View {
        VStack(alignment: .leading, spacing: 8) {
            if !groups.values.filter({ !$0.isEmpty }).isEmpty {
                Picker("Group", selection: $selectedGroup) {
                    Text("All groups").tag("All groups")
                    ForEach(Array(Set(groups.values.filter { !$0.isEmpty })).sorted(), id: \.self) { Text($0).tag($0) }
                }
            }
        }
    }

    private func accountDetails(_ account: BrokerAccountResponse) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(accountName(account)).font(.title3.bold())
            if let group = groups[account.id.uuidString], !group.isEmpty { Text(group).font(.caption) }
            if account.isRobinhoodCrypto {
                RobinhoodEvidencePanel(account: account, token: accessToken,
                    refresh: robinhoodRefresh.flatMap { account.robinhoodItem($0) == nil ? nil : $0 },
                    refreshFailure: robinhoodFailure[account.id])
                    .id("\(session.sessionGeneration)|\(account.id)|\(account.brokerConnectionId ?? "")")
            } else {
                standardDetails(account)
            }
            accountLinks(account)
        }
    }

    @ViewBuilder private func standardDetails(_ account: BrokerAccountResponse) -> some View {
            let aqua = RoomBroker.aqua.matches(account.broker) && !manual(account)
            if aqua {
                AquaCapacityPanel(account: account, read: aquaReads[account.id])
            } else {
                Text(manual(account) ? "Manual account · user-maintained values" : account.workspaceReason ?? (account.brokerConnectionId == nil ? "Account connection needs verification. Open connection settings below." : "Connected account · retained broker evidence"))
                    .font(.callout).foregroundStyle(.secondary)
            }
            if !aqua {
                TimelineView(.periodic(from: .now, by: 15)) { _ in
                Text("\(manual(account) ? "Manually updated" : fresh(account) ? "Account observed" : "Last known / freshness unverified") · \(readable(observationTime(account)))")
                    .font(.caption).foregroundStyle(fresh(account) ? broker.accent : .orange)
                }
            }
            if let connectionID = account.brokerConnectionId {
                TimelineView(.periodic(from: .now, by: 5)) { _ in
                    Text(AppRefreshCoordinator.shared.providerRefreshStatus(provider: broker.rawValue,
                        connectionID: "\(connectionID):\(account.id)", accessToken: accessToken))
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
            if !aqua {
                let metrics: [(String, Double?)] = [("Balance", account.balance), ("Equity", account.equity),
                    ("Available funds", account.availableFunds), ("Cash", account.cashBalance),
                    ("Buying power", account.buyingPower), ("Reported unrealized P/L", account.unrealizedPnl),
                    ("Reported daily drawdown remaining", account.dailyDrawdownRemaining),
                    ("Reported total drawdown remaining", account.maxDrawdownRemaining)]
                ForEach(metrics.indices, id: \.self) { index in
                    if let value = metrics[index].1 { valueRow(metrics[index].0, MarketNumberFormat.currency(value, code: account.currency)) }
                }
                if metrics.allSatisfy({ $0.1 == nil }) {
                    Text("Account values have not been supplied. A verified API key alone does not establish account observation.").font(.caption)
                }
                Text("Currency: \(account.currency ?? "Unavailable") · \(manual(account) ? "manual values" : "reported values, not live quotes")").font(.caption).foregroundStyle(.secondary)
            }
            let matching = accountPositions(account)
            if RoomBroker.kraken.matches(account.broker), !manual(account) {
                krakenCapital(account, positions: matching)
            }
            if !aqua || !matching.isEmpty { Text(aqua ? "Retained position records" : "Holdings & open positions").font(.headline) }
            if positionReadFailed { Text("Refresh failed; retained positions may be stale.").foregroundStyle(.orange) }
            if matching.isEmpty && !aqua {
                Text(!positionReadFailed && fresh(account) && account.brokerCurrentState?.currentHoldingCount == 0 ? "No holdings in the fresh account snapshot" : "Position evidence unavailable; not confirmed empty").font(.caption)
            }
            ForEach(Array(matching.prefix(3))) { position in positionRow(position) }
            if matching.count > 3 {
                DisclosureGroup("Show \(matching.count - 3) more positions") {
                    ForEach(Array(matching.dropFirst(3))) { position in positionRow(position) }
                }
            }
    }

    private func accountLinks(_ account: BrokerAccountResponse) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            NavigationLink { TradingCalendarView(accessToken: accessToken, accountKey: account.id.uuidString) }
                label: { Label("Account journal & calendar", systemImage: "calendar") }
                .buttonStyle(.bordered)
            Text("Recorded history, manual entries and simulated episodes retain their own provenance. Broker performance is unavailable without matching execution and cash-flow evidence.").font(.caption).foregroundStyle(.secondary)
            Button("Name & group", systemImage: "folder") { organizingAccount = account }
            if internalAccess {
                DisclosureGroup("Account diagnostics") {
                    Text("Canonical account: \(account.id)")
                    Text("Provider account: \(account.accountId)")
                    Text("Connection: \(account.brokerConnectionId ?? "Unverified")")
                    Text("Source: \(account.sourceMode ?? "Unresolved") · \(account.isRobinhoodCrypto ? "See authenticated evidence" : account.connectionStatus ?? "Unknown")")
                    Text("Observation: \(observationTime(account) ?? "Unavailable")")
                    Text("State: \(account.workspaceState ?? "Not supplied")")
                }.font(.caption)
            }
        }
    }

    private func valueRow(_ title: String, _ value: String) -> some View {
        HStack { Text(title).foregroundStyle(.white.opacity(0.65)); Spacer(); Text(value) }.font(.callout)
    }
    private func number(_ value: Double?) -> String { value.map { $0.formatted(.number.precision(.fractionLength(0...6))) } ?? "Unavailable" }
    private func readable(_ raw: String?) -> String {
        guard let raw else { return "Unavailable" }
        let parser = ISO8601DateFormatter(); parser.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        let date = parser.date(from: raw) ?? ISO8601DateFormatter().date(from: raw)
        return date?.formatted(date: .abbreviated, time: .standard) ?? "Unavailable"
    }
    private func accountName(_ account: BrokerAccountResponse) -> String {
        if RoomBroker.aqua.matches(account.broker), let number = account.accountNumber, !number.isEmpty {
            return (account.displayName ?? "AquaFunded") + " · •••• " + number.suffix(4)
        }
        let name = account.displayName ?? account.accountName ?? account.accountTitle ?? account.connectionName ?? "Account"
        if account.broker.lowercased() == "ibkr" {
            return BrokerPositionPresentation.ibkrAccountLabel(alias: account.displayName,
                nativeID: account.accountNumber ?? account.accountId, classification: account.accountType)
        }
        if account.displayName == nil && [account.accountId, account.accountNumber].compactMap({ $0 }).contains(name) {
            let provider = brokers.first { $0.matches(account.broker) }?.title ?? account.broker
            return "\(provider) · …\(name.suffix(6))"
        }
        return name
    }
    private var aquaChoiceKey: String { "brokerRoom.aqua.v1." + ownerScope }

    private func identityForAqua(_ account: BrokerAccountResponse) -> AquaSelection.Identity {
        .init(id: account.id, connection: account.brokerConnectionId, number: account.accountNumber)
    }

    private func chooseAccount(_ id: UUID?, for item: RoomBroker) {
        requiresAccountChoice.insert(item.rawValue)
        selectedAccounts[item.rawValue] = id
        guard item == .aqua else { return }
        let matches = accounts.filter { $0.id == id && eligible($0, provider: item.rawValue) }
        let saved = matches.count == 1 ? matches.first.flatMap { identityForAqua($0).fingerprint } : nil
        UserDefaults.standard.set(saved, forKey: aquaChoiceKey)
    }

    private func eligible(_ account: BrokerAccountResponse, provider: String) -> Bool {
        // ownerScope hashes the authenticated subject; raw owner IDs hash identically.
        if provider == "aqua" && AquaSelection.historical(account.accountStatus) { return false }
        return BrokerRoomContextPolicy.eligible(owner: APIRefreshKey.ownerScope(accessToken: account.userId),
            expectedOwner: ownerScope, provider: account.broker, expectedProvider: provider,
            active: account.isActive, status: account.accountStatus, participation: account.participationState)
    }
    private func brokerAccounts(_ item: RoomBroker) -> [BrokerAccountResponse] {
        visibleAccounts.filter { item.matches($0.broker) }
    }
    private var visibleAccounts: [BrokerAccountResponse] {
        let unique = WorkspaceAccountPolicy.uniqueIndices(ids: accounts.map { $0.id.uuidString }, verifiedKeys: accounts.map(\.verifiedIdentityKey)).map { accounts[$0] }
        return unique.filter { account in
            if RoomBroker.aqua.matches(account.broker), AquaSelection.historical(account.accountStatus) {
                return false
            }
            return WorkspaceAccountPolicy.visible(active: account.isActive,
                status: account.accountStatus, participation: account.participationState,
                manual: manual(account), connected: !["UNRESOLVED", "UNAVAILABLE"].contains(account.workspaceState ?? "") && (account.brokerConnectionId != nil || account.workspaceState == "BOUND"))
                && (selectedGroup == "All groups" || groups[account.id.uuidString] == selectedGroup)
        }
    }
    private func summary(_ item: RoomBroker) -> String {
        guard loaded else { return "Loading account evidence" }
        let count = brokerAccounts(item).count
        return count == 0 ? "Account evidence unavailable" : "\(count) retained account\(count == 1 ? "" : "s") · status inside"
    }
    private func roomOffset(_ index: Int) -> Int {
        let forward = (index - selected + brokers.count) % brokers.count
        return forward == brokers.count - 1 ? -1 : forward
    }
    private func rotationButton(_ step: Int) -> some View {
        Button { rotate(step) } label: {
            Image(systemName: step < 0 ? "arrow.left" : "arrow.right")
                .frame(width: 44, height: 44).background(.white.opacity(0.07), in: Circle())
                .overlay(Circle().stroke(.white.opacity(0.25)))
        }.accessibilityLabel(step < 0 ? "Previous broker" : "Next broker")
    }
    private func rotate(_ step: Int) {
        appliedInitialHint = true
        #if DEBUG
        print("[BrokerRoomIntent] layer=seat work=none")
        #endif
        animate { selected = (selected + step + brokers.count) % brokers.count }
    }
    private func animate(_ change: () -> Void) {
        withAnimation(reduceMotion ? nil : .timingCurve(0.18, 0.8, 0.16, 1, duration: 0.85), change)
    }
    private func manual(_ account: BrokerAccountResponse) -> Bool {
        account.sourceMode == "manual" || (account.sourceMode == nil && account.lastManualUpdateAt != nil)
    }
    private func observationTime(_ account: BrokerAccountResponse) -> String? {
        manual(account) ? account.lastManualUpdateAt : (account.lastSuccessfulSync ?? account.brokerCurrentState?.snapshotReceivedAt)
    }
    private func fresh(_ account: BrokerAccountResponse) -> Bool {
        !manual(account) && BrokerRoomEvidencePolicy.isFresh(observedAt: observationTime(account), maxAge: account.brokerCurrentState?.snapshotMaxAgeSeconds, providerFresh: account.brokerCurrentState?.snapshotFresh, stale: account.stale)
    }
    private func krakenCapital(_ account: BrokerAccountResponse, positions: [LoggedTradeResponse]) -> some View {
        let balances = positions.filter { $0.activitySubtype == "spotHolding" }
        return VStack(alignment: .leading, spacing: 6) {
            Text("Spot capital · " + accountName(account)).font(.headline)
            Text("Last reported available units by asset. These amounts are not approved spending limits.")
                .font(.caption).foregroundStyle(.secondary)
            ForEach(balances) { item in
                valueRow(item.marketDisplaySymbol, MarketNumberFormat.quantity(item.availableQuantity))
            }
            if balances.isEmpty { Text("Currency balances unavailable").foregroundStyle(.orange) }
            if !fresh(account) || positionReadFailed || balances.contains(where: { $0.brokerFreshness != "fresh" }) {
                Text("Retained evidence · sizing blocked").foregroundStyle(.orange)
            }
            Text("Spot sizing requires this account’s allocation, risk limit, pair fees, entry and exit minimums, and verified stop coverage.")
                .font(.caption)
        }
    }

    private func accountPositions(_ account: BrokerAccountResponse) -> [LoggedTradeResponse] {
        positions.filter { belongs($0, to: account) }
    }
    private func belongs(_ position: LoggedTradeResponse, to account: BrokerAccountResponse) -> Bool {
        // Match normalized provider identity; canonical identity wins over legacy fallback.
        let provider = RoomBroker.allCases.first { $0.matches(account.broker) }
        let positionProvider = RoomBroker.allCases.first { $0.matches(position.providerKey) }
        return BrokerPositionPresentation.belongs(
            positionProvider: positionProvider?.rawValue ?? position.providerKey,
            accountProvider: provider?.rawValue ?? account.broker,
            positionCanonicalID: position.canonicalAccountId,
            accountCanonicalID: account.canonicalAccountId ?? account.id.uuidString,
            positionNativeID: position.brokerAccountId, accountNativeID: account.accountId,
            positionConnectionID: position.connectionId, accountConnectionID: account.brokerConnectionId)
    }
    private func positionRow(_ position: LoggedTradeResponse) -> AnyView {
        let account = accounts.first { belongs(position, to: $0) }
        let label = account.map(accountName)
        return AnyView(VStack(alignment: .leading, spacing: 10) {
            NormalizedPositionCard(position: position, accountLabel: label, showDiagnostics: internalAccess)
            if ManualPositionManagementPolicy.permits(session.capabilityProfile), let account,
               let raw = account.brokerConnectionId, let connection = UUID(uuidString: raw),
               let target = ManualPositionManagementPolicy.nativePositionID(externalID: position.externalPositionId,
                    account: account.id, connection: connection) {
                NavigationLink {
                    ManualPositionManagementView(account: account, connection: connection, accessToken: accessToken, initialPositionID: target)
                        .id("position|\(session.sessionGeneration)|\(account.id)|\(connection)|\(target)")
                } label: { Label("Manage \(position.marketDisplaySymbol) · \(target)", systemImage: "slider.horizontal.3") }
                .buttonStyle(.borderedProminent)
            }
            NavigationLink("Inspect / Analyze") {
                NormalizedPositionDetails(position: position, accessToken: accessToken, accountLabel: label, account: account)
            }.buttonStyle(.bordered)
        })
    }
    private var universal: some View {
        List {
            Section {
                Label("Your trading operation", systemImage: "globe").font(.headline)
                Text(loaded && error == nil ? "\(accounts.filter(\.isActive).count) active account records" : "Account count unavailable")
                Text(positionsLoaded ? "\(positions.count) retained open position rows" : "Position count unavailable")
                Text("Last successful account read: \(lastRead?.formatted(date: .abbreviated, time: .standard) ?? "Unavailable")")
                Text("Total equity / exposure: unavailable. Mixed currencies, coverage and timestamps are not summed.")
                if let error { Text(error).foregroundStyle(.orange) }
                if positionReadFailed { Text("Latest position read failed. Retained rows are not current confirmation.").foregroundStyle(.orange) }
                Button("Refresh retained truth", systemImage: "arrow.clockwise") { Task { await load(force: true) } }.disabled(loading)
            }
            Section { accountFilters }
            Section("Accounts") {
                ForEach(visibleAccounts) { account in
                    NavigationLink {
                        ScrollView { accountDetails(account).padding() }
                            .background(Color(red: 0.035, green: 0.045, blue: 0.075)).foregroundStyle(.white)
                            .navigationTitle(accountName(account))
                    } label: {
                        VStack(alignment: .leading, spacing: 4) {
                            Label(accountName(account), systemImage: manual(account) ? "pencil.line" : "building.columns")
                            Text("\(account.broker) · \(manual(account) ? "Manual · no live sync" : account.isRobinhoodCrypto ? "Crypto · check account evidence" : account.connectionStatus ?? "Connection unavailable")").font(.caption)
                            Text("Observed \(readable(observationTime(account)))").font(.caption).foregroundStyle(.secondary)
                        }
                    }
                }
            }
            Section("Positions across accounts") {
                if positions.isEmpty { Text(positionsLoaded ? "No retained open rows. Collection completeness is not established by this count." : "Position evidence unavailable.") }
                ForEach(positions) { position in positionRow(position) }
            }
            Section("Coverage") {
                Text("Robinhood is Crypto scope only. Equity/options holdings and whole-portfolio value are not covered.")
                Text("Past transactions remain in trading history.")
            }
        }
        .navigationTitle("Universal")
        .toolbar { ToolbarItem(placement: AppToolbar.trailing) { Button("Done") { showingUniversal = false } } }
    }

    @MainActor private func refreshSelectedAccount() async {
        guard expanded, roomVisible, scenePhase == .active, !Task.isCancelled, error == nil, loaded,
              let id = selectedAccounts[broker.rawValue],
              let account = accounts.first(where: { $0.id == id }) else { return }
        await syncAccount(account, provider: broker.rawValue, automatic: true)
    }

    @MainActor private func syncAccount(_ account: BrokerAccountResponse, provider: String, automatic: Bool = false) async {
        guard syncingAccountID == nil, permitted, eligible(account, provider: provider),
              selectedAccounts[provider] == account.id,
              let connectionID = account.brokerConnectionId else { return }
        let coordinator = AppRefreshCoordinator.shared
        // A shared owner/account admission gate covers navigation and explicit taps.
        // Explicit taps still respect the cooldown; no provider limit is increased.
        let scopeKey = "\(connectionID):\(account.id)"
        let interval: TimeInterval = provider == "robinhood" ? 60 : (provider == "ibkr" ? 42 : 90)
        guard coordinator.beginProviderRefresh(provider: provider, connectionID: scopeKey,
            accessToken: accessToken, maximumAge: interval, failureCooldown: 120,
            owner: "BrokerRoom", reason: automatic ? "selected-account" : "owner-sync",
            scope: .provider(provider), force: false) else {
            if !automatic { syncMessages[account.id] = coordinator.providerRefreshStatus(provider: provider, connectionID: scopeKey, accessToken: accessToken, maximumAge: interval) }
            return
        }
        let generation = session.sessionGeneration
        syncingAccountID = account.id
        var success = false
        var receipt: Date?
        defer {
            syncingAccountID = nil
            if session.isCurrentSession(generation), broker == .aqua,
               let current = selectedAccounts["aqua"], current != account.id {
                Task { await refreshSelectedAccount() }
            }
            coordinator.finishProviderRefresh(provider: provider, connectionID: scopeKey, accessToken: accessToken,
                success: success, owner: "BrokerRoom", reason: "account-sync")
        }
        syncMessages[account.id] = "Reading selected account…"
        do {
            switch provider {
            case "aqua":
                let read = try await APIService.shared.readAquaRoom(account, accessToken: accessToken, generation: generation, explicitSync: !automatic)
                guard !Task.isCancelled, session.isCurrentSession(generation), permitted, selectedAccounts[provider] == account.id,
                      accounts.contains(where: { $0.id == account.id && $0.brokerConnectionId == connectionID &&
                          $0.accountNumber == read.account_id && eligible($0, provider: provider) }) else { return }
                aquaReads = aquaReads.filter { $0.value.received.map { Date().timeIntervalSince($0) < 120 } == true }
                if aquaReads.count >= 8 { aquaReads.removeAll(keepingCapacity: true) }
                aquaReads[account.id] = read
                if automatic {
                    syncMessages[account.id] = "Live read only. Use Sync to save this observation across devices."
                    success = true
                    return
                }
                receipt = read.received
            case "kraken":
                let result = try await APIService.shared.syncKrakenConnection(connectionId: connectionID, accessToken: accessToken)
                guard result.success, let binding = result.connection, binding.isActive,
                      let id = UUID(uuidString: connectionID), UUID(uuidString: binding.connectionId) == id,
                      let truth = result.brokerTruth, truth.complete, truth.source == "broker_confirmed",
                      let stamp = AquaCapacityDisplay.instant(truth.observed_at) else { throw URLError(.badServerResponse) }
                receipt = stamp
            case "robinhood":
                let start = ContinuousClock.now
                let truth = try await APIService.shared.robinhoodTruth(account, token: accessToken,
                    generation: generation, refresh: true)
                guard !Task.isCancelled, session.isCurrentSession(generation), permitted,
                      selectedAccounts[provider] == account.id,
                      accounts.contains(where: { $0.id == account.id && $0.brokerConnectionId == connectionID }) else { return }
                robinhoodRefresh = truth
                robinhoodFailure[account.id] = nil
                success = true
                let elapsed = start.duration(to: .now).components
                let ms = elapsed.seconds * 1000 + elapsed.attoseconds / 1_000_000_000_000_000
                syncMessages[account.id] = "Authenticated refresh returned in \(ms) ms."
                coordinator.invalidateLedgerTruth()
                await load(force: true)
                return
            case "ibkr": break // Existing external uploader owns provider ingestion.
            default: return
            }
            guard !Task.isCancelled, session.isCurrentSession(generation), permitted,
                  selectedAccounts[provider] == account.id,
                  accounts.contains(where: { $0.id == account.id && $0.brokerConnectionId == connectionID }) else { return }
            coordinator.invalidateLedgerTruth()
            await load(force: true)
            guard !Task.isCancelled, session.isCurrentSession(generation), selectedAccounts[provider] == account.id else { return }
            guard permitted, error == nil, let saved = accounts.first(where: { $0.id == account.id }),
                  eligible(saved, provider: provider), saved.brokerConnectionId == connectionID else {
                syncMessages[account.id] = "Could not confirm the saved account. Refresh the account list."
                return
            }
            if provider == "aqua" || provider == "kraken" {
                guard saved.accountNumber == account.accountNumber, saved.currency == account.currency,
                      BrokerReadback.matches(expected: receipt,
                        persisted: AquaCapacityDisplay.instant(saved.brokerCurrentState?.snapshotReceivedAt),
                        fresh: fresh(saved), connection: connectionID, returnedConnection: saved.brokerConnectionId) else {
                    syncMessages[account.id] = "The saved observation differs from the broker response. Refresh the account list."
                    return
                }
            }
            success = true
            syncMessages[account.id] = provider == "ibkr" ? "Latest uploaded evidence retrieved. Check its source timestamp." : "Account synchronized. Check the source timestamp; this is not a streaming quote."
        } catch {
            guard !Task.isCancelled, session.isCurrentSession(generation), selectedAccounts[provider] == account.id else { return }
            if provider == "robinhood" {
                // A cooldown may follow a successful read on another device.
                // Recheck saved truth once, without retrying the provider POST.
                if (error as NSError).domain == "APIService", (error as NSError).code == 429,
                   let saved = try? await APIService.shared.robinhoodTruth(account, token: accessToken,
                       generation: generation, refresh: false),
                   !Task.isCancelled, session.isCurrentSession(generation), permitted,
                   selectedAccounts[provider] == account.id,
                   account.robinhoodItem(saved)?.current(saved.connection, now: Date()) == true {
                    robinhoodRefresh = saved
                    robinhoodFailure[account.id] = nil
                    syncMessages[account.id] = "Read cooldown active. Showing a verified saved observation."
                    return
                }
                robinhoodFailure[account.id] = RHReadFailure.message(error)
                syncMessages[account.id] = nil
                return
            }
            syncMessages[account.id] = "Account refresh unavailable. " + ((error as NSError).domain == "APIService" ? error.localizedDescription : "Connection interrupted; retained data preserved.")
        }
    }

    @MainActor private func load(force: Bool = false) async {
        guard permitted, !Task.isCancelled, force || !loading else { return }
        if !force, let lastRead, Date().timeIntervalSince(lastRead) < 30 { return }
        if accounts.isEmpty, let cached = AppRefreshCoordinator.shared.cachedBrokerAccounts(accessToken: accessToken, includeInactive: false) {
            accounts = cached; loaded = true
        }
        let request = UUID()
        rosterRequest = request
        defer { if rosterRequest == request { rosterRequest = nil } }
        let generation = session.sessionGeneration
        // Existing customer GET paths only. No provider synchronization or polling loop.
        do {
            let result = try await AppRefreshCoordinator.shared.brokerAccounts(accessToken: accessToken, force: force, includeInactive: false)
            guard rosterRequest == request, session.isCurrentSession(generation), permitted, !Task.isCancelled else { return }
            accounts = result; loaded = true; error = nil; lastRead = Date()
            let hasExplicitAquaRoute = !appliedInitialHint && initialAccountID != nil &&
                initialProvider.map { BrokerRoomContextPolicy.provider($0) == "aqua" } == true
            if !appliedInitialHint {
                appliedInitialHint = true
                if let provider = initialProvider, let id = initialAccountID,
                   let item = brokers.first(where: { BrokerRoomContextPolicy.provider($0.rawValue) == BrokerRoomContextPolicy.provider(provider) }) {
                    requiresAccountChoice.insert(item.rawValue)
                    if let account = accounts.first(where: { $0.id == id }), eligible(account, provider: item.rawValue) {
                        chooseAccount(id, for: item)
                        selected = brokers.firstIndex(of: item) ?? selected
                    }
                }
            }
            for item in brokers {
                if item == .aqua {
                    let roster = accounts.filter {
                        eligible($0, provider: item.rawValue) && !manual($0) &&
                        !["UNRESOLVED", "UNAVAILABLE"].contains($0.workspaceState ?? "")
                    }.map { identityForAqua($0) }
                    let preference = UserDefaults.standard.string(forKey: aquaChoiceKey)
                    let restored = AquaSelection.resolve(preference, in: roster)
                    let prior = selectedAccounts[item.rawValue]
                    let conflict = (hasExplicitAquaRoute && restored != initialAccountID)
                        || (prior != nil && prior != restored)
                    if conflict && restored != nil {
                        UserDefaults.standard.removeObject(forKey: aquaChoiceKey)
                    }
                    selectedAccounts[item.rawValue] = conflict ? nil : restored
                    continue
                }
                let prior = selectedAccounts[item.rawValue]
                let available = brokerAccounts(item).filter { eligible($0, provider: item.rawValue) }.map(\.id)
                if prior != nil { requiresAccountChoice.insert(item.rawValue) }
                selectedAccounts[item.rawValue] = BrokerRoomContextPolicy.selection(prior, available: available,
                    requiresChoice: item == .aqua || requiresAccountChoice.contains(item.rawValue))
            }
        } catch is CancellationError { return } catch {
            guard rosterRequest == request, session.isCurrentSession(generation), permitted, !Task.isCancelled else { return }
            self.error = "Account read failed. Retained evidence may be stale; connections are unchanged."
            loaded = true
        }
        do {
            let result = try await AppRefreshCoordinator.shared.openTrades(accessToken: accessToken, force: force)
            guard rosterRequest == request, session.isCurrentSession(generation), permitted, !Task.isCancelled else { return }
            positions = result; positionReadFailed = false; positionsLoaded = true
        } catch is CancellationError { return } catch {
            guard rosterRequest == request, session.isCurrentSession(generation), permitted, !Task.isCancelled else { return }
            positionReadFailed = true
        }
    }

}

private enum RoomBroker: String, CaseIterable {
    case kraken, aqua, ibkr, robinhood
    var title: String { switch self { case .kraken: "Kraken"; case .aqua: "Aqua / MatchTrader"; case .ibkr: "IBKR"; case .robinhood: "Robinhood Crypto" } }
    var glyph: String { switch self { case .kraken: "K"; case .aqua: "A"; case .ibkr: "I"; case .robinhood: "R" } }
    var scope: String { switch self { case .kraken: "Digital assets"; case .aqua: "Account-specific trading"; case .ibkr: "Brokerage"; case .robinhood: "Crypto scope only" } }
    var headline: String { switch self { case .kraken: "The current\nin motion."; case .aqua: "Find your\nflow."; case .ibkr: "Room to\ndecide."; case .robinhood: "Crypto in\nview." } }
    var accent: Color { switch self { case .kraken: Color(red: 0.73, green: 0.67, blue: 1); case .aqua: Color(red: 0.55, green: 0.97, blue: 0.92); case .ibkr: Color(red: 1, green: 0.67, blue: 0.64); case .robinhood: Color(red: 0.7, green: 0.94, blue: 0.57) } }
    func matches(_ raw: String) -> Bool {
        let value = raw.lowercased()
        switch self {
        case .aqua: return value.contains("aqua") || value.contains("match")
        case .ibkr: return value.contains("ibkr") || value.contains("interactive")
        default: return value.contains(rawValue)
        }
    }
}

private struct BrokerRoomOrb: View {
    let glyph: String
    let accent: Color
    var body: some View {
        ZStack {
            Circle().fill(RadialGradient(colors: [accent.opacity(0.23), .clear], center: .center, startRadius: 0, endRadius: 85))
            Circle().stroke(accent.opacity(0.5))
            Ellipse().stroke(accent.opacity(0.3)).frame(width: 65, height: 155).rotationEffect(.degrees(-23))
            Ellipse().stroke(accent.opacity(0.3)).frame(width: 175, height: 60).rotationEffect(.degrees(-30))
            Text(glyph).font(.system(size: 66, weight: .medium, design: .rounded)).foregroundStyle(accent)
        }.frame(width: 140, height: 140).shadow(color: accent.opacity(0.25), radius: 25)
            .frame(maxWidth: .infinity)
    }
}

private struct BrokerRoomEnvironment: View {
    let accent: Color
    var body: some View {
        GeometryReader { geometry in
            ZStack {
                Color(red: 0.025, green: 0.035, blue: 0.065)
                RadialGradient(colors: [accent.opacity(0.38), accent.opacity(0.12), .clear], center: UnitPoint(x: 0.5, y: 0.35), startRadius: 0, endRadius: geometry.size.height * 0.65)
                UnevenRoundedRectangle(topLeadingRadius: geometry.size.width / 2, bottomLeadingRadius: 20, bottomTrailingRadius: 20, topTrailingRadius: geometry.size.width / 2)
                    .stroke(accent.opacity(0.2)).padding(.horizontal, 16).padding(.vertical, 25)
                UnevenRoundedRectangle(topLeadingRadius: geometry.size.width / 2, bottomLeadingRadius: 20, bottomTrailingRadius: 20, topTrailingRadius: geometry.size.width / 2)
                    .stroke(accent.opacity(0.1)).padding(.horizontal, 35).padding(.vertical, 45)
                Canvas { context, size in
                    var floor = Path()
                    let horizon = size.height * 0.77
                    for i in -5...5 {
                        floor.move(to: CGPoint(x: size.width / 2 + CGFloat(i) * 25, y: horizon))
                        floor.addLine(to: CGPoint(x: size.width / 2 + CGFloat(i) * 140, y: size.height))
                    }
                    for fraction in [0.0, 0.1, 0.25, 0.48, 0.75, 1.0] {
                        let y = horizon + (size.height - horizon) * fraction
                        floor.move(to: CGPoint(x: 0, y: y)); floor.addLine(to: CGPoint(x: size.width, y: y))
                    }
                    context.stroke(floor, with: .color(accent.opacity(0.1)), lineWidth: 0.5)
                }
            }.ignoresSafeArea()
        }.allowsHitTesting(false)
    }
}

/// A concrete SwiftUI evaluation boundary: destinations are constructed when
/// SwiftUI evaluates this body, after the parent room construction has returned.
/// Keeps account selection from exhausting the physical device's Debug stack.
private struct BrokerRoomContent: View {
    let content: () -> AnyView
    var body: some View { content() }
}

struct AquaCapacityPanel: View {
    let account: BrokerAccountResponse
    let read: AquaRoomRead?

    @ViewBuilder
    private func brokerItems(_ title: String, _ items: [AquaRoomRead.Item]) -> some View {
        row(title, String(items.count))
        ForEach(items.indices, id: \.self) { index in
            let item = items[index]
            let description = [item.symbol, item.side, item.type].compactMap { $0 }.joined(separator: " · ")
            VStack(alignment: .leading, spacing: 3) {
                Text(description.isEmpty ? "Instrument unverified" : description).font(.callout.bold())
                if let size = item.volume { row("Volume", String(size)) }
                row("Stop price", item.slPrice.flatMap { $0 > 0 ? String($0) : nil } ?? "Unconfirmed")
                row("Take profit", item.tpPrice.flatMap { $0 > 0 ? String($0) : nil } ?? "Unconfirmed")
            }
        }
    }

    private func money(_ amount: Double?) -> String {
        guard let amount, amount.isFinite, let currency = account.currency, !currency.isEmpty else { return "Unavailable" }
        return MarketNumberFormat.currency(amount, code: currency)
    }

    private func row(_ label: String, _ value: String) -> some View {
        LabeledContent(label) { Text(value).monospacedDigit().multilineTextAlignment(.trailing) }
            .font(.callout)
    }

    @ViewBuilder
    private func allowance(_ title: String, left: String?, limit: String?) -> some View {
        let value = left.flatMap(Double.init)
        let ratio = AquaCapacityDisplay.fraction(value, limit.flatMap(Double.init))
        let tint: Color = (value ?? 1) <= 0 ? .red : ratio.map { $0 <= 0.2 ? .orange : .green } ?? .secondary
        VStack(alignment: .leading, spacing: 5) {
            row(title, money(value))
            if let ratio {
                let used = max(0, 1 - ratio)
                ProgressView(value: min(1, used)).tint(tint)
                    .accessibilityLabel(title.replacingOccurrences(of: "remaining", with: "used"))
                Text(used.formatted(.percent.precision(.fractionLength(1))) + " utilized").font(.caption.bold())
                Text(ratio.formatted(.percent.precision(.fractionLength(1))) + " of allowance remaining")
                    .font(.caption).foregroundStyle(tint)
            } else if let value, value <= 0 {
                Text("Loss floor reached").foregroundStyle(.red)
            }
        }
    }

    @ViewBuilder
    private func limits(_ cap: AquaCapacityDisplay, now: Date) -> some View {
        row("Drawdown model", cap.rule == "STATIC" ? "Static" : "Trailing")
        if let initial = cap.initial_balance.flatMap(Double.init) { row("Initial balance", money(initial)) }
        if cap.daily_exempt == true {
            row("Daily limit", "Not applicable")
        } else {
            if let reference = cap.daily_reference.flatMap(Double.init) { row("Daily reference", money(reference)) }
            allowance("Daily drawdown remaining", left: cap.daily_left, limit: cap.daily_allowance)
            if let reset = AquaCapacityDisplay.instant(cap.reset_at), reset > now {
                row("Daily reset", reset.formatted(date: .abbreviated, time: .shortened) + " " + (TimeZone.current.abbreviation(for: reset) ?? TimeZone.current.identifier))
                LabeledContent("Resets in") { Text(timerInterval: now...reset, countsDown: true).monospacedDigit() }
            }
        }
        if let floor = AquaCapacityDisplay.amount(cap.total_floor) { row("Maximum loss floor", money(floor)) }
        if let floor = AquaCapacityDisplay.amount(cap.daily_floor) { row("Daily loss floor", money(floor)) }
        if let nearest = AquaCapacityDisplay.amount(cap.nearest_floor_distance) { row("Nearest loss limit", money(nearest)) }
        allowance("Maximum drawdown remaining", left: cap.total_left, limit: cap.total_allowance)
        if let target = cap.target_balance.flatMap(Double.init), target.isFinite {
            row("Target balance", money(target))
            if let left = AquaCapacityDisplay.amount(cap.balance_to_target) { row("Target minus balance", money(left)) }
            if let start = AquaCapacityDisplay.amount(cap.initial_balance), let balance = AquaCapacityDisplay.amount(cap.balance),
               let fraction = AquaCapacityDisplay.fraction(balance-start, target-start) {
                row("Profit target progress", fraction.formatted(.percent.precision(.fractionLength(1))))
                row("Profit toward target", money(balance-start) + " / " + money(target-start))
                ProgressView(value: max(0, min(1, fraction))).tint(AppTheme.gold)
                    .accessibilityLabel("Balance progress toward target")
            } else {
                row("Profit target progress", "Unverified baseline")
            }
        } else {
            row("Profit target", "No verified target")
        }
        Text("Open and pending risk can reduce these buffers. Review exposure before adding risk.")
            .font(.caption).foregroundStyle(.secondary)
    }

    var body: some View {
        let evidence = account.brokerCurrentState
        let received = AquaCapacityDisplay.instant(evidence?.snapshotReceivedAt)
        let cutoff = received?.addingTimeInterval(min(120, evidence?.snapshotMaxAgeSeconds ?? 0))
        let deadlines = [read?.received?.addingTimeInterval(120), AquaCapacityDisplay.instant(read?.account_capacity?.expires_at), AquaCapacityDisplay.instant(read?.account_capacity?.reset_at), cutoff, AquaCapacityDisplay.instant(evidence?.accountCapacity?.expires_at),
                         AquaCapacityDisplay.instant(evidence?.accountCapacity?.reset_at),
                         received?.addingTimeInterval(20)].compactMap { $0 }.filter { $0 > Date() }.sorted()
        TimelineView(.explicit([Date()] + deadlines)) { tick in
            let now = max(tick.date, Date())
            let snapshot = account.brokerCurrentState
            let direct = read.flatMap { result -> AquaRoomRead? in
                guard account.isActive, account.accountStatus == "active", account.connectionStatus == "connected",
                      account.sourceMode == "broker_confirmed", account.connectionMode == "official_trader_api",
                      account.canonicalAccountId.flatMap(UUID.init(uuidString:)) == account.id,
                      (account.participationState ?? "active") == "active",
                      result.matches(account.id, connection: account.brokerConnectionId.flatMap(UUID.init(uuidString:)),
                        native: account.accountNumber, code: account.currency, now: now),
                      (result.received ?? .distantPast) >= (received ?? .distantPast) else { return nil }
                return result
            }
            let cap = snapshot?.accountCapacity.flatMap { value in
                value.current(snapshot: snapshot?.snapshotReceivedAt, currency: account.currency, now: now) ? value : nil
            }
            let live = account.canonicalAccountId.flatMap(UUID.init(uuidString:)) == account.id &&
                !account.accountId.isEmpty && account.sourceMode == "broker_confirmed" &&
                account.brokerConnectionId.flatMap(UUID.init(uuidString:)) != nil &&
                now < (cutoff ?? .distantPast) && account.isActive && account.connectionStatus == "connected" &&
                account.accountStatus == "active" && account.connectionMode == "official_trader_api" &&
                BrokerRoomEvidencePolicy.isFresh(observedAt: snapshot?.snapshotReceivedAt,
                    maxAge: snapshot?.snapshotMaxAgeSeconds, providerFresh: snapshot?.snapshotFresh,
                    stale: account.stale, now: now)
            VStack(alignment: .leading, spacing: 9) {
                Label("AquaFunded · Account capacity", systemImage: "shield").font(.headline).foregroundStyle(AppTheme.gold)
                row("Account", account.accountNumber.flatMap { $0.isEmpty ? nil : "•••• " + String($0.suffix(4)) } ?? account.preferredDisplayName)
                row("Status", account.accountStatus?.capitalized ?? "Unknown")
                row("Connection", account.connectionStatus?.capitalized ?? "Unverified")
                if let model = account.propModel, !model.isEmpty { row("Recorded program", model) }
                if let stamp = [read?.received, received].compactMap({ $0 }).max() {
                    row("Last broker read", stamp.formatted(date: .abbreviated, time: .standard))
                }
                if let direct {
                    Label("Read-only broker snapshot", systemImage: "checkmark.seal").foregroundStyle(AppTheme.gold)
                    row("Balance", money(direct.balance))
                    row("Equity", money(direct.equity))
                    brokerItems("Open positions", direct.positions)
                    brokerItems("Pending orders", direct.pending_orders)
                    Text("Reported stop prices alone cannot confirm protection.").font(.caption)
                } else if live {
                    Label("Broker-confirmed snapshot", systemImage: "checkmark.seal").font(.caption.bold()).foregroundStyle(AppTheme.gold)
                    row("Balance", money(AquaCapacityDisplay.amount(cap?.balance) ?? account.balance))
                    row("Equity", money(AquaCapacityDisplay.amount(cap?.equity) ?? account.equity))
                    if snapshot?.membershipComplete == true, let count = snapshot?.currentHoldingCount, count >= 0 {
                        row("Open positions", String(count))
                        if let stops = snapshot?.positionsWithStopPrice, (0...count).contains(stops), count > 0 {
                            row("Stop price observed", "\(stops) of \(count)")
                            Text("A recorded stop price alone cannot confirm protection.").font(.caption)
                        }
                    } else { row("Open positions", "Unverified") }
                    if snapshot?.pendingOrdersComplete == true, let count = snapshot?.pendingOrdersCount, count >= 0 {
                        row("Pending orders", String(count))
                    } else { row("Pending orders", "Unverified") }
                    if let pnl = account.unrealizedPnl { row("Floating P/L", money(pnl)) }
                    if let available = account.availableFunds { row("Available funds", money(available)) }
                    if let cash = account.cashBalance { row("Cash", money(cash)) }
                    if let buyingPower = account.buyingPower { row("Buying power", money(buyingPower)) }
                } else {
                    Label("Current balance and equity unavailable", systemImage: "clock").foregroundStyle(.orange)
                        .font(.callout)
                }
                Divider()
                if let direct, let fresh = direct.account_capacity,
                   fresh.current(snapshot: direct.observed_at, currency: direct.currency, now: now) {
                    limits(fresh, now: now)
                } else if live, let cap, direct == nil || direct?.received == received {
                    limits(cap, now: now)
                } else {
                    if let starting = account.startingBalance, starting.isFinite, starting > 0 {
                        row("Starting balance (account record)", money(starting))
                    }
                    row("Daily drawdown remaining", "Unverified")
                    row("Maximum drawdown remaining", "Unverified")
                    row("Profit target progress", "Unverified")
                    row("Rules and reset", "Unverified")
                    Text("This account has no current verified limit schedule.")
                        .font(.caption).foregroundStyle(.orange)
                }
            }
            .padding(14).background(Color.black, in: RoundedRectangle(cornerRadius: 14))
            .overlay(RoundedRectangle(cornerRadius: 14).stroke(AppTheme.gold.opacity(0.55)))
            .foregroundStyle(.white)
        }
    }
}

#if os(macOS)
private struct BrokerRoomReturn: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        HStack {
            Button { dismiss() } label: {
                Label("Broker Room", systemImage: "chevron.left")
            }
            .buttonStyle(.borderedProminent)
            .tint(.yellow).foregroundStyle(.black)
            .keyboardShortcut(.cancelAction)
            .accessibilityIdentifier("broker.management.back")
            Spacer()
        }
        .padding(10)
        .background(Color.black)
    }
}
#endif
