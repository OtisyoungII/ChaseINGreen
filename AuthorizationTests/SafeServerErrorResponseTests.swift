import XCTest
@testable import ChaseINGreenAuthorization

final class SafeServerErrorResponseTests: XCTestCase {
    func testManualQuantityValidationIsActionableWithoutEchoingInput() throws {
        let data = Data(#"{"detail":[{"loc":["body","quantity"],"msg":"Value error, Quantity must be a valid number","input":"private-input","ctx":{"error":"private-context"}}]}"#.utf8)
        let response = try JSONDecoder().decode(SafeServerErrorResponse.self, from: data)
        XCTAssertEqual(response.readableMessage, "Quantity must be a valid number")
        XCTAssertFalse(response.diagnostic(httpStatus: 422).contains("private"))
    }

    func testUnknownValidationMessagesDoNotEchoProviderOrCredentialDetails() throws {
        let data = Data(#"{"detail":[{"msg":"secret-input"}]}"#.utf8)
        let response = try JSONDecoder().decode(SafeServerErrorResponse.self, from: data)
        XCTAssertEqual(response.readableMessage, "Check the required order fields before review.")
    }
    func testDecodesNestedFastAPIAquaErrorAndBuildsSafeDiagnostic() throws {
        let data = Data(#"{"detail":{"status":"login_rejected","headline":"Aqua Funding login was not accepted.","message":"Aqua Funding did not accept the login request.","reason":"upstream_bad_request","upstream_status":400}}"#.utf8)
        let response = try JSONDecoder().decode(SafeServerErrorResponse.self, from: data)
        XCTAssertEqual(response.status, "login_rejected")
        XCTAssertEqual(response.reason, "upstream_bad_request")
        XCTAssertEqual(response.upstreamStatus, 400)
        XCTAssertEqual(response.readableMessage, "Aqua Funding did not accept the login request. (upstream_bad_request)")
        XCTAssertEqual(response.diagnostic(httpStatus: 400), "httpStatus=400 status=login_rejected reason=upstream_bad_request upstreamStatus=400")
    }

    func testDecodesPlainFastAPIDetail() throws {
        let data = Data(#"{"detail":"Request rejected."}"#.utf8)
        let response = try JSONDecoder().decode(SafeServerErrorResponse.self, from: data)
        XCTAssertEqual(response.readableMessage, "Request rejected.")
        XCTAssertNil(response.status)
        XCTAssertNil(response.reason)
        XCTAssertNil(response.upstreamStatus)
    }
}

extension SafeServerErrorResponseTests {
    func testKrakenProviderStageUsesOnlyAllowlistedValues() throws {
        for operation in ["BalanceEx", "private-input"] {
            let raw = #"{"detail":{"sync_status":"PROVIDER_ERROR","message":"private-input","upstream":{"provider":"kraken","operation":"\#(operation)","status_code":429,"error_codes":["private-input"]}}}"#
            let response = try JSONDecoder().decode(SafeServerErrorResponse.self, from: Data(raw.utf8))
            XCTAssertEqual(response.reason, operation == "BalanceEx" ? operation : "unknown stage")
            XCTAssertEqual(response.upstreamStatus, 429)
            XCTAssertFalse((response.readableMessage ?? "").contains("private"))
            XCTAssertFalse(response.diagnostic(httpStatus: 502).contains("private"))
        }
    }
}
