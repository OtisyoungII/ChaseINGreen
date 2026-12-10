import XCTest
@testable import ChaseINGreenAuthorization

final class ManualReviewAdmissionRecoveryTests: XCTestCase {
    private func admission(_ delay: Double = 11) -> NSError {
        NSError(domain: "APIService", code: 429, userInfo: [
            "manual_review_retry": "admission-only", "retry_after_seconds": delay])
    }
    func testOnlyExplicitPreSubmissionAdmissionMayResume() {
        XCTAssertEqual(ManualReviewAdmissionRecovery.delay(for: admission(), attempt: 0, waited: 0), 11)
        for error in [NSError(domain: "APIService", code: 429),
                      NSError(domain: "APIService", code: 409), URLError(.timedOut) as NSError] {
            XCTAssertNil(ManualReviewAdmissionRecovery.delay(for: error, attempt: 0, waited: 0))
        }
        XCTAssertNil(ManualReviewAdmissionRecovery.delay(for: admission(), attempt: 3, waited: 0))
        XCTAssertNil(ManualReviewAdmissionRecovery.delay(for: admission(91), attempt: 0, waited: 0))
        XCTAssertNil(ManualReviewAdmissionRecovery.delay(for: admission(), attempt: 1, waited: 85))
        XCTAssertNil(ManualReviewAdmissionRecovery.delay(for: admission(.nan), attempt: 0, waited: 0))
    }
    func test1913ReviewResumesOnceWithoutSubmission() async throws {
        var reviews = 0
        var sleeps: [Double] = []
        let intent = try await ManualReviewAdmissionRecovery.review(operation: {
            reviews += 1
            if reviews == 1 { throw self.admission() }
            return "prepared-not-submitted"
        }, sleep: { sleeps.append($0) })
        XCTAssertEqual(reviews, 2)
        XCTAssertEqual(sleeps, [11])
        XCTAssertEqual(intent, "prepared-not-submitted")
    }
    func testCancellationWhileWaitingNeverReviewsAgain() async {
        var reviews = 0
        do {
            let _: String = try await ManualReviewAdmissionRecovery.review(operation: {
                reviews += 1
                throw self.admission()
            }, sleep: { _ in throw CancellationError() })
            XCTFail("Expected cancellation")
        } catch { XCTAssertTrue(error is CancellationError) }
        XCTAssertEqual(reviews, 1)
    }
    func testAmbiguousTimeoutDoesNotRetry() async {
        var reviews = 0
        do {
            let _: String = try await ManualReviewAdmissionRecovery.review(operation: {
                reviews += 1
                throw URLError(.timedOut)
            }, sleep: { _ in XCTFail("Must not wait/retry uncertain response") })
            XCTFail("Expected timeout")
        } catch { XCTAssertEqual((error as NSError).code, URLError.timedOut.rawValue) }
        XCTAssertEqual(reviews, 1)
    }
}
