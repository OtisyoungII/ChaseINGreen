import SwiftUI

struct AccountOrganizationSheet: View {
    let account: BrokerAccountResponse
    let accessToken: String
    let onSave: (String) async -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var name: String
    @State private var group: String
    @State private var namingAvailable = false
    @State private var saving = false
    @State private var error: String?

    init(account: BrokerAccountResponse, accessToken: String, group: String, onSave: @escaping (String) async -> Void) {
        self.account = account; self.accessToken = accessToken; self.onSave = onSave
        _name = State(initialValue: account.displayName ?? "")
        _group = State(initialValue: group)
    }
    var body: some View {
        NavigationStack {
            Form {
                Section("Account display name") {
                    TextField("For example, Chicken Little", text: $name).disabled(!namingAvailable)
                    if !namingAvailable { Text("Account naming is unavailable on the current server. Your connection and existing name are unchanged.").font(.caption) }
                    Text("A nickname does not change the broker’s account or API token name.").font(.caption)
                }
                Section("Workspace group") {
                    TextField("Optional group — any label", text: $group)
                    Text("Saved on this device for your signed-in account. Groups are organization only; they do not change account type, ownership or trading permissions.").font(.caption)
                }
                if let error { Text(error).foregroundStyle(.red) }
            }
            .navigationTitle("Name & group").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() }.disabled(saving) }
                ToolbarItem(placement: .confirmationAction) { Button("Save") { Task { await save() } }.disabled(saving) }
                ToolbarItemGroup(placement: .keyboard) { Spacer(); Button("Done") { UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil) } }
            }
            .task { namingAvailable = await APIService.shared.accountNamingAvailable(accessToken: accessToken) }
        }
    }
    @MainActor private func save() async {
        saving = true; defer { saving = false }
        do {
            let clean = name.trimmingCharacters(in: .whitespacesAndNewlines)
            if namingAvailable && clean != (account.displayName ?? "") {
                guard !clean.isEmpty, clean.count <= 80 else { error = "Enter an account display name of 1–80 characters."; return }
                _ = try await APIService.shared.renameBrokerAccount(accountId: account.id, displayName: clean, accessToken: accessToken)
            }
            await onSave(WorkspaceAccountPolicy.group(group))
            dismiss()
        } catch { self.error = "Account name could not be saved. Your connection is unchanged." }
    }
}
