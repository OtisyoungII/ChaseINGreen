import XCTest
@testable import ChaseINGreenAuthorization

final class AccountAliasPresentationTests: XCTestCase {
    func testDraftNeverUsesProviderNameOrNativeNumber() {
        XCTAssertEqual(AccountAliasPresentation.draft(nil), "")
        XCTAssertEqual(AccountAliasPresentation.draft("  "), "")
        XCTAssertEqual(AccountAliasPresentation.draft(" Aqua Evaluation "), "Aqua Evaluation")
    }
    func testSavedNicknameAlwaysWinsPresentation() {
        for provider in ["313348", "Provider personal name", "Renamed by provider"] {
            XCTAssertEqual(AccountAliasPresentation.title(alias: "Trading", providerName: provider), "Trading")
        }
    }
    func testDuplicateNamesRemainDisambiguatedByAccountIdentity() {
        XCTAssertNotEqual(AccountAliasPresentation.preview("Evaluation", nativeID: "313348"),
                          AccountAliasPresentation.preview("Evaluation", nativeID: "313349"))
    }
    func testValidationAndPreviewDoNotManufactureSavedName() {
        for invalid in ["", "   ", String(repeating: "a", count: 81), "name\nother"] {
            XCTAssertFalse(AccountAliasPresentation.valid(invalid))
        }
        XCTAssertTrue(AccountAliasPresentation.valid("Aqua Savings"))
        XCTAssertEqual(AccountAliasPresentation.preview("", nativeID: "313348"), "Your account name · Aqua Funding · …3348")
    }
}
