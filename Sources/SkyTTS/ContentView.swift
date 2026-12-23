import AVFoundation
import SwiftUI

struct ContentView: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            header
            permissionSection
            areaSection
            controls
            voiceSection
            transcriptSection
            limitations
            Spacer(minLength: 0)
        }
        .padding(20)
        .onAppear {
            model.refreshPermission()
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Sky TTS")
                .font(.largeTitle.weight(.semibold))
            Text("Reads Skydive’s on-screen responses aloud from a screen area you choose. Capture, OCR, and speech stay on this Mac.")
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var permissionSection: some View {
        GroupBox("Permissions") {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Circle()
                        .fill(model.permissionGranted ? Color.green : Color.orange)
                        .frame(width: 10, height: 10)
                    Text(model.permissionGranted
                         ? "Screen Recording is granted"
                         : "Screen Recording is not granted")
                    Spacer()
                    Button("Request Access") {
                        model.requestPermission()
                    }
                    .disabled(model.permissionGranted)
                }
                Text(model.bundleIdentityDescription)
                    .font(.caption.monospaced())
                    .textSelection(.enabled)
                Text(model.permissionDetail)
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                Text("macOS requires Screen Recording permission for area capture. Sky TTS never grants this itself. If the system prompt does not appear, enable the current dist/SkyTTS.app in System Settings → Privacy & Security → Screen Recording, then return here. After a rebuild, remove a stale SkyTTS.app row with the minus button and add the current app if the indicator stays off.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(6)
        }
    }

    private var areaSection: some View {
        GroupBox("Capture area") {
            VStack(alignment: .leading, spacing: 8) {
                Text(model.selectedAreaDescription)
                    .font(.body.monospaced())
                Text("Select only the Skydive response region. Anything else inside the rectangle can be read aloud.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                HStack {
                    Button(model.selectedRegion == nil ? "Select Area" : "Reselect Area") {
                        model.selectArea()
                    }
                    Spacer()
                }
            }
            .padding(6)
        }
    }

    private var controls: some View {
        GroupBox("Capture status") {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 8) {
                    Circle()
                        .fill(statusColor)
                        .frame(width: 10, height: 10)
                    Text(model.status.title)
                        .font(.headline)
                    Spacer()
                    Text(model.isRunning ? "Running" : "Not running")
                        .foregroundStyle(.secondary)
                }
                HStack {
                    Button("Start") {
                        model.start()
                    }
                    .keyboardShortcut(.defaultAction)
                    .disabled(model.isRunning)
                    Button("Stop") {
                        model.stop()
                    }
                    .disabled(!model.isRunning && model.status != .selectingArea)
                    Spacer()
                }
            }
            .padding(6)
        }
    }

    private var voiceSection: some View {
        GroupBox("Voice") {
            VStack(alignment: .leading, spacing: 10) {
                Picker("Voice", selection: $model.selectedVoiceIdentifier) {
                    ForEach(model.voices, id: \.identifier) { voice in
                        Text("\(voice.name) (\(voice.language))")
                            .tag(voice.identifier)
                    }
                }
                HStack {
                    Text("Rate")
                    Slider(value: $model.speechRate, in: model.minimumRate...model.maximumRate)
                    Text(String(format: "%.2f", model.speechRate))
                        .font(.body.monospaced())
                        .frame(width: 44, alignment: .trailing)
                }
            }
            .padding(6)
        }
    }

    private var transcriptSection: some View {
        GroupBox("Latest local text") {
            VStack(alignment: .leading, spacing: 8) {
                Text("Recognized")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text(model.lastRecognizedText.isEmpty ? "—" : model.lastRecognizedText)
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Text("Last spoken")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text(model.lastSpokenText.isEmpty ? "—" : model.lastSpokenText)
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(6)
        }
    }

    private var limitations: some View {
        GroupBox("OCR limitations") {
            Text("Vision OCR can misread small, low-contrast, animated, or stylized text, and it may drop punctuation. Sky TTS waits for stable text before speaking, but a changing response can still be delayed or partially misread. Unrelated words inside the selected rectangle will be spoken. Images and recognized text are processed locally and are not uploaded.")
                .font(.callout)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(6)
        }
    }

    private var statusColor: Color {
        switch model.status {
        case .capturing, .recognizing, .speaking:
            return .green
        case .selectingArea:
            return .blue
        case .needsScreenRecordingPermission, .needsArea:
            return .orange
        case .error:
            return .red
        case .idle, .stopped:
            return .secondary
        }
    }
}
