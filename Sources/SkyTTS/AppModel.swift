import AppKit
import AVFoundation
import Combine
import Foundation
import SkyTTSCore

@MainActor
final class AppModel: ObservableObject {
    @Published var status: CaptureStatus = .idle
    @Published var selectedRegion: SelectedRegion?
    @Published var lastRecognizedText: String = ""
    @Published var lastSpokenText: String = ""
    @Published var permissionGranted: Bool = ScreenRecordingPermission.isGranted
    @Published var voices: [AVSpeechSynthesisVoice] = []
    @Published var selectedVoiceIdentifier: String = ""
    @Published var speechRate: Float = AVSpeechUtteranceDefaultSpeechRate
    @Published var isRunning: Bool = false

    let minimumRate = AVSpeechUtteranceMinimumSpeechRate
    let maximumRate = AVSpeechUtteranceMaximumSpeechRate

    private let speech = SpeechService()
    private let areaSelector = AreaSelector()
    private let highlight = RegionHighlightController()
    private var deduplicator = SpeechDeduplicator()
    private var captureTask: Task<Void, Never>?
    private var permissionTimer: Timer?

    init() {
        voices = speech.availableVoices
        selectedVoiceIdentifier = preferredVoiceIdentifier()
        speech.onSpeakingChanged = { [weak self] speaking in
            guard let self, self.isRunning else { return }
            if speaking {
                self.status = .speaking
            } else if self.status == .speaking {
                self.status = .capturing
            }
        }
        refreshPermission()
        permissionTimer = Timer.scheduledTimer(withTimeInterval: 1.5, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.refreshPermission()
            }
        }
    }

    var selectedAreaDescription: String {
        guard let region = selectedRegion else {
            return "No area selected"
        }
        let rect = region.appKitGlobalRect
        return String(
            format: "Display %u  •  x %.0f  y %.0f  •  %.0f × %.0f pt",
            region.displayID,
            rect.origin.x,
            rect.origin.y,
            rect.width,
            rect.height
        )
    }

    func refreshPermission() {
        permissionGranted = ScreenRecordingPermission.isGranted
        if isRunning && !permissionGranted {
            stop(reason: .needsScreenRecordingPermission)
        }
    }

    func requestPermission() {
        _ = ScreenRecordingPermission.requestFromSystem()
        refreshPermission()
        if !permissionGranted {
            status = .needsScreenRecordingPermission
        }
    }

    func selectArea() {
        if isRunning {
            stop(reason: .stopped)
        }
        status = .selectingArea
        highlight.hide()
        areaSelector.begin { [weak self] region in
            guard let self else { return }
            if let region {
                self.selectedRegion = region
                self.highlight.show(region: region)
                self.status = .idle
            } else if self.selectedRegion != nil {
                self.highlight.show(region: self.selectedRegion!)
                self.status = .idle
            } else {
                self.status = .needsArea
            }
        }
    }

    func start() {
        refreshPermission()
        guard permissionGranted else {
            status = .needsScreenRecordingPermission
            return
        }
        guard selectedRegion != nil else {
            status = .needsArea
            return
        }

        stopCaptureLoop()
        deduplicator.reset()
        lastRecognizedText = ""
        lastSpokenText = ""
        isRunning = true
        status = .capturing
        if let selectedRegion {
            highlight.show(region: selectedRegion)
        }

        captureTask = Task { [weak self] in
            await self?.runCaptureLoop()
        }
    }

    func stop() {
        stop(reason: .stopped)
    }

    private func stop(reason: CaptureStatus) {
        isRunning = false
        stopCaptureLoop()
        speech.stop()
        status = reason
    }

    private func stopCaptureLoop() {
        captureTask?.cancel()
        captureTask = nil
    }

    private func runCaptureLoop() async {
        while !Task.isCancelled && isRunning {
            guard let region = selectedRegion else {
                status = .needsArea
                isRunning = false
                return
            }

            do {
                status = speech.isSpeaking ? .speaking : .capturing
                let image = try await ScreenCapturer.capture(region: region)
                if Task.isCancelled || !isRunning { return }

                status = speech.isSpeaking ? .speaking : .recognizing
                let text = try await recognizeOffMain(image)
                if Task.isCancelled || !isRunning { return }

                lastRecognizedText = text
                applyDedup(text)
            } catch {
                if Task.isCancelled || !isRunning { return }
                status = .error(error.localizedDescription)
                isRunning = false
                speech.stop()
                return
            }

            try? await Task.sleep(nanoseconds: 400_000_000)
        }
    }

    private func recognizeOffMain(_ image: CGImage) async throws -> String {
        try await Task.detached(priority: .userInitiated) {
            try OCRService.recognizeText(in: image)
        }.value
    }

    private func applyDedup(_ text: String) {
        switch deduplicator.ingest(text) {
        case .none:
            if !speech.isSpeaking {
                status = .capturing
            }
        case .cleared:
            speech.stop()
            lastSpokenText = ""
            status = .capturing
        case .speak(let utterance):
            lastSpokenText = utterance
            speech.speak(utterance, voiceIdentifier: selectedVoiceIdentifier, rate: speechRate)
            status = .speaking
        }
    }

    private func preferredVoiceIdentifier() -> String {
        if let match = voices.first(where: { $0.language.hasPrefix("en") && $0.quality == .enhanced }) {
            return match.identifier
        }
        if let match = voices.first(where: { $0.language.hasPrefix(Locale.current.language.languageCode?.identifier ?? "en") }) {
            return match.identifier
        }
        return voices.first?.identifier ?? ""
    }
}
