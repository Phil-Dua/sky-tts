import XCTest
@testable import SkyTTSCore

final class SpeechDeduplicatorTests: XCTestCase {
    func testDoesNotSpeakUntilTextIsStable() {
        var deduper = SpeechDeduplicator(stabilityCount: 2)

        XCTAssertEqual(deduper.ingest("Hello from Skydive"), .none)
        XCTAssertEqual(deduper.ingest("Hello from Skydive"), .speak("Hello from Skydive"))
    }

    func testDoesNotRepeatTheSameStableResponse() {
        var deduper = SpeechDeduplicator(stabilityCount: 2)

        XCTAssertEqual(deduper.ingest("Same response"), .none)
        XCTAssertEqual(deduper.ingest("Same response"), .speak("Same response"))
        XCTAssertEqual(deduper.ingest("Same response"), .none)
        XCTAssertEqual(deduper.ingest("Same response"), .none)
    }

    func testIgnoresTransientOCRFlicker() {
        var deduper = SpeechDeduplicator(stabilityCount: 2)

        XCTAssertEqual(deduper.ingest("The sky is clear"), .none)
        XCTAssertEqual(deduper.ingest("Completely different flicker"), .none)
        XCTAssertEqual(deduper.ingest("The sky is clear"), .none)
        XCTAssertEqual(deduper.ingest("The sky is clear"), .speak("The sky is clear"))
    }

    func testSpeaksChangedResponse() {
        var deduper = SpeechDeduplicator(stabilityCount: 2)

        _ = deduper.ingest("First answer")
        XCTAssertEqual(deduper.ingest("First answer"), .speak("First answer"))

        XCTAssertEqual(deduper.ingest("Second answer"), .none)
        XCTAssertEqual(deduper.ingest("Second answer"), .speak("Second answer"))
    }

    func testSpeaksOnlyNewSuffixWhenResponseGrows() {
        var deduper = SpeechDeduplicator(stabilityCount: 2)

        _ = deduper.ingest("Line one.")
        XCTAssertEqual(deduper.ingest("Line one."), .speak("Line one."))

        XCTAssertEqual(deduper.ingest("Line one. Line two."), .none)
        XCTAssertEqual(deduper.ingest("Line one. Line two."), .speak("Line two."))
    }

    func testClearedTextResetsSoTheSameResponseCanBeSpokenAgain() {
        var deduper = SpeechDeduplicator(stabilityCount: 2, emptyStabilityCount: 3)

        _ = deduper.ingest("Repeatable reply")
        XCTAssertEqual(deduper.ingest("Repeatable reply"), .speak("Repeatable reply"))

        XCTAssertEqual(deduper.ingest(""), .none)
        XCTAssertEqual(deduper.ingest("   "), .none)
        XCTAssertEqual(deduper.ingest(""), .cleared)

        XCTAssertEqual(deduper.ingest("Repeatable reply"), .none)
        XCTAssertEqual(deduper.ingest("Repeatable reply"), .speak("Repeatable reply"))
    }

    func testDoesNotTreatASingleEmptyFrameAsCleared() {
        var deduper = SpeechDeduplicator(stabilityCount: 2, emptyStabilityCount: 3)

        _ = deduper.ingest("Keep speaking")
        XCTAssertEqual(deduper.ingest("Keep speaking"), .speak("Keep speaking"))
        XCTAssertEqual(deduper.ingest(""), .none)
        XCTAssertEqual(deduper.ingest("Keep speaking"), .none)
        XCTAssertEqual(deduper.ingest("Keep speaking"), .none)
    }

    func testNearDuplicateOCRJitterIsNotSpokenAgain() {
        var deduper = SpeechDeduplicator(stabilityCount: 2)

        _ = deduper.ingest("Weather looks good for the jump")
        XCTAssertEqual(deduper.ingest("Weather looks good for the jump"), .speak("Weather looks good for the jump"))
        XCTAssertEqual(deduper.ingest("Weather looks good for the jump."), .none)
        XCTAssertEqual(deduper.ingest("Weather looks good for the jump."), .none)
    }

    func testNormalizationIgnoresWhitespaceOnlyDifferences() {
        var deduper = SpeechDeduplicator(stabilityCount: 2)

        XCTAssertEqual(deduper.ingest("Hello   world"), .none)
        XCTAssertEqual(deduper.ingest("Hello world\n"), .speak("Hello world"))
        XCTAssertEqual(deduper.ingest("  Hello world  "), .none)
    }

    func testShortNoiseIsIgnored() {
        var deduper = SpeechDeduplicator(stabilityCount: 2, minimumLength: 2)

        XCTAssertEqual(deduper.ingest("I"), .none)
        XCTAssertEqual(deduper.ingest("I"), .none)
        XCTAssertEqual(deduper.ingest(""), .none)
    }

    func testResetClearsSpokenHistory() {
        var deduper = SpeechDeduplicator(stabilityCount: 2)

        _ = deduper.ingest("Reset me")
        XCTAssertEqual(deduper.ingest("Reset me"), .speak("Reset me"))
        deduper.reset()
        XCTAssertEqual(deduper.ingest("Reset me"), .none)
        XCTAssertEqual(deduper.ingest("Reset me"), .speak("Reset me"))
    }
}
