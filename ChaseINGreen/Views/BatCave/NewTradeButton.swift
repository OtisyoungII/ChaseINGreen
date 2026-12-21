import SwiftUI
import CryptoKit
import Security

/// Navigation into the existing official order ticket, never an execution action.
struct NewTradeButton: View {
    let accessToken: String
    var accountID: UUID? = nil
    var symbol: String? = nil
    var discoveryRow: MarketScan.Row? = nil
    var discoveryAccount: BrokerAccountResponse? = nil
    @ObservedObject private var session = AuthSessionCoordinator.shared
    @State private var showing = false
    var body: some View {
        if ManualPositionManagementPolicy.permits(session.capabilityProfile) {
            Button { showing = true } label: { Label("New Trade", systemImage: "plus.circle.fill") }
                .buttonStyle(.borderedProminent).accessibilityIdentifier("new-trade")
                .sheet(isPresented: $showing) {
                    ExistingManualTicketRoute(accessToken: accessToken, initialAccountID: accountID, initialSymbol: symbol, discoveryRow: discoveryRow, discoveryAccount: discoveryAccount)
                        .id(session.sessionGeneration)
                        .presentationDetents([.medium, .large])
                        .presentationDragIndicator(.visible)
                }
        }
    }
}

/// Resolves missing context inside the ticket route; no default account or symbol substitution.
private struct ExistingManualTicketRoute: View {
    let accessToken: String
    let initialAccountID: UUID?
    let initialSymbol: String?
    let discoveryRow: MarketScan.Row?
    let discoveryAccount: BrokerAccountResponse?
    @Environment(\.scenePhase) private var scene
    @State private var reload = UUID()
    @State private var holdings: [IBKRStockReview.Holding]?
    @State private var verifiedReview: IBKRStockReview?
    @State private var snapshot: IBKRStockReview.Snapshot?
    private var stock: MarketScan.Row? {
        guard let row = discoveryRow, row.instrument.assetClass == "STOCK",
              row.instrument.currency == "USD", row.instrument.symbol == initialSymbol,
              !row.instrument.canonicalId.isEmpty else { return nil }
        return row
    }
    private var review: IBKRStockReview? {
        guard let account, account.isIBKRBridgeAccount, let stock,
              let connection = account.brokerConnectionId.flatMap(UUID.init(uuidString:)) else { return nil }
        let i = stock.instrument
        return IBKRStockReview(owner: account.userId, account: account.id, connection: connection,
            native: account.accountId, instrument: i.canonicalId, symbol: i.symbol, venue: i.venue,
            provider: i.provider, observation: stock.observation.observedAt, delivery: stock.observation.delivery,
            currency: i.currency, contractIdentity: i.contractIdentity)
    }
    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var session = AuthSessionCoordinator.shared
    @State private var accounts: [BrokerAccountResponse] = []
    @State private var accountID: UUID?
    @State private var instruments: [MatchTraderInstrument] = []
    @State private var selectedSymbol: String?
    @State private var opened = false
    @State private var initialized = false
    @State private var loadedInstrumentAccountID: UUID?
    @State private var busy = false
    @State private var message: String?
    private var account: BrokerAccountResponse? { accounts.first { $0.id == accountID } }
    private var instrument: MatchTraderInstrument? {
        guard let account, account.connectionMode == "official_trader_api", !account.isIBKRProvider, loadedInstrumentAccountID == account.id, let selectedSymbol,
              TicketCatalogPolicy.permits(request: initialSymbol, selected: selectedSymbol,
                                          catalog: instruments.map(\.symbol)) else { return nil }
        return instruments.first { $0.symbol == selectedSymbol }
    }
    var body: some View {
        Group {
            if !ManualPositionManagementPolicy.permits(session.capabilityProfile) {
                ContentUnavailableView("Manual trading access required", systemImage: "lock")
            } else if opened, let account, let instrument,
                      let connection = account.brokerConnectionId.flatMap(UUID.init(uuidString:)) {
                AquaMarketEntrySheet(accountId: account.accountId, accountTitle: account.displayName ?? account.accountId,
                    instrument: instrument, balanceHealth: nil, analysisPositionSize: nil,
                    accessToken: accessToken, onComplete: {},
                    officialScope: OfficialManualTicketScope(accountID: account.id, connectionID: connection))
                    .id("\(session.sessionGeneration)|\(account.id)|\(connection)|\(instrument.symbol)")
            } else {
                NavigationStack {
                    Form {
                        Section("New Trade · account and instrument") {
                            Picker("Account", selection: $accountID) {
                                Text("Choose account").tag(UUID?.none)
                                ForEach(accounts) { a in Text(a.isIBKRProvider ? a.ticketAccountLabel : "\(a.displayName ?? "Aqua") · \(a.accountId)").tag(Optional(a.id)) }
                            }
                            if let initialSymbol {
                                LabeledContent("Requested instrument", value: initialSymbol)
                                if account == nil {
                                    Text("Choose an account to check this exact symbol.").font(.caption)
                                } else if instrument != nil {
                                    Label("Matched in this account’s catalog", systemImage: "checkmark.circle")
                                }
                            } else {
                                Picker("Instrument", selection: $selectedSymbol) {
                                    Text("Choose instrument").tag(String?.none)
                                    ForEach(instruments) { i in Text(i.displayName ?? i.symbol).tag(Optional(i.symbol)) }
                                }.disabled(account == nil || busy)
                            }
                            if busy { ProgressView(review == nil ? "Reading account instruments…" : "Verifying IBKR account…") }
                            if let message { Text(message).foregroundStyle(.orange) }
                            if let review {
                                ibkrDetails(review)
                            } else {
                                Button("Open order ticket") { opened = true }
                                    .buttonStyle(.borderedProminent).disabled(account == nil || instrument == nil || busy)
                                Text("Selection does not grant trading permission or submit an order.").font(.caption)
                            }
                        }
                    }.navigationTitle("New Trade").appInlineNavigationTitle()
                        .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Close") { dismiss() } } }
                }
            }
        }
        .task(id: session.sessionGeneration) {
            guard !initialized, ManualPositionManagementPolicy.permits(session.capabilityProfile) else { return }
            initialized = true
            let generation = session.sessionGeneration
            do {
                let roster = try await AppRefreshCoordinator.shared.brokerAccounts(accessToken: accessToken, force: discoveryRow != nil, includeInactive: true)
                guard !Task.isCancelled, session.isCurrentSession(generation) else { return }
                accounts = roster.filter { item in
                    guard item.brokerConnectionId.flatMap(UUID.init(uuidString:)) != nil,
                          roster.filter({ $0.id == item.id }).count == 1 else { return false }
                    if let initialAccountID, item.id == initialAccountID, discoveryRow != nil {
                        guard let prior = discoveryAccount, prior.id == item.id,
                              prior.userId == item.userId, prior.accountId == item.accountId,
                              prior.broker == item.broker, prior.brokerConnectionId == item.brokerConnectionId
                        else { return false }
                    }
                    if item.isIBKRProvider { return stock != nil && item.isIBKRBridgeAccount }
                    return item.isEligibleManualOrBrokerAccount && item.connectionMode == "official_trader_api"
                }
                if let initialAccountID {
                    if accounts.contains(where: { $0.id == initialAccountID }) { accountID = initialAccountID }
                    else { message = "The original account could not be verified. No account was substituted." }
                }
                if accounts.isEmpty { message = "No eligible connected account for this instrument." }
            } catch { message = "Account list unavailable. Close and retry; no order was submitted." }
        }
        .task(id: accountID) {
            // SwiftUI may restart a task after a temporary presentation interruption.
            // Do not replace an already resolved ticket for the same account.
            if loadedInstrumentAccountID == accountID, !instruments.isEmpty { return }
            opened = false; instruments = []; selectedSymbol = nil; loadedInstrumentAccountID = nil; busy = false
            snapshot = nil
            verifiedReview = nil
            guard let account, let connection = account.brokerConnectionId else { return }
            let id = account.id, generation = session.sessionGeneration
            busy = true; message = nil
            defer { if accountID == id { busy = false } }
            do {
                if account.isIBKRProvider { return }
                let result = try await APIService.shared.fetchMatchTraderInstruments(accountId: account.accountId,
                    accessToken: accessToken, forceRefresh: false, canonicalAccountID: id, connectionID: connection)
                guard !Task.isCancelled, accountID == id, session.isCurrentSession(generation) else { return }
                guard result.success == true, result.accountId == account.accountId,
                      result.canonicalAccountID == id, let expectedConnection = UUID(uuidString: connection),
                      result.connectionID == expectedConnection else {
                    message = "The catalog could not be verified for this account."
                    return
                }
                instruments = result.instruments ?? []
                loadedInstrumentAccountID = id
                if instruments.isEmpty {
                    message = "This account’s instrument catalog is unavailable."
                } else if let initialSymbol {
                    guard TicketCatalogPolicy.permits(request: initialSymbol, selected: initialSymbol,
                                                      catalog: instruments.map(\.symbol)) else {
                        message = "No unique match for \(initialSymbol) in this account. Choose another account or return to Discover."
                        return
                    }
                    selectedSymbol = initialSymbol
                    opened = initialAccountID == id
                }
            } catch {
                guard !Task.isCancelled, accountID == id else { return }
                if account.isIBKRProvider { message = "IBKR account evidence unavailable."; return }
                message = "\(AquaCatalogIssue.reason(error)) No account or instrument was substituted."
            }
        }
        .task(id: "\(accountID?.uuidString ?? "")-\(reload)-\(scene)") {
            guard scene == .active, let request = review else { return }
            let generation = session.sessionGeneration
            while !Task.isCancelled && session.isCurrentSession(generation) {
                do {
                    let decoder = JSONDecoder()
                    decoder.keyDecodingStrategy = .convertFromSnakeCase
                    let suffix = "?connection_id=" + request.connection.uuidString
                    let data = try await APIService.shared.sendRequest(path: "/ibkr/accounts" + suffix,
                        method: "GET", accessToken: accessToken, label: "ibkrStockReview",
                        expectedAuthGeneration: generation)
                    let response = try decoder.decode(IBKRStockReview.Response.self, from: data)
                    guard let row = request.verified(response) else { throw URLError(.badServerResponse) }
                    try Task.checkCancellation()
                    guard review == request, session.isCurrentSession(generation) else { return }
                    snapshot = row
                    verifiedReview = request
                    holdings = nil
                    message = nil
                    let positions = try await APIService.shared.sendRequest(path: "/ibkr/positions" + suffix,
                        method: "GET", accessToken: accessToken, label: "ibkrHoldings",
                        expectedAuthGeneration: generation)
                    let inventory = try decoder.decode(IBKRStockReview.Inventory.self, from: positions)
                    guard !Task.isCancelled, review == request, session.isCurrentSession(generation) else { return }
                    holdings = request.holdings(inventory, for: row)
                } catch {
                    guard !Task.isCancelled, review == request, session.isCurrentSession(generation) else { return }
                    holdings = nil
                    message = "Refresh incomplete. Check the snapshot time."
                }
                do { try await Task.sleep(for: .seconds(60)) } catch { return }
            }
        }
    }

    private func money(_ value: Double?, _ currency: String?) -> String {
        guard let value, value.isFinite, let currency, currency.count == 3 else { return "Unavailable" }
        return value.formatted(.currency(code: currency))
    }

    @ViewBuilder private func ibkrDetails(_ request: IBKRStockReview) -> some View {
        LabeledContent("Stock", value: [request.symbol, request.venue, request.currency].compactMap { $0 }.joined(separator: " · "))
        Text("Discover · " + request.delivery + " · reference only").font(.caption)
        Button("Refresh IBKR snapshot") { reload = UUID() }
        if request == verifiedReview, let snapshot {
            TimelineView(.periodic(from: .now, by: 5)) { clock in
                if let date = IBKRStockReview.bridgeDate(snapshot.lastSuccessfulSync),
                   request.current(snapshot, observed: date, now: clock.date) {
                    let funds = snapshot.summary
                    let currency = funds?.currency
                    Text("IBKR · " + date.formatted(date: .abbreviated, time: .standard)).font(.caption)
                    LabeledContent("Net liquidation", value: money(funds?.netLiquidation, currency))
                    LabeledContent("Cash", value: money(funds?.cashBalance, currency))
                    LabeledContent("Buying power", value: money(funds?.buyingPower, currency))
                    LabeledContent("Available funds", value: money(funds?.availableFunds, currency))
                    LabeledContent("Unrealized P&L", value: money(funds?.unrealizedPnl, currency))
                    LabeledContent("Realized P&L", value: money(funds?.realizedPnl, currency))
                    if let holdings {
                        Text("Open positions · \(holdings.count)").font(.headline)
                        ForEach(holdings, id: \.conid) { item in
                            LabeledContent("\(item.symbol) × \(item.position.formatted())", value: money(item.marketValue, item.currency))
                            LabeledContent("Unrealized P&L", value: money(item.unrealizedPnl, item.currency)).font(.caption)
                        }
                    } else { Text("Current positions unavailable").foregroundStyle(.orange) }
                } else { Text("Current IBKR snapshot unavailable.").foregroundStyle(.orange) }
            }
        }
        if verifiedReview == request, let snapshot {
            IBKRManualStockTicket(scope: request, snapshot: snapshot, token: accessToken)
                .id([request.owner, request.account.uuidString, request.connection.uuidString, request.native, request.symbol])
        }

    }
}

extension BrokerAccountResponse {
    var isIBKRProvider: Bool { ["ibkr", "interactive brokers"].contains(broker.lowercased()) }
    var isIBKRBridgeAccount: Bool {
        isIBKRProvider && connectionMode == "local_agent" && isActive &&
            IBKRStockReview.reviewable(mode: accountMode, status: accountStatus,
                                       participation: participationState, native: accountId)
    }
    var ticketAccountLabel: String {
        isIBKRProvider ? "IBKR · …" + accountId.suffix(4) : preferredDisplayName
    }
}

private struct IBKRManualStockTicket: View {
    let scope: IBKRStockReview
    let snapshot: IBKRStockReview.Snapshot
    let token: String
    struct Quote: Decodable {
        let account, connection: UUID
        let symbol, venue, native, currency: String
        let bid, ask, observed, conid: Int
    }
    struct Terms: Decodable {
        let digest, canonical, device_key: String
    }
    struct Receipt: Decodable {
        let intent: UUID
        let account, connection: UUID?
        let state: String
        struct Ack: Decodable {
            let order_ids: [String]?
            let round_trip_ns: Int?
        }
        let acknowledgment: Ack?
        let protection: String?
    }
    @State private var capabilityGeneration: UInt64?
    private var recoveryKey: String {
        let identity = [scope.owner, scope.connection.uuidString, scope.account.uuidString, scope.native]
        let digest = SHA256.hash(data: Data(identity.joined(separator: "\u{0}").utf8))
        return "ibkr.pending." + Data(digest).base64EncodedString()
    }
    private var permitted: Bool {
        guard let g = capabilityGeneration else { return false }
        return active && scene == .active && AuthSessionCoordinator.shared.isCurrentSession(g)
    }
    @State private var pairingPublicKey: String?
    @State private var recorded: Quote?
    @State private var quote: Quote?
    @State private var quantity = ""
    @State private var limit = ""
    @State private var stop = ""
    @State private var fees = ""
    @State private var busy = false
    @State private var notice: String?
    @State private var sent: UUID?
    @State private var active = true
    @Environment(\.scenePhase) private var scene
    private var base: String { "/ibkr/manual/\(scope.connection)/\(scope.account)" }
    private var venue: String {
        switch scope.venue?.uppercased() {
        case "NASDAQGS", "NASDAQGM", "NASDAQCM": return "NASDAQ"
        case "NYSEARCA": return "ARCA"
        default: return scope.venue?.uppercased() ?? ""
        }
    }
    private func cents(_ text: String) -> Int? {
        guard text.range(of: #"^[0-9]{1,8}(?:\.[0-9]{1,2})?$"#, options: .regularExpression) != nil,
              let value = Decimal(string: text, locale: Locale(identifier:"en_US_POSIX")) else { return nil }
        return NSDecimalNumber(decimal: value * 100).intValue
    }
    private func cash(_ n: Int) -> String { (Decimal(n)/100).formatted(.currency(code:"USD")) }
    private func current(_ q: Quote, _ now: Date) -> Bool {
        guard let stamp = IBKRStockReview.bridgeDate(snapshot.lastSuccessfulSync) else { return false }
        return active && scene == .active && scope.current(snapshot,observed:stamp,now:now)
            && q.connection == scope.connection && q.account == scope.account && q.native == scope.native
            && q.symbol == scope.symbol && q.currency == "USD" && q.venue == venue && q.conid > 0
            && q.bid > 0 && q.ask >= q.bid && (0...2000).contains(Int(now.timeIntervalSince1970*1000)-q.observed)
    }
    var body: some View {
        VStack(alignment:.leading, spacing:10) {
            Text("IBKR · …\(scope.native.suffix(4)) · \(scope.symbol)").font(.headline)
            DisclosureGroup("Device signing for this account") {
                Button("Prepare device public key") { prepareSigning() }
                if let pairingPublicKey {
                    Text(pairedLabel).font(.caption)
                    Text(pairingPublicKey).font(.caption.monospaced()).textSelection(.enabled)
                    Text("Public key only. An independent matching enrollment is required before any order.").font(.caption)
                }
            }
            if let saved = recorded, saved.account == scope.account, saved.connection == scope.connection,
               saved.native == scope.native, saved.venue == venue, saved.symbol == scope.symbol {
                Text("Historical IBKR bid \(cash(saved.bid)) · ask \(cash(saved.ask)) · " +
                     Date(timeIntervalSince1970: Double(saved.observed)/1000).formatted(date:.abbreviated,time:.standard))
                    .font(.caption).foregroundStyle(.secondary)
            }
            if let sent {
                Text("Order reference \(sent.uuidString)").font(.caption)
                Button("Check broker status") { Task { await refresh(sent) } }
            } else if !permitted {
                Button("Check manual trading access") { Task { await qualify() } }
                Text("Portfolio only until this account and device are verified.").font(.caption)
            } else {
                TextField("Whole shares",text:$quantity)
                TextField("Buy limit · USD",text:$limit)
                TextField("Protective sell stop · USD",text:$stop)
                TextField("Fee budget · USD",text:$fees)
                Button("Request live IBKR bid and ask") { Task { await readQuote() } }
                TimelineView(.periodic(from:.now,by:0.25)) { clock in
                    if let q=quote, current(q,clock.date) {
                        Text("Bid \(cash(q.bid)) · Ask \(cash(q.ask)) · \(q.venue)")
                        if let n=Int(quantity), (1...10000000).contains(n),
                           let l=cents(limit), let s=cents(stop), let f=cents(fees),
                           l >= q.ask, s > 0, s < q.bid, n*l+f <= 100000000000000 {
                            Text("DAY limit · GTC stop · Budget \(cash(n*l+f))")
                            Text("Stops can slip. Protection requires broker confirmation.").font(.caption)
                            Button("Submit real BUY · \(n) \(q.symbol) at \(cash(l)) · stop \(cash(s))") {
                                Task { await submit(q,n,l,s,f) }
                            }.buttonStyle(.borderedProminent)
                        }
                    } else if quote != nil { Text("Quote expired").foregroundStyle(.orange) }
                }
            }
            if busy { ProgressView() }
            if let notice { Text(notice).font(.caption).foregroundStyle(.orange) }
        }.disabled(busy)
        .task(id: scope) {
            recorded = nil
            capabilityGeneration = nil
            sent = UserDefaults.standard.string(forKey: recoveryKey).flatMap(UUID.init(uuidString:))
            if let sent { await refresh(sent); return }
            let generation = AuthSessionCoordinator.shared.sessionGeneration
            if let data = try? await call(base+"/last-quote",["native":scope.native,"symbol":scope.symbol,"venue":venue],generation),
               !Task.isCancelled, AuthSessionCoordinator.shared.isCurrentSession(generation),
               let saved = try? JSONDecoder().decode(Quote.self,from:data),
               saved.observed > (recorded?.observed ?? 0) { recorded = saved }
        }
        .onDisappear { active=false; capabilityGeneration=nil; quote=nil; pairingPublicKey=nil }
        .onAppear { active=true }
        .onChange(of:scene) { _,_ in capabilityGeneration=nil; quote=nil; pairingPublicKey=nil }
    }
    private func call(_ path:String, _ body:[String:Any]?, _ g:UInt64) async throws -> Data {
        let auth = AuthSessionCoordinator.shared
        let credential = try await auth.validAccessToken()
        guard auth.isCurrentSession(g), active, scene == .active else { throw CancellationError() }
        return try await APIService.shared.sendRequest(path:path,method:body == nil ? "GET":"POST",
            accessToken:credential,body:try body.map { try JSONSerialization.data(withJSONObject:$0) },
            label:"IBKR manual stock",timeoutInterval:8,allowsAuthRefresh:false,expectedAuthGeneration:g)
    }
    @MainActor private func qualify() async {
        guard !busy, sent == nil else { return }
        busy=true; defer { busy=false }
        capabilityGeneration=nil
        quote=nil
        let g=AuthSessionCoordinator.shared.sessionGeneration
        do {
            let path="/ibkr/manual-capabilities/\(scope.connection)/\(scope.account)"
            let data=try await call(path,nil,g)
            let capability=try JSONDecoder().decode(IBKRStockReview.ManualCapability.self,from:data)
            guard !Task.isCancelled, capability.matches(scope),
                  AuthSessionCoordinator.shared.isCurrentSession(g) else { throw CancellationError() }
            _ = try enrolledKey(capability.device_key)
            capabilityGeneration=g
            notice=nil
        } catch {
            notice="Manual access unverified for this device and account. Portfolio remains available."
        }
    }
    @MainActor private func readQuote() async {
        guard permitted else { return }
        guard !busy, sent == nil else { return }
        busy=true; defer { busy=false }
        quote=nil; notice=nil
        guard ["NYSE","NASDAQ","AMEX","ARCA"].contains(venue) else {
            notice="A verified US listing is required."; return
        }
        do {
            let data=try await call(base+"/quote",["native":scope.native,"symbol":scope.symbol,"venue":venue],
                                    AuthSessionCoordinator.shared.sessionGeneration)
            let result=try JSONDecoder().decode(Quote.self,from:data)
            guard current(result,Date()) else { throw URLError(.badServerResponse) }
            recorded=result
            quote=result
        } catch { notice="Live IBKR quote unavailable for this account. No order sent." }
    }
    private var pairedLabel: String { "IBKR · …\(scope.native.suffix(4)) · Public signing key" }
    private func deviceKey(create: Bool) throws -> Curve25519.Signing.PrivateKey {
        guard !scope.owner.isEmpty, active, scene == .active,
              let date = IBKRStockReview.bridgeDate(snapshot.lastSuccessfulSync),
              scope.current(snapshot,observed:date,now:Date()) else {
            throw URLError(.userAuthenticationRequired)
        }
        let identity = try JSONEncoder().encode([scope.owner,scope.connection.uuidString,
                                                 scope.account.uuidString,scope.native])
        let binding = Data(SHA256.hash(data:identity))
        let query:[String:Any]=[kSecClass as String:kSecClassGenericPassword,
            kSecAttrService as String:"com.APLDEVO.ChaseINGreen.ibkr.signing",
            kSecAttrAccount as String:scope.account.uuidString,
            kSecAttrSynchronizable as String:false]
        var lookup=query
        lookup[kSecReturnData as String]=true
        lookup[kSecReturnAttributes as String]=true
        var item: CFTypeRef?
        let status=SecItemCopyMatching(lookup as CFDictionary,&item)
        if status == errSecItemNotFound && create {
            var entry=query
            entry[kSecAttrGeneric as String]=binding
            entry[kSecAttrAccessible as String]=kSecAttrAccessibleWhenPasscodeSetThisDeviceOnly
            entry[kSecValueData as String]=Curve25519.Signing.PrivateKey().rawRepresentation
            guard SecItemAdd(entry as CFDictionary,nil)==errSecSuccess else {
                throw URLError(.userAuthenticationRequired)
            }
            return try deviceKey(create:false)
        }
        guard status==errSecSuccess,let result=item as? [String:Any],
              result[kSecAttrGeneric as String] as? Data == binding,
              result[kSecAttrAccessible as String] as? String == (kSecAttrAccessibleWhenPasscodeSetThisDeviceOnly as String),
              let data=result[kSecValueData as String] as? Data else {
            throw URLError(.userAuthenticationRequired)
        }
        return try Curve25519.Signing.PrivateKey(rawRepresentation:data)
    }
    private func prepareSigning() {
        pairingPublicKey=nil
        quote=nil
        guard sent == nil, !busy else { return }
        do {
            pairingPublicKey=try deviceKey(create:true).publicKey.rawRepresentation.base64EncodedString()
            notice=nil
        } catch {
            notice="Signing unavailable. Check device passcode and refresh this account. No existing key was replaced."
        }
    }
    private func enrolledKey(_ raw:String) throws -> Curve25519.Signing.PrivateKey {
        let key=try deviceKey(create:false)
        guard key.publicKey.rawRepresentation.base64EncodedString()==raw else {
            throw URLError(.userAuthenticationRequired)
        }
        return key
    }
    @MainActor private func submit(_ q:Quote,_ n:Int,_ l:Int,_ s:Int,_ f:Int) async {
        guard permitted, !busy, sent==nil, current(q,Date()), Int(quantity)==n,
              cents(limit)==l,cents(stop)==s,cents(fees)==f else { return }
        busy=true; defer { busy=false }
        let g=AuthSessionCoordinator.shared.sessionGeneration
        let id=UUID(), ref=id.uuidString.lowercased().replacingOccurrences(of:"-",with:"")
        do {
            let data=try await call(base+"/terms",["native":scope.native,"symbol":scope.symbol,
                "venue":venue,"conid":q.conid,"shares":n,"limit":l,"stop":s,"fee_ceiling":f,
                "quote_at":q.observed,"intent":id.uuidString],g)
            let t=try JSONDecoder().decode(Terms.self,from:data)
            let bytes=Data(t.canonical.utf8)
            guard SHA256.hash(data:bytes).map({String(format:"%02x",$0)}).joined()==t.digest,
                  let payload=try JSONSerialization.jsonObject(with:bytes) as? [String:Any],
                  let plan=payload["plan"] as? [String:Any],payload["action"] as? String=="ENTER",
                  plan["owner"] as? String==scope.owner, plan["account"] as? String==scope.native,
                  plan["connection"] as? String==scope.connection.uuidString.lowercased(),
                  plan["canonical_account"] as? String==scope.account.uuidString.lowercased(),
                  plan["symbol"] as? String==q.symbol,plan["venue"] as? String==q.venue,
                  plan["intent"] as? String==ref,plan["conid"] as? Int==q.conid,
                  plan["limit"] as? Int==l, plan["shares"] as? Int==n, plan["stop"] as? Int==s,
                  plan["fee_ceiling"] as? Int==f,plan["maximum_outlay"] as? Int==n*l+f,
                  current(q,Date()) else { throw URLError(.badServerResponse) }
            let key=try enrolledKey(t.device_key)
            let issued=Int(Date().timeIntervalSince1970*1000), expires=q.observed+15000
            let signed:[String:Any]=["schema":"oes.transaction/ibkr-stock-2",
                "purpose":"FOUNDER_APPROVE_ONE_PRODUCTION_MUTATION","approval":ref,
                "digest":t.digest,"account":scope.native,"issued":issued,"expires":expires]
            let signature=try key.signature(for:JSONSerialization.data(withJSONObject:signed,options:[.sortedKeys,.withoutEscapingSlashes]))
            guard permitted,current(q,Date()),AuthSessionCoordinator.shared.isCurrentSession(g) else { throw CancellationError() }
            guard UserDefaults.standard.string(forKey: recoveryKey) == nil else {
                throw CancellationError()
            }
            UserDefaults.standard.set(id.uuidString, forKey: recoveryKey)
            sent=id
            let response=try await call("/ibkr/manual/submit",["payload":payload,"approval":ref,
                "digest":t.digest,"issued":issued,"expires":expires,"signature":signature.base64EncodedString(),"submit":true],g)
            let result=try JSONDecoder().decode(Receipt.self,from:response)
            guard result.intent==id else { throw URLError(.badServerResponse) }
            notice="Awaiting IBKR confirmation. Do not resubmit."
        } catch {
            notice=sent==nil ? "Ticket expired or device signing unavailable. No order sent." : "Outcome unknown. Check broker status before any further action."
        }
    }
    @MainActor private func refresh(_ id:UUID) async {
        guard !busy else { return }
        busy=true; defer { busy=false }
        do {
            let data=try await call(base+"/"+id.uuidString,nil,AuthSessionCoordinator.shared.sessionGeneration)
            let r=try JSONDecoder().decode(Receipt.self,from:data)
            guard r.intent==id, r.connection==scope.connection, r.account==scope.account else { throw URLError(.badServerResponse) }
            var lines=[r.state]
            if let ids=r.acknowledgment?.order_ids { lines.append("IBKR "+ids.joined(separator:", ")) }
            if let ns=r.acknowledgment?.round_trip_ns { lines.append("Gateway round trip \(ns/1000000) ms") }
            lines.append(r.protection ?? "Protection unconfirmed")
            if ["cancelled","rejected","expired"].contains(r.state),
               UserDefaults.standard.string(forKey: recoveryKey) == id.uuidString {
                UserDefaults.standard.removeObject(forKey: recoveryKey)
            }
            notice=lines.joined(separator:" · ")
        } catch { notice="Order state unavailable. Do not resubmit." }
    }
}
