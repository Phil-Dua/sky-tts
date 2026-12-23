import XCTest
@testable import SkyTTSCore

final class TextSimilarityTests: XCTestCase {
    func testIdenticalStringsAreNearDuplicates() {
        XCTAssertTrue(TextSimilarity.isNearDuplicate("same text", "same text"))
    }

    func testSmallOCRChangeOnLongTextIsNearDuplicate() {
        XCTAssertTrue(
            TextSimilarity.isNearDuplicate(
                "Weather looks good for the jump",
                "Weather looks good for the jump."
            )
        )
    }

    func testDifferentResponsesAreNotNearDuplicates() {
        XCTAssertFalse(
            TextSimilarity.isNearDuplicate(
                "First answer from Skydive",
                "Second answer from Skydive"
            )
        )
    }
}
