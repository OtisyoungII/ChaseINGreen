import XCTest
@testable import ChaseINGreenAuthorization

final class ManualAuthorizationTests: XCTestCase {
    private let account = UUID(), connection = UUID()
    private func preview(change: (inout [String: Any]) -> Void = { _ in }) throws -> ManualAuthorizationPreview {
        var scope: [String: Any] = ["account_id": account.uuidString, "connection_id": connection.uuidString,
            "native_account_id": "fixture-account", "actions": ["BREAK_EVEN"], "symbols": ["BTCUSD"],
            "target_ids": ["fixture-position"], "duration_minutes": 15, "permission_basis": "OWNER_REPORTED_API_ACCESS",
            "provider_mutation_verified": false, "confirmation_expires_at": "2026-11-29T22:00:00Z"]
        change(&scope)
        return try JSONDecoder().decode(ManualAuthorizationPreview.self, from: JSONSerialization.data(withJSONObject:
            ["authorization_id": "fixture-grant", "evidence_hash": String(repeating: "a", count: 64), "execution_activated": false, "proposal": scope]))
    }
    private func accepts(_ p: ManualAuthorizationPreview) -> Bool {
        p.matches(account: account, connection: connection, target: "fixture-position", symbol: "BTCUSD", action: "BREAK_EVEN")
    }
    func testExactScopeOnly() throws {
        XCTAssertTrue(accepts(try preview()))
        for key in ["account_id", "connection_id"] { XCTAssertFalse(accepts(try preview { $0[key] = UUID().uuidString })) }
        for key in ["actions", "symbols", "target_ids"] { XCTAssertFalse(accepts(try preview { $0[key] = ["another"] })) }
        XCTAssertFalse(accepts(try preview { $0["duration_minutes"] = 60 }))
        XCTAssertFalse(accepts(try preview { $0["provider_mutation_verified"] = true }))
    }
    func testGrantResponseCannotExpandReviewedScopeOrActivate() throws {
        let p = try preview()
        let grant: [String: Any] = ["account_id": account.uuidString, "connection_id": connection.uuidString,
            "authorization_id": p.id, "state": "APPROVED", "expires_at": "2026-11-29T22:15:00Z",
            "actions": p.proposal.actions, "symbols": p.proposal.symbols, "target_ids": p.proposal.target_ids]
        func result(_ g: [String: Any], activated: Bool = false) throws -> ManualAuthorizationResult {
            try JSONDecoder().decode(ManualAuthorizationResult.self, from: JSONSerialization.data(withJSONObject:
                ["grant": g, "execution_activated": activated, "exact_action_confirmation_required": true]))
        }
        XCTAssertTrue(try result(grant).matches(p))
        XCTAssertFalse(try result(grant, activated: true).matches(p))
        var changed = grant; changed["target_ids"] = ["another"]
        XCTAssertFalse(try result(changed).matches(p))
        changed = grant; changed["actions"] = ["ENTRY"]
        XCTAssertFalse(try result(changed).matches(p))
    }
    func testPersistentScopeMustBeExplicitAndAccountBound() throws {
        let p = try preview { s in
            s["scope_type"] = "ACCOUNT"; s["actions"] = ManualAuthorizationPreview.accountActions
            s["symbols"] = [String](); s["target_ids"] = [String]()
        }
        XCTAssertTrue(p.matchesAccount(account: account, connection: connection))
        XCTAssertFalse(p.matchesAccount(account: UUID(), connection: connection))
        XCTAssertFalse(accepts(p))
        XCTAssertFalse(try preview().matchesAccount(account: account, connection: connection))
    }
    func testSavedAccountPermissionReusesScopeButRejectsExpiredOrWrongAccount() throws {
        let fields: [String: Any] = ["account_id": account.uuidString, "connection_id": connection.uuidString,
            "native_account_id": "fixture", "state": "APPROVED", "management_enabled": false, "entry_enabled": false,
            "actions": ["CLOSE_POSITION"], "scope_type": "ACCOUNT", "symbols": [], "target_ids": [],
            "expires_at": "2099-01-01T00:00:00Z"]
        let s = try JSONDecoder().decode(ManualAuthorizationStatus.self, from: JSONSerialization.data(withJSONObject: fields))
        XCTAssertTrue(s.permits(account: account, connection: connection, action: "CLOSE_POSITION", target: "new-position", symbol: "ETHUSD"))
        XCTAssertFalse(s.permits(account: UUID(), connection: connection, action: "CLOSE_POSITION", target: "new-position", symbol: "ETHUSD"))
        XCTAssertFalse(s.permits(account: account, connection: connection, action: "ENTRY", target: "BTCUSD", symbol: "BTCUSD"))
        XCTAssertFalse(s.permits(account: account, connection: connection, action: "CLOSE_POSITION", target: "new-position", symbol: "ETHUSD", now: Date.distantFuture))
    }

    func testReductionOnlyAccountGrantCannotBePresentedAsFullTrading() throws {
        let actions = ["CANCEL_PENDING", "CLOSE_POSITION", "PARTIAL_CLOSE"]
        let p = try preview { s in
            s["scope_type"] = "ACCOUNT"; s["actions"] = actions
            s["symbols"] = [String](); s["target_ids"] = [String]()
        }
        XCTAssertTrue(p.matchesAccount(account: account, connection: connection, actions: actions))
        XCTAssertFalse(p.matchesAccount(account: account, connection: connection))
    }

}
