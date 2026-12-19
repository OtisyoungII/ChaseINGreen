import XCTest
@testable import ChaseINGreenAuthorization

final class AquaAPIIntakeTests: XCTestCase {
    private func status(_ state: String, retained: Bool = true) throws -> AquaAPIIntake {
        let data = Data("""
        {"intake_id":"00000000-0000-0000-0000-000000000001","state":"\(state)","updated_at":"2026-11-17T00:00:00Z","credential_retained":\(retained),"observation_active":false,"trade_authorized":false,"capabilities":{}}
        """.utf8)
        return try JSONDecoder().decode(AquaAPIIntake.self, from: data)
    }
    func testOnlyExplicitRecoverableStatesOfferValidation() throws {
        for state in ["RECEIVED", "PROVIDER_UNAVAILABLE", "UNKNOWN_FAILURE", "PERSISTENCE_FAILED", "RECOVERY_REQUIRED"] {
            XCTAssertTrue(try status(state).canValidate)
            XCTAssertFalse(try status(state, retained: false).canValidate)
        }
        for state in ["VALIDATING", "DISCONNECTED", "PROVIDER_AUTH_FAILED", "PERMISSION_FAILED"] {
            XCTAssertFalse(try status(state).canValidate)
        }
    }
    func testBindingDoesNotClaimLiveObservation() throws {
        let value = try status("BOUND", retained: false)
        XCTAssertTrue(value.canValidate)
        XCTAssertFalse(value.observation_active)
        XCTAssertFalse(value.trade_authorized)
        XCTAssertTrue(value.explanation.contains("separate step"))
    }

    func testNamingRequiresBoundCanonicalAndNativeIdentity() throws {
        for state in ["RECEIVED", "BOUND", "DISCONNECTED", "PERMISSION_FAILED"] {
            for canonical in ["null", "\"00000000-0000-0000-0000-000000000002\""] {
                for native in ["", "fixture-account"] {
                    let data = Data("""
                    {"intake_id":"00000000-0000-0000-0000-000000000001","state":"\(state)","canonical_account_id":\(canonical),"native_account_id":"\(native)","updated_at":"2026-11-28T00:00:00Z","credential_retained":false,"observation_active":false,"trade_authorized":false,"capabilities":{}}
                    """.utf8)
                    let row = try JSONDecoder().decode(AquaAPIIntake.self, from: data)
                    XCTAssertEqual(row.canNameAccount, state == "BOUND" && canonical != "null" && !native.isEmpty)
                    XCTAssertNil(row.capabilities.last_provider_validation)
                    XCTAssertFalse(row.trade_authorized)
                }
            }
        }
    }
}

extension AquaAPIIntakeTests {
    func testRetrySeparatesFreshEntryFromSavedValidation() throws {
        for state in ["PROVIDER_AUTH_FAILED", "PERMISSION_FAILED"] {
            XCTAssertTrue(try status(state).canRetry)
            XCTAssertFalse(try status(state).needsFreshIntake)
            XCTAssertTrue(try status(state, retained: false).needsFreshIntake)
            XCTAssertTrue(try status(state, retained: false).canRetry)
        }
        for state in ["VALIDATING", "DISCONNECTED", "REVOKED", "IDENTITY_FAILED"] {
            XCTAssertFalse(try status(state).canRetry)
        }
        let expired = try status("EXPIRED", retained: false)
        XCTAssertTrue(expired.canRetry)
        XCTAssertTrue(expired.needsFreshIntake)
        XCTAssertFalse(expired.canValidate)
        XCTAssertFalse(try status("BOUND").needsFreshIntake)
        XCTAssertFalse(try status("BOUND").verified)
    }
}

extension AquaAPIIntakeTests {
    func testLegacyFailureIsNeverSuccessful() {
        XCTAssertTrue(AquaAPIIntake.failedStatus("HTTP 409: Official Aqua accounts require the account-specific Trader API read path; legacy reconnect is not applicable"))
        XCTAssertTrue(AquaAPIIntake.failedStatus("Operation not confirmed"))
        XCTAssertFalse(AquaAPIIntake.failedStatus("Kraken synchronized 409 holdings."))
    }

    func testProviderReceiptTimeAndCooldownWithoutInventingSuccess() throws {
        let row = try JSONDecoder().decode(AquaAPIIntake.self, from: Data("""
        {"intake_id":"00000000-0000-0000-0000-000000000002","state":"PROVIDER_AUTH_FAILED","updated_at":"2026-12-16T14:00:00Z","credential_retained":true,"observation_active":false,"trade_authorized":false,"capabilities":{"validation_diagnostic":{"timestamp":"2026-12-15T15:00:00Z","stage":"PROVIDER_READ","http_status":401},"retry_after_at":"2099-01-01T00:00:00Z"}}
        """.utf8))
        XCTAssertEqual(row.lastAttempt, "2026-12-15T15:00:00Z")
        XCTAssertNil(row.lastSuccess)
        XCTAssertTrue(row.retryBlocked)
        XCTAssertTrue(row.verificationMessage.contains("401"))
        XCTAssertNil(try status("PROVIDER_AUTH_FAILED").lastAttempt)
    }
}

extension AquaAPIIntakeTests {
    func testOnlyExactRetainedIntakeConfirmsPersistence() throws {
        let row = try status("RECEIVED")
        XCTAssertEqual(AquaAPIIntake.receipt(UUID(), rows: [row]), .absent)
        XCTAssertEqual(AquaAPIIntake.receipt(row.id, rows: [row]), .saved)
        XCTAssertEqual(AquaAPIIntake.receipt(row.id, rows: [row,row]), .conflict)
        XCTAssertEqual(AquaAPIIntake.receipt(row.id, rows: [try status("BOUND")]), .conflict)
        XCTAssertEqual(AquaAPIIntake.receipt(row.id, rows: [try status("DISCONNECTED")]), .inactive)
        XCTAssertEqual(AquaAPIIntake.receipt(row.id, rows: [try status("RECEIVED", retained: false)]), .inactive)
    }
}

extension AquaAPIIntakeTests {
    func testOnlyConfirmedAccountReadDenialShowsDiscoveryGuidance() throws {
        for (stage, resource, code, expected) in [
            ("PROVIDER_READ", "account", 401, true),
            ("PROVIDER_READ", "positions", 401, false),
            ("LOCAL_CREDENTIAL", "account", 401, false),
            ("PROVIDER_READ", "account", 403, false)
        ] {
            let data = Data("""
            {"intake_id":"00000000-0000-0000-0000-000000000003","state":"PROVIDER_AUTH_FAILED",
             "updated_at":"2026-12-17T17:40:18Z","credential_retained":true,"observation_active":false,
             "trade_authorized":false,"capabilities":{"validation_diagnostic":{
             "stage":"\(stage)","resource":"\(resource)","http_status":\(code)}}}
            """.utf8)
            let row = try JSONDecoder().decode(AquaAPIIntake.self, from: data)
            XCTAssertEqual(row.verificationMessage.contains("before account discovery"), expected)
            XCTAssertEqual(row.verificationMessage.contains("No account number"), expected)
            XCTAssertFalse(row.verified)
        }
    }
}

extension AquaAPIIntakeTests {
    func testResetOnlyForUnboundReceipts() throws {
        for state in ["PROVIDER_AUTH_FAILED", "EXPIRED", "PERMISSION_FAILED", "PERSISTENCE_FAILED"] {
            XCTAssertTrue(try status(state, retained: state != "EXPIRED").canResetRegistration)
        }
        for state in ["BOUND", "VALIDATING", "DISCONNECTED", "REVOKED"] {
            XCTAssertFalse(try status(state).canResetRegistration)
        }
    }
    func testDisconnectedHistoryHasNoRetry() throws {
        for login in ["990841","993285"] {
            let data = Data("""
            {"intake_id":"00000000-0000-0000-0000-000000000001","state":"DISCONNECTED","updated_at":"2026-11-17T00:00:00Z","credential_retained":false,"observation_active":false,"trade_authorized":false,"capabilities":{},"native_account_id":"\(login)","canonical_account_id":"00000000-0000-0000-0000-000000000002","connection_id":"00000000-0000-0000-0000-000000000003"}
            """.utf8)
            let row = try JSONDecoder().decode(AquaAPIIntake.self, from: data)
            XCTAssertFalse(row.needsFreshIntake)
            XCTAssertFalse(row.canResetRegistration)
            XCTAssertFalse(row.canRetry)
        }
    }
}
