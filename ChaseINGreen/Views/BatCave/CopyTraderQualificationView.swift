import SwiftUI

/// Local configuration inspection only. No enrollment, background work or broker calls.
struct CopyTraderQualificationView: View {
    let accounts: [BrokerAccountResponse]
    @ObservedObject private var session = AuthSessionCoordinator.shared
    @State private var master: UUID?
    @State private var followers = Set<UUID>()
    @State private var mode = "DIRECT"
    private var available: [BrokerAccountResponse] {
        accounts.filter { $0.isActive && $0.brokerConnectionId.flatMap(UUID.init(uuidString:)) != nil }
    }
    var body: some View {
        Group {
            if ManualPositionManagementPolicy.permits(session.capabilityProfile) {
                Form {
                    Section("Copy Trader · local qualification") {
                        Text("Not enrolled. Live copying is disabled. Selections below do not authorize trading or change any account.")
                        Picker("Operating mode", selection: $mode) {
                            Text("Direct Copy").tag("DIRECT")
                            Text("Intelligent Copy").tag("INTELLIGENT")
                        }
                        Text(mode == "DIRECT" ? "Direct Copy does not require Razer or inference." : "Intelligent Copy pauses new decisions when required inference is unavailable. Safe risk reduction does not require ML approval.")
                    }
                    Section("Master · your eligible Aqua accounts") {
                        ForEach(available) { account in
                            Button {
                                master = account.id; followers.remove(account.id)
                            } label: {
                                Label(label(account), systemImage: master == account.id ? "checkmark.circle.fill" : "circle")
                            }.buttonStyle(.bordered)
                        }
                        if available.isEmpty { Text("No eligible account records available. Account eligibility and provider permission still require independent verification.") }
                    }
                    Section("Followers · validate independently") {
                        ForEach(available.filter { $0.id != master }) { account in
                            Button {
                                if followers.contains(account.id) { followers.remove(account.id) } else { followers.insert(account.id) }
                            } label: {
                                Label(label(account), systemImage: followers.contains(account.id) ? "checkmark.square.fill" : "square")
                            }.buttonStyle(.bordered).disabled(master == nil)
                        }
                        Text("Margin, position size, daily loss, static/trailing drawdown and prop rules must pass separately for every follower. No automatic account substitution.")
                    }
                    Section("Protection & controls") {
                        LabeledContent("Copying", value: "OFF · not activated")
                        LabeledContent("Account protection", value: "Live verification unavailable")
                        Button("Pause new copying", systemImage: "pause.circle") {}.buttonStyle(.bordered).disabled(true)
                        Text("Already inactive; there is no running copy process to pause. A future pause must not prevent safe position reduction or closure.").font(.caption)
                        Button("Clear local proposal", role: .destructive) { master = nil; followers = [] }.buttonStyle(.bordered)
                    }
                    Section("Decision history") {
                        Text("No Copy Trader execution history is connected. Manual or simulated history is not presented as copied execution.")
                    }
                }
            } else { ContentUnavailableView("Admin qualification access required", systemImage: "lock") }
        }.navigationTitle("Copy Trader").navigationBarTitleDisplayMode(.inline)
            .onChange(of: available.map(\.id)) { _, ids in
                if let selected = master, !ids.contains(selected) { master = nil; followers = [] }
                followers = followers.intersection(Set(ids))
            }
            .onChange(of: session.sessionGeneration) { _, _ in master = nil; followers = [] }
    }
    private func label(_ account: BrokerAccountResponse) -> String {
        "\(account.displayName ?? account.accountName ?? "Aqua") · \(account.accountId)"
    }
}
