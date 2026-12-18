//
//  SubscriptionPaywallView.swift
//  ChaseINGreen
//
//  Created by Otis Young on 6/24/26.
//

import SwiftUI
import StoreKit

struct SubscriptionPaywallView: View {

    let accessToken: String?

    @StateObject private var subscriptions = SubscriptionManager.shared
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase

    @State private var account = SubscriptionAccountPresentation()
    @State private var verifiedAccountGeneration: UInt64?
    @State private var serverPlanError: String?
    @State private var showingPrivacyNotice = false
    @State private var loaded = false
    @State private var processingProductID: String?
    @State private var isCheckingAccount = false
    @State private var profileFailureIsTransient = false

    private var readinessSession: UInt64? {
        guard scenePhase == .active, let accessToken, !accessToken.isEmpty else { return nil }
        return AuthSessionCoordinator.shared.sessionGeneration
    }

    private var purchaseBlocker: String? {
        account.purchaseBlocker(
            signedIn: accessToken?.isEmpty == false,
            currentSession: verifiedAccountGeneration == AuthSessionCoordinator.shared.sessionGeneration,
            checking: isCheckingAccount,
            purchasing: processingProductID != nil || subscriptions.isPurchasing,
            restoring: subscriptions.isRestoring,
            pending: subscriptions.purchasePending,
            awaitingDelivery: subscriptions.awaitingDelivery,
            conflictingEvidence: subscriptions.hasConflictingPurchaseEvidence,
            contextReady: subscriptions.purchaseContextReady,
            localGold: subscriptions.hasGold) ?? subscriptions.enrollmentNotice
    }

    private var mayPurchase: Bool { purchaseBlocker == nil }

    var body: some View {
        NavigationStack {
            AppBackground {
                ScrollView {
                    VStack(spacing: 24) {
                        headerSection

                        subscriptionOptionsSection

                        if let error = subscriptions.lastErrorMessage {
                            Text(error)
                                .font(.caption.bold())
                                .foregroundStyle(AppTheme.danger)
                        }

                        if let serverPlanError {
                            Text(serverPlanError)
                                .font(.caption.bold())
                                .foregroundStyle(AppTheme.danger)
                        }
                    }
                    .padding()
                }
            }
            .navigationTitle("Subscriptions")

            #if os(iOS)
            .appInlineNavigationTitle()
            #endif

            .toolbar {
                #if os(iOS)
                ToolbarItem(placement: .topBarTrailing) {
                    doneButton
                }
                #else
                ToolbarItem(placement: .automatic) {
                    doneButton
                }
                #endif
            }
            .task {
                guard !loaded else { return }
                loaded = true
                subscriptions.recordPaywallOpened()
                await subscriptions.loadProducts()
            }
            .task(id: readinessSession) {
                guard let generation = readinessSession else { return }
                await monitorPurchaseReadiness(generation: generation)
            }
            .onChange(of: scenePhase) { _, phase in
                subscriptions.recordPaywallScene(String(describing: phase))
            }
        }
    }

    private var headerSection: some View {
        VStack(spacing: 12) {
            Image(systemName: "crown.fill")
                .font(.system(size: 64))
                .foregroundStyle(AppTheme.gold)

            Text(account.lastVerified?.internalAccess == true ? "Internal Account Access" : "ChaseINGreen Gold")
                .font(.largeTitle.bold())
                .foregroundStyle(AppTheme.primaryText)

            Text(account.explanation)
                .multilineTextAlignment(.center)
                .foregroundStyle(AppTheme.secondaryText)

            Text(account.title)
                .font(.headline.bold())
                .foregroundStyle(AppTheme.softGold)

            Text(subscriptions.purchasePending ? "Purchase pending with Apple" : subscriptions.appleEvidenceMessage)
                .font(.caption)
                .foregroundStyle(AppTheme.secondaryText)
                .multilineTextAlignment(.center)

            if !account.current || !subscriptions.purchaseContextReady || subscriptions.enrollmentNotice != nil || subscriptions.awaitingDelivery
                || subscriptions.canRetryEntitlementVerification {
                Button(subscriptions.awaitingDelivery || subscriptions.canRetryEntitlementVerification
                       ? "Retry Verification" : "Retry Account Verification") {
                    Task { await verifyPurchaseReadiness() }
                }
                .disabled(isCheckingAccount || processingProductID != nil || subscriptions.isRestoring)
            }
        }
    }

    private var subscriptionOptionsSection: some View {
        VStack(spacing: 18) {
            if subscriptions.isLoadingProducts {
                ProgressView()
                    .tint(AppTheme.gold)
                    .padding(.vertical, 30)
            } else {
                if !subscriptions.goldProducts.isEmpty {
                    sectionTitle("Gold")

                    ForEach(subscriptions.goldProducts, id: \.id) { product in
                        productCard(product)
                    }
                }
                if let message = subscriptions.productLoadMessage {
                    Text(message)
                    .font(.caption.bold())
                    .foregroundStyle(AppTheme.danger)
                    .multilineTextAlignment(.center)

                    Button("Try Loading Products Again") {
                        Task { await subscriptions.loadProducts() }
                    }
                    .buttonStyle(.bordered)
                    .tint(AppTheme.gold)
                }

                restoreButton

                subscriptionDisclosure
            }
        }
    }

    private var subscriptionDisclosure: some View {
        VStack(spacing: 10) {
            Text(
                "Gold subscriptions renew automatically unless canceled at least 24 hours before the current period ends. Payment is charged to your Apple Account. Manage or cancel in your App Store subscription settings."
            )
            .font(.caption)
            .multilineTextAlignment(.center)
            .foregroundStyle(AppTheme.secondaryText)

            HStack(spacing: 18) {
                Link(
                    "Terms of Use",
                    destination: URL(
                        string: "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/"
                    )!
                )

                Button("Privacy Notice") {
                    showingPrivacyNotice = true
                }

                Link(
                    "Manage Subscription",
                    destination: URL(
                        string: "https://apps.apple.com/account/subscriptions"
                    )!
                )
            }
            .font(.caption.bold())
            .foregroundStyle(AppTheme.gold)
        }
        .sheet(isPresented: $showingPrivacyNotice) {
            NavigationStack {
                PrivacyNoticeView()
            }
        }
    }

    private var restoreButton: some View {
        Button {
            guard !isCheckingAccount, processingProductID == nil else { return }
            Task {
                if await subscriptions.restorePurchases() {
                    await verifyPurchaseReadiness()
                }
            }
        } label: {
            Group {
                if subscriptions.isRestoring { ProgressView() }
                else { Text("Restore Purchases").font(.headline.bold()) }
            }
            .frame(maxWidth: .infinity)
            .padding()
        }
        .buttonStyle(.plain)
        .foregroundStyle(AppTheme.gold)
        .background(AppTheme.cardBlack)
        .overlay {
            RoundedRectangle(cornerRadius: 16)
                .stroke(AppTheme.gold.opacity(0.35), lineWidth: 1)
        }
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .disabled(isCheckingAccount || processingProductID != nil || subscriptions.isPurchasing || subscriptions.isRestoring)
    }

    private var doneButton: some View {
        Button("Done") {
            dismiss()
        }
    }

    private func sectionTitle(_ title: String) -> some View {
        HStack {
            Text(title)
                .font(.title2.bold())
                .foregroundStyle(AppTheme.gold)

            Spacer()
        }
    }

    private func productCard(_ product: Product) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text(productTitle(product))
                        .font(.headline.bold())
                        .foregroundStyle(AppTheme.primaryText)

                    Text(product.description)
                        .font(.caption)
                        .foregroundStyle(AppTheme.secondaryText)
                }

                Spacer()

                Text("\(product.displayPrice) / \(productPeriod(product))")
                    .font(.title3.bold())
                    .foregroundStyle(AppTheme.gold)
            }

            if product.id == AppleSubscriptionContract.yearlyProductID,
               let monthly = subscriptions.goldProducts.first(where: { $0.id == AppleSubscriptionContract.monthlyProductID }),
               monthly.subscription?.subscriptionPeriod.unit == .month,
               monthly.subscription?.subscriptionPeriod.value == 1,
               product.subscription?.subscriptionPeriod.unit == .year,
               product.subscription?.subscriptionPeriod.value == 1,
               monthly.priceFormatStyle.currencyCode == product.priceFormatStyle.currencyCode,
               let savings = AppleSubscriptionContract.yearlySavings(monthly: monthly.price, yearly: product.price) {
                Text("Save \(savings.formatted(product.priceFormatStyle)) compared with 12 monthly payments")
                    .font(.caption.bold())
                    .foregroundStyle(AppTheme.softGold)
            }

            Button {
                guard mayPurchase, !isCheckingAccount, processingProductID == nil,
                      !subscriptions.isPurchasing, !subscriptions.isRestoring else { return }
                processingProductID = product.id
                Task { @MainActor in
                    defer { processingProductID = nil }
                    if await subscriptions.purchase(product, accessToken: accessToken) {
                        await loadServerPlan()
                    }
                }
            } label: {
                HStack(spacing: 8) {
                    if processingProductID == product.id {
                        ProgressView().tint(AppTheme.deepBlack)
                    }
                    Text(processingProductID == product.id
                         ? subscriptions.purchaseProgress ?? "Processing purchase"
                         : "Subscribe — \(product.displayPrice)/\(productPeriod(product))")
                        .font(.headline.bold())
                        .foregroundStyle(AppTheme.deepBlack)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity, minHeight: 48)
                .padding(.horizontal, 12)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .background(mayPurchase || processingProductID == product.id ? AppTheme.gold : AppTheme.softGold)
            .clipShape(RoundedRectangle(cornerRadius: 14))
            .disabled(!mayPurchase)
            if let purchaseBlocker {
                Text(purchaseBlocker)
                    .font(.caption)
                    .foregroundStyle(AppTheme.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityLabel("Purchase unavailable: " + purchaseBlocker)
            }
        }
        .padding()
        .background(AppTheme.cardBlack)
        .overlay {
            RoundedRectangle(cornerRadius: 18)
                .stroke(AppTheme.gold.opacity(0.35), lineWidth: 1)
        }
        .clipShape(RoundedRectangle(cornerRadius: 18))
    }

    private func productTitle(_ product: Product) -> String {
        switch product.subscription?.subscriptionPeriod.unit {
        case .month: return "Gold Monthly"
        case .year: return "Gold Yearly"
        default: return product.displayName
        }
    }

    private func productPeriod(_ product: Product) -> String {
        switch product.subscription?.subscriptionPeriod.unit {
        case .month: return "month"
        case .year: return "year"
        default: return "subscription period"
        }
    }

    private func monitorPurchaseReadiness(generation: UInt64) async {
        var cadence = AppleEntitlementPolicy.ReadinessCadence()
        let clock = ContinuousClock()
        while !Task.isCancelled, readinessSession == generation {
            if isCheckingAccount || subscriptions.isPurchasing || subscriptions.isRestoring || processingProductID != nil {
                do { try await clock.sleep(for: .seconds(2)) } catch { return }
                continue
            }
            let started = clock.now
            await verifyPurchaseReadiness(readinessOnly: true)
            guard !Task.isCancelled, readinessSession == generation else { return }
            let delay = cadence.nextDelay(transientFailure: profileFailureIsTransient
                                          || subscriptions.readinessFailureIsTransient)
            let deadline = delay == AppleEntitlementPolicy.ReadinessCadence.interval
                ? started.advanced(by: delay) : clock.now.advanced(by: delay)
            do { try await clock.sleep(until: deadline) } catch { return }
        }
    }

    private func verifyPurchaseReadiness(readinessOnly: Bool = false) async {
        guard !Task.isCancelled, !isCheckingAccount,
              !subscriptions.isPurchasing, !subscriptions.isRestoring else { return }
        isCheckingAccount = true
        defer { isCheckingAccount = false }
        let generation = AuthSessionCoordinator.shared.sessionGeneration
        await subscriptions.syncEntitlementsWithServer(accessToken: accessToken, readinessOnly: readinessOnly, explicitRetry: !readinessOnly)
        guard !Task.isCancelled, AuthSessionCoordinator.shared.isCurrentSession(generation) else { return }
        await loadServerPlan()
    }

    private func loadServerPlan() async {
        guard let accessToken, !accessToken.isEmpty else { account.fail(); return }
        let generation = AuthSessionCoordinator.shared.sessionGeneration
        profileFailureIsTransient = false
        account.begin()
        subscriptions.recordProfileCheck("started")
        do {
            serverPlanError = nil

            let user = try await AppRefreshCoordinator.shared
                .revalidateProfile(
                    accessToken: accessToken,
                    trigger: "subscription-sync"
                )
            guard AuthSessionCoordinator.shared.isCurrentSession(generation) else { return }
            try account.accept(plan: user.plan, gold: user.isGold, admin: user.isAdmin,
                               secret: user.isSecret, banned: user.isBanned)
            verifiedAccountGeneration = generation
            subscriptions.recordProfileCheck("verified")
        } catch {
            guard AuthSessionCoordinator.shared.isCurrentSession(generation) else { return }
            account.fail()
            profileFailureIsTransient = AppleEntitlementPolicy.CheckFailure.classify(error).isTransient
            subscriptions.recordProfileCheck("unavailable")
            serverPlanError = "Could not verify server plan."
        }
    }
}

private struct PrivacyNoticeView: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        AppBackground {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text("Privacy Notice")
                        .font(.largeTitle.bold())

                    Text(
                        "ChaseINGreen uses account identity, subscription status, watchlists, broker connection metadata, trades, positions, and app activity to provide the features you request. Broker passwords and private session credentials are not displayed to other users. Trading and journal data may be used to calculate your analytics and improve your in-app decision support. ChaseINGreen does not sell personal data."
                    )

                    Text(
                        "Broker connections and market-data providers remain governed by their own terms and privacy practices. You may disconnect a broker from the app. Account deletion and support requests are handled through the app's account controls and support channel."
                    )

                }
                .padding()
            }
        }
        .navigationTitle("Privacy")
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Done") { dismiss() }
            }
        }
    }
}

#Preview {
    SubscriptionPaywallView(accessToken: nil)
}
