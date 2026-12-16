import SwiftUI

/// Navigation into the existing official order ticket, never an execution action.
struct NewTradeButton: View {
    let accessToken: String
    var accountID: UUID? = nil
    var symbol: String? = nil
    @ObservedObject private var session = AuthSessionCoordinator.shared
    @State private var showing = false
    var body: some View {
        if ManualPositionManagementPolicy.permits(session.capabilityProfile) {
            Button { showing = true } label: { Label("New Trade", systemImage: "plus.circle.fill") }
                .buttonStyle(.borderedProminent).accessibilityIdentifier("new-trade")
                .sheet(isPresented: $showing) {
                    ExistingManualTicketRoute(accessToken: accessToken, initialAccountID: accountID, initialSymbol: symbol)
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
        guard let account, loadedInstrumentAccountID == account.id, let selectedSymbol,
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
                                ForEach(accounts) { a in Text("\(a.displayName ?? "Aqua") · \(a.accountId)").tag(Optional(a.id)) }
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
                            if busy { ProgressView("Reading account instruments…") }
                            if let message { Text(message).foregroundStyle(.orange) }
                            Button("Open order ticket") { opened = true }
                                .buttonStyle(.borderedProminent).disabled(account == nil || instrument == nil || busy)
                            Text("Selection does not grant trading permission or submit an order. Submission requirements appear in the existing ticket.").font(.caption)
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
                let roster = try await AppRefreshCoordinator.shared.brokerAccounts(accessToken: accessToken, force: false, includeInactive: true)
                guard !Task.isCancelled, session.isCurrentSession(generation) else { return }
                accounts = roster.filter { $0.isEligibleManualOrBrokerAccount && $0.connectionMode == "official_trader_api" && $0.brokerConnectionId.flatMap(UUID.init(uuidString:)) != nil }
                if let initialAccountID {
                    if accounts.contains(where: { $0.id == initialAccountID }) { accountID = initialAccountID }
                    else { message = "The selected account is unavailable for official manual entry. Choose an eligible account; no account was substituted." }
                }
                if accounts.isEmpty { message = "No eligible official Aqua account is available. Other provider entry paths are not qualified here." }
            } catch { message = "Account list unavailable. Close and retry; no order was submitted." }
        }
        .task(id: accountID) {
            // SwiftUI may restart a task after a temporary presentation interruption.
            // Do not replace an already resolved ticket for the same account.
            if loadedInstrumentAccountID == accountID, !instruments.isEmpty { return }
            opened = false; instruments = []; selectedSymbol = nil; loadedInstrumentAccountID = nil; busy = false
            guard let account, let connection = account.brokerConnectionId else { return }
            let id = account.id, generation = session.sessionGeneration
            busy = true; message = nil
            defer { if accountID == id { busy = false } }
            do {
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
                message = "Account-specific instrument read failed. No account or instrument was substituted."
            }
        }
    }
}
