import XCTest
@testable import SkyTTSCore

final class TextNormalizerTests: XCTestCase {
    func testCollapsesWhitespaceAndBlankLines() {
        let input = "  Hello \n\n  Skydive\tresponse  "
        XCTAssertEqual(TextNormalizer.normalize(input), "Hello Skydive response")
    }

    func testEmptyAndWhitespaceBecomeEmpty() {
        XCTAssertEqual(TextNormalizer.normalize("   \n\t  "), "")
    }
}
