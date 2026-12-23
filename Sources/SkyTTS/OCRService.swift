import CoreGraphics
import Foundation
import Vision

enum OCRService {
    static func recognizeText(in image: CGImage) throws -> String {
        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.usesLanguageCorrection = true
        request.automaticallyDetectsLanguage = true

        let handler = VNImageRequestHandler(cgImage: image, options: [:])
        try handler.perform([request])

        let observations = request.results ?? []
        let lines = observations.compactMap { observation -> (CGRect, String)? in
            guard let candidate = observation.topCandidates(1).first else { return nil }
            let text = candidate.string.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !text.isEmpty else { return nil }
            return (observation.boundingBox, text)
        }
        .sorted { lhs, rhs in
            // Vision boxes use a lower-left origin, so larger midY is higher on screen.
            if abs(lhs.0.midY - rhs.0.midY) > 0.02 {
                return lhs.0.midY > rhs.0.midY
            }
            return lhs.0.minX < rhs.0.minX
        }
        .map(\.1)

        return lines.joined(separator: "\n")
    }
}
