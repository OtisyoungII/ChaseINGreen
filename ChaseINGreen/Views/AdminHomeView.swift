//
//  AdminHomeView.swift
//  ChaseINGreen
//
//  Created by Otis Young on 5/28/26.
//



import SwiftUI

struct AdminHomeView: View {
    let accessToken: String
    @State private var pendingCount: Int?
    @State private var userSearch = ""
    @State private var userFilter = "All"
    @State private var userLimit = 30
    @State private var userSort = [KeyPathComparator(\AdminUserResponse.displayIdentity)]
    @State private var usersWidth: CGFloat = 600
    private var filteredUsers: [AdminUserResponse] {
        users.filter { user in
            let search = userSearch.isEmpty || (user.profileName ?? "").localizedCaseInsensitiveContains(userSearch) || user.displayIdentity.localizedCaseInsensitiveContains(userSearch) || user.accountReference.localizedCaseInsensitiveContains(userSearch) || (user.email ?? "").localizedCaseInsensitiveContains(userSearch) || (user.alias ?? "").localizedCaseInsensitiveContains(userSearch)
            let filter: Bool
            switch userFilter {
            case "Recent": filter = user.recentlyActive == true
            case "Free": filter = user.rosterReport["free_member"] == true
            case "Gold": filter = user.rosterReport["gold_member"] == true
            case "Secret/Admin": filter = user.isSecret || user.isAdmin
            case "Restricted", "Banned": filter = user.isBanned
            case "Production Apple": filter = user.rosterReport["production_subscriber"] == true
            case "Sandbox Apple": filter = user.rosterReport["sandbox_subscriber"] == true
            case "Administrators": filter = user.rosterReport["administrator"] == true
            case "Complimentary": filter = user.rosterReport["complimentary"] == true
            case "Expired Apple": filter = user.rosterReport["expired_subscription"] == true
            case "Unverified": filter = user.rosterReport["unverified_member"] == true
            default: filter = true
            }
            return search && filter
        }.sorted(using: userSort)
    }

    @State private var product: ProductIntelligenceResponse?
    @State private var productError: String?
    @State private var productWindow = "30d"

    @State private var dashboard: AdminDashboardResponse?
    @State private var users: [AdminUserResponse] = []
    @State private var isLoading = false
    @State private var errorMessage: String?

    private var visibleUserCounts: AdminDashboardUserCounts? {
        guard !users.isEmpty else { return dashboard?.users }
        return AdminDashboardUserCounts(
            total: users.count,
            free: users.filter { $0.plan.lowercased() == "free" }.count,
            premium: users.filter { $0.plan.lowercased() == "premium" }.count,
            gold: users.filter { $0.isGold && !$0.isAdmin }.count,
            secret: users.filter { $0.isSecret && !$0.isAdmin }.count,
            secretAccessCount: users.filter { $0.isSecret }.count,
            secretNonAdminCount: users.filter { $0.isSecret && !$0.isAdmin }.count,
            admin: users.filter { $0.isAdmin }.count,
            banned: users.filter { $0.isBanned }.count
        )
    }

    var body: some View {
        AppBackground {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    if let errorMessage { Text(errorMessage).font(.caption).foregroundStyle(.orange) }
                    NavigationLink { AdminPendingActionsView() } label: {
                        Label(pendingCount.map { "\($0) Pending Action\($0 == 1 ? "" : "s")" } ?? "Pending Actions · Check status", systemImage: "tray.full.fill")
                            .font(.headline).foregroundStyle(AppTheme.gold).padding(.vertical, 8)
                    }
                    adminGroup("Overview") {
                        NavigationLink("Users · \(users.count)") { AppBackground { ScrollView { LazyVStack { usersSection }.frame(maxWidth: 1100).padding().frame(maxWidth: .infinity) } }.navigationTitle("Users").environment(\.colorScheme, .dark) }
                        NavigationLink("Subscriptions & account overview") { ScrollView { dashboardSection.padding() }.navigationTitle("Overview") }
                        NavigationLink("Observed app activity") { ScrollView { productIntelligenceSection.padding() }.navigationTitle("App activity") }
                    }
                    adminGroup("Brokers") {
                        NavigationLink("Broker Command Center") { AdminBrokerCenterView(accessToken: accessToken) }
                        NavigationLink("Connection & enrollment requests") { AdminPendingActionsView() }
                    }
                    adminGroup("Trading Operations") {
                        NavigationLink("Auto Trader · Observe only") { AdminAutoTraderView(accessToken: accessToken) }
                        NavigationLink("Trade Intelligence") { TradeIntelligenceCenterView(accessToken: accessToken) }
                        NavigationLink("Positions & reconciliation") { AdminBrokerCenterView(accessToken: accessToken) }
                    }
                    adminGroup("Learning") {
                        NavigationLink("ML Learning Lab") { MLLearningLabView(accessToken: accessToken) }
                        NavigationLink("Observation evidence & outcomes") { TradeIntelligenceCenterView(accessToken: accessToken) }
                    }
                    adminGroup("System") {
                        NavigationLink("Provider health & freshness") { AdminBrokerCenterView(accessToken: accessToken) }
                        NavigationLink("Advanced · Evidence Log") { AdminBrokerActivityView(accessToken: accessToken, raw: true) }
                        NavigationLink("Diagnostics & source coverage") { AdvancedAdminOperationsView(accessToken: accessToken) }
                        NavigationLink("Event collection") { ScrollView { productIntelligenceSection.padding() }.navigationTitle("Event collection") }
                    }
                }
                #if os(macOS)
                .frame(maxWidth: 960, alignment: .leading)
                #endif
                .padding()
                .frame(maxWidth: .infinity, alignment: .top)
            }
        }
        .task(id: productWindow) { await loadProductIntelligence() }
        .navigationTitle("Admin")

        #if os(iOS)
        .appInlineNavigationTitle()
        #endif
        .task {
            async let pending: Void = loadPending()
            await loadAdminData()
            await pending
        }
        .refreshable {
            async let pending: Void = loadPending()
            await loadAdminData()
            await pending
        }
    }

    private func loadPending() async {
        pendingCount = try? await APIService.shared.pendingIBKRClaims().requests.count
    }
    private func adminGroup<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(title).font(.headline).foregroundStyle(AppTheme.gold)
            content().frame(maxWidth: .infinity, alignment: .leading)
        }.padding().background(AppTheme.cardBlack).clipShape(RoundedRectangle(cornerRadius: 14))
    }

    private var productIntelligenceSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionTitle("Product Intelligence")
            Picker("Time range (UTC)", selection: $productWindow) {
                Text("Today").tag("today")
                Text("7 days").tag("7d")
                Text("30 days").tag("30d")
                Text("90 days").tag("90d")
                Text("Retained history").tag("all")
            }
            .pickerStyle(.menu)
            Button("Refresh product metrics") { Task { await loadProductIntelligence() } }
            if let productError { Text(productError).font(.caption).foregroundStyle(.secondary) }
            if let p = product {
                Text("Activity available since: \(p.available_since ?? "not collected") · UTC")
                    .font(.caption)
                if !p.collection_enabled { Text("Event collection is disabled.").foregroundStyle(.orange) }
                if p.sample_truncated { Text("Partial sample: results are not complete totals.").foregroundStyle(.orange) }
                metricRows("Customer activity", ["DAU (24h)": p.overview.dau, "WAU (7d)": p.overview.wau,
                    "MAU (30d)": p.overview.mau, "Active accounts": p.overview.active_accounts,
                    "Returning accounts": p.overview.returning_accounts,
                    "Inferred authenticated sessions": p.overview.authenticated_sessions])
                metricRows("Current account records", ["Total": p.overview.total_accounts, "New in window": p.overview.new_accounts])
                metricRows("Daily active accounts", p.daily_active)
                metricRows("New accounts by day", p.new_accounts_by_day)
                metricRows("Feature events", p.features)
                metricRows("Persisted workflow events", p.workflow_completions)
                metricRows("Platform events", p.platform_event_counts)
                metricRows("Device class events", p.device_event_counts)
                metricRows("OS version events", p.os_event_counts)
                metricRows("Active accounts by release", p.release_active_accounts)
                metricRows("Current entitlement categories", p.plan_accounts)
                Text("Current account inventory").font(.headline)
                ForEach(Array(p.account_inventory.enumerated()), id: \.offset) { _, item in
                    Text("\(item.provider) · \(item.source_mode): \(item.count)").font(.caption)
                }
                Text("Current connection inventory").font(.headline)
                ForEach(Array(p.connection_inventory.enumerated()), id: \.offset) { _, item in
                    Text("\(item.provider) · \(item.active ? "active" : "inactive"): \(item.count)").font(.caption)
                }
                ForEach(p.brokers.keys.sorted(), id: \.self) { provider in
                    if let broker = p.brokers[provider] {
                        metricRows("Broker: \(provider)", broker.counts)
                        Text("Last success: \(broker.last_success_at ?? "not collected")").font(.caption)
                        Text("Mean latency: \(broker.average_latency_ms.map { String(format: "%.0f ms", $0) } ?? "not collected")").font(.caption)
                        Text("p50 / p95: \(broker.p50_latency_ms.map { String(format: "%.0f", $0) } ?? "insufficient samples") / \(broker.p95_latency_ms.map { String(format: "%.0f ms", $0) } ?? "insufficient samples")").font(.caption)
                    }
                }
                metricRows("Pipeline observations", p.pipeline_event_counts)
                metricRows("Broker outcomes by release", p.broker_outcomes_by_release)
                metricRows("Failure categories", p.reliability_categories)
                Text("Same-operation mark/P&L disagreements: \(p.same_request_mark_pl_disagreements)")
                ForEach(p.limitations, id: \.self) { Text($0).font(.caption).foregroundStyle(.secondary) }
            }
        }
        .padding()
        .background(AppTheme.cardBlack)
        .clipShape(RoundedRectangle(cornerRadius: 18))
    }

    private func metricRows(_ title: String, _ values: [String: Int]) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.headline)
            if values.isEmpty { Text("No observations collected").font(.caption) }
            ForEach(values.keys.sorted(), id: \.self) { key in
                HStack { Text(key.replacingOccurrences(of: "_", with: " ")); Spacer(); Text("\(values[key] ?? 0)") }
                    .font(.caption)
            }
        }
    }

    private func loadProductIntelligence() async {
        let requestedWindow = productWindow
        do {
            let result = try await APIService.shared.fetchProductIntelligence(accessToken: accessToken, window: requestedWindow)
            guard requestedWindow == productWindow else { return }
            product = result
            productError = nil
        } catch {
            guard requestedWindow == productWindow else { return }
            product = nil
            productError = "Product metrics unavailable. Account management remains available."
        }
    }

    private var dashboardSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionTitle("Overview")

            if let dashboard, let counts = visibleUserCounts {
                HStack(spacing: 12) {
                    statCard("Users", "\(counts.total)")
                    statCard("Banned", "\(counts.banned)")
                }

                HStack(spacing: 12) {
                    statCard("Free", membershipCount("free_member"))
                    statCard("Premium", "\(counts.premium)")
                }

                HStack(spacing: 12) {
            statCard("Gold members", membershipCount("gold_member"))
                    statCard("Secret Users", "\(counts.secretNonAdminCount ?? counts.secret)")
                }

                HStack(spacing: 12) {
                    statCard("Open Trades", "\(dashboard.trades.open)")
                    statCard("Closed Trades", "\(dashboard.trades.closed)")
                }
            } else if isLoading {
                ProgressView()
                    .tint(AppTheme.gold)
            } else {
                unavailableCard("No admin data loaded.")
            }
        }
    }

    private func membershipCount(_ key: String) -> String {
        guard !users.isEmpty, users.allSatisfy({ $0.rosterReport[key] != nil }) else { return "Unavailable" }
        return "\(users.filter { $0.rosterReport[key] == true }.count) loaded"
    }

    private var rosterStats: [(String, String, String)] {
        let blocked = String(users.filter(\.isBanned).count)
        func count(_ key: String) -> String {
            membershipCount(key).replacingOccurrences(of: " loaded", with: "").replacingOccurrences(of: "Unavailable", with: "—")
        }
        return [
            ("Total", "All", String(users.count)), ("Free", "Free", count("free_member")),
            ("Gold", "Gold", count("gold_member")), ("Paid", "Production Apple", count("production_subscriber")),
            ("Sandbox", "Sandbox Apple", count("sandbox_subscriber")), ("Complimentary", "Complimentary", count("complimentary")),
            ("Admin", "Administrators", count("administrator")), ("Restricted", "Restricted", blocked),
            ("Banned", "Banned", blocked)
        ]
    }

    @ViewBuilder private var customerOverview: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 92))], spacing: 6) {
            ForEach(rosterStats, id: \.0) { item in
                Button {
                    userFilter = item.1
                    userLimit = 30
                } label: {
                    VStack(spacing: 2) {
                        Text(item.2).font(.headline.monospacedDigit()).foregroundStyle(AppTheme.gold)
                        Text(item.0).font(.caption.bold()).lineLimit(1).minimumScaleFactor(0.78).foregroundStyle(.white)
                    }.frame(maxWidth: .infinity).padding(.vertical, 6)
                    .background(.white.opacity(0.07), in: RoundedRectangle(cornerRadius: 10))
                    .overlay(RoundedRectangle(cornerRadius: 10).stroke(userFilter == item.1 ? AppTheme.gold : .clear))
                }.buttonStyle(.plain).accessibilityLabel(item.1 + " " + item.2)
            }
        }
        DisclosureGroup("Activity & sources") {
            VStack(alignment: .leading, spacing: 6) {
                Text("Restricted includes bans. Only bans are reported. Paid counts verified Production subscriptions.")
                if users.contains(where: { $0.membershipReporting == nil }) { Text("Legacy plan data • — means unavailable") }
                Text("Joined in 7 days • " + (AdminRegistrationSummary.recentCount(users).map { String($0) } ?? "Unavailable"))
                Text("Active in 24h • " + (users.allSatisfy { $0.recentlyActive != nil } ? String(users.filter { $0.recentlyActive == true }.count) : "Unavailable"))
                ForEach(["apple", "google", "auth0"], id: \.self) { provider in
                    Text("\(provider.capitalized) • \(users.filter { $0.identityProvider == provider }.count)")
                }
                Text("Expired • " + membershipCount("expired_subscription"))
                Text("Unverified • " + membershipCount("unverified_member"))
                Text("Sales and proceeds unavailable")
            }.font(.caption).frame(maxWidth: .infinity, alignment: .leading)
        }.font(.subheadline).tint(AppTheme.gold)
    }

    @ViewBuilder private var rosterTools: some View {
        TextField("Search users", text: $userSearch, prompt: Text("Name, alias, email or reference").foregroundColor(.white.opacity(0.75)))
            .textFieldStyle(.plain).foregroundStyle(.white).padding(11)
            .background(.white.opacity(0.1), in: RoundedRectangle(cornerRadius: 10))
        HStack {
            Picker("Filter", selection: $userFilter) {
                ForEach(rosterStats.map { $0.1 } + ["Recent","Expired Apple","Unverified","Secret/Admin"], id: \.self) { Text($0) }
            }.pickerStyle(.menu).labelsHidden()
            Spacer()
            Text(String(filteredUsers.count)).monospacedDigit()
            Menu {
                Button("Name") { userSort = [KeyPathComparator(\AdminUserResponse.displayIdentity)] }
                Button("Newest") { userSort = [KeyPathComparator(\AdminUserResponse.createdAt, order: .reverse)] }
                Button("Last activity") { userSort = [KeyPathComparator(\AdminUserResponse.activitySortKey, order: .reverse)] }
                Button("Membership") { userSort = [KeyPathComparator(\AdminUserResponse.reportedMembershipLabel)] }
            } label: { Label("Sort", systemImage: "arrow.up.arrow.down") }
        }.tint(AppTheme.gold)
    }

    private var usersSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            if users.isEmpty { Text(isLoading ? "Loading accounts…" : "No records loaded") }
            else { customerOverview }
            rosterTools
            if !users.isEmpty && filteredUsers.isEmpty { Text("No matching accounts") }
            #if os(macOS)
            Table(Array(filteredUsers.prefix(userLimit)), sortOrder: $userSort) {
                TableColumn("User", value: \.displayIdentity) { user in
                    NavigationLink {
                        AdminUserDetailView(accessToken: accessToken, user: user) { updated in
                            replaceUser(updated)
                        }
                    } label: {
                        VStack(alignment: .leading) { Text(user.displayIdentity); Text(user.accountReference + " • " + user.contactLabel).font(.caption).foregroundStyle(.secondary) }.lineLimit(1)
                    }
                }
                TableColumn("Provider") { user in Text(user.providerLabel) }.width(min: 75, ideal: 95, max: 130)
                TableColumn("Access", value: \.reportedMembershipLabel) { user in Text(user.reportedMembershipLabel) }.width(min: 65, ideal: 80, max: 100)
                if usersWidth >= 760 {
                    TableColumn("Subscription source") { user in Text(user.subscriptionSourceLabel) }.width(min: 170, ideal: 190)
                    TableColumn("Status") { user in Text(user.isBanned ? "Banned" : "Not banned") }.width(min: 80, ideal: 90, max: 110)
                }
            }
            .frame(height: min(520, max(180, CGFloat(min(filteredUsers.count, userLimit)) * 46 + 40)))
            .background(GeometryReader { geometry in
                Color.clear.onAppear { usersWidth = geometry.size.width }
                    .onChange(of: geometry.size.width) { _, width in usersWidth = width }
            })
            #else
            ForEach(Array(filteredUsers.prefix(userLimit))) { user in
                NavigationLink {
                    AdminUserDetailView(
                        accessToken: accessToken,
                        user: user
                    ) { updatedUser in
                        replaceUser(updatedUser)
                    }
                } label: {
                    userRow(user)
                }
                .buttonStyle(.plain)
            }
            #endif
            if filteredUsers.count > userLimit { Button("Load 30 more users") { userLimit += 30 } }
        }
    }

    private func userRow(_ user: AdminUserResponse) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack {
                Text(user.displayIdentity).font(.headline).lineLimit(1)
                Spacer()
                Text(user.reportedMembershipLabel).font(.caption.bold()).foregroundStyle(AppTheme.gold).padding(.horizontal, 8).padding(.vertical, 3).background(AppTheme.gold.opacity(0.12), in: Capsule())
                Image(systemName: "chevron.right").font(.caption)
            }
            if user.email != user.displayIdentity { Text(user.contactLabel).font(.caption).lineLimit(1) }
            HStack {
                Text(user.accountReference).monospacedDigit()
                Spacer()
                if let source = user.sourceBadge { Text(source).foregroundStyle(AppTheme.softGold).padding(.horizontal, 6).background(AppTheme.gold.opacity(0.1), in: Capsule()) }
                if user.isBanned { Text("Banned").foregroundStyle(.red) }
            }.font(.caption)
        }.foregroundStyle(.white).padding(11).background(.white.opacity(0.065), in: RoundedRectangle(cornerRadius: 12))
    }

    private func badgeRow(_ badges: [AdminUserBadgeKind]) -> some View {
        HStack(spacing: 5) {
            ForEach(badges, id: \.rawValue) { badge in
                Text(badge.label)
                    .font(.caption2.bold())
                    .foregroundStyle(badgeForeground(badge))
                    .padding(.horizontal, 7)
                    .padding(.vertical, 4)
                    .background(badgeBackground(badge))
                    .clipShape(Capsule())
            }
        }
    }

    private func rowAccent(_ user: AdminUserResponse) -> Color {
        switch user.rosterAccent {
        case .banned: return .red
        case .admin: return AppTheme.gold
        case .secret: return .indigo
        case .gold: return AppTheme.softGold
        default: return AppTheme.cardStroke
        }
    }

    private func badgeBackground(_ badge: AdminUserBadgeKind) -> Color {
        switch badge {
        case .gold, .admin: return AppTheme.gold
        case .secret: return .indigo
        case .banned: return .red
        case .apple: return .gray.opacity(0.35)
        case .tester: return .blue.opacity(0.28)
        case .free: return AppTheme.cardStroke.opacity(0.55)
        }
    }

    private func badgeForeground(_ badge: AdminUserBadgeKind) -> Color {
        switch badge {
        case .gold, .admin: return AppTheme.deepBlack
        default: return AppTheme.primaryText
        }
    }

    private func loadAdminData() async {
        isLoading = true
        defer { isLoading = false }

        do {
            errorMessage = nil
            async let dashboardResponse = APIService.shared.fetchAdminDashboard(accessToken: accessToken)
            async let usersResponse = APIService.shared.fetchAdminUsers(accessToken: accessToken)

            users = try await usersResponse
            dashboard = try await dashboardResponse
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func replaceUser(_ updatedUser: AdminUserResponse) {
        if let index = users.firstIndex(where: { $0.id == updatedUser.id }) {
            var record = updatedUser
            if record.lastObservedAppActivityAt == nil {
                let previous = users[index]
                record.lastObservedAppActivityAt = previous.lastObservedAppActivityAt
                record.observedPlatform = previous.observedPlatform
                record.observedAppVersion = previous.observedAppVersion
                record.observedBuild = previous.observedBuild
                record.recentlyActive = previous.recentlyActive
            }
            users[index] = record
        }
    }

    private func statCard(_ title: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.caption)
                .foregroundStyle(AppTheme.secondaryText)

            Text(value)
                .font(.title2.bold())
                .foregroundStyle(AppTheme.primaryText)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(AppTheme.cardBlack)
        .overlay {
            RoundedRectangle(cornerRadius: 16)
                .stroke(AppTheme.cardStroke, lineWidth: 1)
        }
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }

    private func sectionTitle(_ title: String) -> some View {
        Text(title)
            .font(.system(size: 20, weight: .black, design: .rounded))
            .foregroundStyle(AppTheme.softGold)
    }

    private func unavailableCard(_ message: String) -> some View {
        AppUnavailableView(
            title: "Unavailable",
            systemImage: "tray",
            message: message
        )
    }

    private func shortDate(_ raw: String) -> String {
        String(raw.prefix(10))
    }
}

#Preview {
    NavigationStack {
        AdminHomeView(accessToken: "dummy")
    }
}
