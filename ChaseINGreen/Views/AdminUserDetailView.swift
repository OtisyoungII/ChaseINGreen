//
//  AdminUserDetailView.swift
//  ChaseINGreen
//
//  Created by Otis Young on 5/28/26.
//



import SwiftUI

struct AdminUserDetailView: View {
    let accessToken: String
    let user: AdminUserResponse
    let onSave: (AdminUserResponse) -> Void

    @Environment(\.dismiss) private var dismiss

    @State private var alias: String
    @State private var selectedPlan: String
    @State private var testerGroup: String
    @State private var appVersionLabel: String
    @State private var notes: String
    @State private var isBanned: Bool
    @State private var hasSecretAccess: Bool

    @State private var isSaving = false
    @State private var errorMessage: String?
    @State private var confirmAccessChange = false
    @State private var accessHistory: AdminAccessHistory?
    @State private var historyUnavailable = false
    
    private var testerGroupTextField: some View {
        let field = TextField("Tester Group ex: beta-a", text: $testerGroup)
            .textFieldStyle(.plain).foregroundStyle(.white).padding(12).background(.white.opacity(0.10), in: RoundedRectangle(cornerRadius: 10))

    #if os(iOS)
        return field
            .appInputCapitalization(.never)
            .autocorrectionDisabled()
    #else
        return field
    #endif
    }

    private var appVersionLabelTextField: some View {
        let field = TextField("Version Label ex: gold-test-v1", text: $appVersionLabel)
            .textFieldStyle(.plain).foregroundStyle(.white).padding(12).background(.white.opacity(0.10), in: RoundedRectangle(cornerRadius: 10))

    #if os(iOS)
        return field
            .appInputCapitalization(.never)
            .autocorrectionDisabled()
    #else
        return field
    #endif
    }

    private let plans = [
        "automatic",
        "gold",
        "admin",
    ]

    init(
        accessToken: String,
        user: AdminUserResponse,
        onSave: @escaping (AdminUserResponse) -> Void
    ) {
        self.accessToken = accessToken
        self.user = user
        self.onSave = onSave

        _alias = State(initialValue: user.alias ?? "")
        _selectedPlan = State(
            initialValue: user.adminPlanOverride == "secret"
                ? "automatic"
                : (user.adminPlanOverride ?? "automatic")
        )
        _testerGroup = State(initialValue: user.testerGroup ?? "")
        _appVersionLabel = State(initialValue: user.appVersionLabel ?? "")
        _notes = State(initialValue: user.notes ?? "")
        _isBanned = State(initialValue: user.isBanned)
        _hasSecretAccess = State(initialValue: user.isSecret)
    }

    var body: some View {
        AppBackground {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    headerSection
                    diagnosticSection
                    editSection
                    dangerSection
                    saveButton

                    if let errorMessage {
                        Text(errorMessage)
                            .font(.caption.bold())
                            .foregroundStyle(.red)
                    }
                }
                #if os(macOS)
                .frame(maxWidth: 760, alignment: .leading)
                #endif
                .padding()
                .frame(maxWidth: .infinity, alignment: .top)
            }
        }
        .navigationTitle("User Control").environment(\.colorScheme, .dark).tint(AppTheme.gold)
        .task(id: user.id) {
            do { accessHistory = try await APIService.shared.adminAccessHistory(userId: user.id, accessToken: accessToken) }
            catch { historyUnavailable = true }
        }
        .confirmationDialog("Confirm administrative access change", isPresented: $confirmAccessChange, titleVisibility: .visible) {
            Button("Confirm these account changes") { Task { await saveChanges() } }
            Button("Cancel", role: .cancel) { }
        } message: {
            Text("\(user.email ?? user.displayIdentity)\nOverride: \(user.adminPlanOverride ?? "automatic") → \(selectedPlan)\nSecret: \(user.isSecret ? "on" : "off") → \(hasSecretAccess ? "on" : "off")\nRestricted: \(user.isBanned ? "yes" : "no") → \(isBanned ? "yes" : "no")\nThis changes application access, not Apple billing. It does not cancel, refund or renew an Apple subscription.")
        }
        #if os(iOS)
        .appInlineNavigationTitle()
        #endif
    }

    private var headerSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(user.displayIdentity)
                .font(.title2.bold())
                .foregroundStyle(AppTheme.primaryText)

            Text("\(user.accountReference) · \(user.providerLabel) · \(user.contactLabel)")
                .font(.caption)
                .foregroundStyle(AppTheme.secondaryText)

            if let name = user.profileName, name != user.displayIdentity { Text(name).font(.subheadline) }
            HStack {
                Text(user.reportedMembershipLabel).foregroundStyle(AppTheme.gold)
                if let source = user.sourceBadge { Text(source) }
                if user.isBanned { Text("Banned").foregroundStyle(.red) }
            }.font(.subheadline.bold())
            Text("Joined " + user.createdAt.prefix(10)).font(.caption).frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding()
        .background(AppTheme.cardBlack)
        .overlay {
            RoundedRectangle(cornerRadius: 18)
                .stroke(AppTheme.cardStroke, lineWidth: 1)
        }
        .clipShape(RoundedRectangle(cornerRadius: 18))
    }

    private func diagnosticRow(_ label: String, _ value: String?) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label).font(.caption).foregroundStyle(AppTheme.secondaryText)
            Text(value ?? "Unavailable").font(.callout).textSelection(.enabled)
        }.frame(maxWidth: .infinity, alignment: .leading)
    }

    private var details: [(String, String?)] {
        [
            ("Last activity", user.lastObservedAppActivityAt),
            ("Platform", user.observedPlatform), ("Version", user.observedAppVersion), ("Build", user.observedBuild),
            ("Source", user.entitlementSource == nil && user.adminPlanOverride == nil ? nil : user.subscriptionSourceLabel),
            ("Apple status", user.appleSubscriptionVerificationStatus?.replacingOccurrences(of: "_", with: " ").capitalized),
            ("Product", user.appleSubscriptionProductId), ("Environment", user.appleSubscriptionEnvironment),
            ("Started", user.subscriptionStartedAt), ("Expires", user.appleSubscriptionExpiresAt),
            ("Automatic renewal", user.autoRenewEnabled.map { $0 ? "On" : "Off" }),
            ("Cancelled", user.cancellationAt), ("Revoked", user.revocationAt)
        ]
    }

    private var diagnosticSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionTitle("Activity & subscription")
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 145), alignment: .topLeading)], alignment: .leading, spacing: 10) {
                ForEach(details, id: \.0) { pair in
                    if let value = pair.1 { diagnosticRow(pair.0, value) }
                }
            }
            Text(user.appleEvidenceLabel).font(.caption).foregroundStyle(AppTheme.softGold)
            DisclosureGroup("Technical details") {
                diagnosticRow("Last Apple verification", user.appleSubscriptionVerifiedAt)
                diagnosticRow("Admin version label", user.appVersionLabel)
                diagnosticRow("Name source", user.profileNameSource)
                let missing = details.filter { $0.1 == nil }.map { $0.0 }
                if !missing.isEmpty { diagnosticRow("Unavailable", missing.joined(separator: ", ")) }
            }
            DisclosureGroup("Administrative change history") {
                if let history = accessHistory {
                    Text(history.retention).font(.caption)
                    if history.events.isEmpty { Text("No retained change events available.").font(.caption) }
                    ForEach(history.events) { event in
                        VStack(alignment: .leading) {
                            Text(event.at).font(.caption)
                            Text("Override: \(event.changes.before.override ?? "automatic") → \(event.changes.after.override ?? "automatic")")
                            Text("Secret: \(event.changes.before.secret ? "on" : "off") → \(event.changes.after.secret ? "on" : "off") · Restricted: \(event.changes.before.banned ? "yes" : "no") → \(event.changes.after.banned ? "yes" : "no")").font(.caption)
                            Text("Actor reference: \(event.changes.actor_alias)").font(.caption)
                        }
                    }
                } else { Text(historyUnavailable ? "History unavailable from this backend revision." : "Loading history…").font(.caption) }
            }
        }.padding().background(AppTheme.cardBackground, in: RoundedRectangle(cornerRadius: 16))
    }

    private var editSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            sectionTitle("Account settings")

            TextField("Administrator alias", text: $alias, prompt: Text("Administrator alias").foregroundColor(.white.opacity(0.75)))
                .textFieldStyle(.plain).foregroundStyle(.white).padding(12).background(.white.opacity(0.10), in: RoundedRectangle(cornerRadius: 10))

            Picker("Administrative access", selection: $selectedPlan) {
                ForEach(plans, id: \.self) { plan in
                    Text(
                        plan == "automatic"
                            ? "Automatic"
                            : plan.capitalized
                    )
                        .tag(plan)
                }
            }

            Text("Overrides change access only. Apple billing stays separate.")
            .font(.caption)
            .foregroundStyle(AppTheme.secondaryText)

            testerGroupTextField

            appVersionLabelTextField

            TextField("Notes", text: $notes, axis: .vertical)
                .textFieldStyle(.plain).foregroundStyle(.white).padding(12).background(.white.opacity(0.10), in: RoundedRectangle(cornerRadius: 10))
                .lineLimit(3...6)
        }
        .padding()
        .background(AppTheme.cardBlack)
        .overlay {
            RoundedRectangle(cornerRadius: 18)
                .stroke(AppTheme.cardStroke, lineWidth: 1)
        }
        .clipShape(RoundedRectangle(cornerRadius: 18))
    }

    private var dangerSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionTitle("Access Control")

            Toggle(isOn: $hasSecretAccess) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Secret / Internal Access")
                        .font(.headline.bold())
                    Text("Independent of the user’s Free or Gold subscription state.")
                        .font(.caption)
                        .foregroundStyle(AppTheme.secondaryText)
                }
            }
            .tint(AppTheme.gold)
            .disabled(user.isAdmin)

            Toggle(isOn: $isBanned) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(isBanned ? "User Banned" : "Account access: Not banned")
                        .font(.headline.bold())
                        .foregroundStyle(isBanned ? .red : .green)

                    Text("Ban/unban takes effect on the user’s next API request.")
                        .font(.caption)
                        .foregroundStyle(AppTheme.secondaryText)
                }
            }
            .tint(.red)
        }
        .padding()
        .background(AppTheme.cardBlack)
        .overlay {
            RoundedRectangle(cornerRadius: 18)
                .stroke(isBanned ? .red.opacity(0.65) : AppTheme.cardStroke, lineWidth: 1)
        }
        .clipShape(RoundedRectangle(cornerRadius: 18))
    }

    private var saveButton: some View {
        Button {
            if selectedPlan != (user.adminPlanOverride ?? "automatic") || hasSecretAccess != user.isSecret || isBanned != user.isBanned {
                confirmAccessChange = true
            } else { Task { await saveChanges() } }
        } label: {
            HStack {
                if isSaving {
                    ProgressView()
                        .tint(AppTheme.deepBlack)
                }

                Text(isSaving ? "Saving..." : "Save Admin Changes")
                    .font(.headline.bold())
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
        }
        .buttonStyle(.plain)
        .foregroundStyle(AppTheme.deepBlack)
        .background(AppTheme.gold)
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .disabled(isSaving)
        .opacity(isSaving ? 0.6 : 1)
    }

    private func saveChanges() async {
        isSaving = true
        defer { isSaving = false }

        let payload = AdminUserUpdateRequest(
            alias: clean(alias),
            plan: selectedPlan,
            isPremium: nil,
            isGold: nil,
            isSecret: hasSecretAccess,
            isAdmin: nil,
            testerGroup: clean(testerGroup),
            appVersionLabel: clean(appVersionLabel),
            notes: clean(notes),
            isBanned: isBanned
        )

        do {
            errorMessage = nil

            let updatedUser = try await APIService.shared.updateAdminUser(
                userId: user.id,
                payload: payload,
                accessToken: accessToken
            )

            onSave(updatedUser)
            dismiss()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func clean(_ value: String) -> String? {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }

    private func sectionTitle(_ title: String) -> some View {
        Text(title)
            .font(.system(size: 20, weight: .black, design: .rounded))
            .foregroundStyle(AppTheme.softGold)
    }
}

#Preview {
    NavigationStack {
        AdminUserDetailView(
            accessToken: "dummy",
            user: AdminUserResponse(
                id: UUID(),
                auth0UserId: "auth0|demo",
                email: "tester@example.com",
                alias: "mom",
                plan: "gold",
                isPremium: true,
                isGold: true,
                isSecret: false,
                isAdmin: false,
                adminPlanOverride: "gold",
                appleSubscriptionActive: false,
                appleSubscriptionProductId: nil,
                appleSubscriptionExpiresAt: nil,
                testerGroup: "beta-a",
                appVersionLabel: "gold-test-v1",
                notes: "Good tester",
                isBanned: false,
                createdAt: "2026-05-28T00:00:00",
                updatedAt: "2026-05-28T00:00:00"
            )
        ) { _ in }
    }
}
