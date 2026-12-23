# Sky TTS
<img src="Resources/AppIcon/SkyTTS-1024.png" alt="Sky TTS logo" width="128">

Sky TTS is a native macOS app that reads Skydive’s on-screen visual responses aloud while Skydive continues to run. You choose a screen rectangle. The app captures that area, recognizes text with Vision, and speaks stable new text with `AVSpeechSynthesizer`.

## Status

The app builds and the core unit tests pass. On the current unchanged `dist/SkyTTS.app`, a first smoke test failed after an earlier Settings toggle, then a retest succeeded after that exact bundle was added and enabled. A future ad-hoc rebuild may need Screen Recording reauthorization. The cause of the first failure was not independently verified beyond the observed Settings and smoke-test sequence.

Sky TTS does **not** inspect, hook, or reverse-engineer Skydive. It only reads pixels inside the rectangle you select. Capture, OCR, and speech stay on this Mac. The app has no networking code and does not upload images or recognized text.

## Requirements

- macOS 15 or later
- An already-installed Xcode / Swift toolchain (`swift`, and optionally `codesign`)
- Screen Recording permission, granted by you in macOS

This project does not install software, download packages, or change system settings.

## Setup

1. Open a terminal in this folder (`sky-tts`).
2. Confirm the toolchain is available:

```bash
swift --version
```

3. No third-party dependencies are required. Do not run a package installer for this app.

## Build and run

Build the app bundle, then launch it:

```bash
chmod +x Scripts/build-app.sh
./Scripts/build-app.sh debug
open dist/SkyTTS.app
```

Release build:

```bash
./Scripts/build-app.sh release
open dist/SkyTTS.app
```

Always launch `dist/SkyTTS.app`, not the raw SwiftPM binary in `.build/`. macOS attributes Screen Recording permission to an app bundle. The app build copies the executable, `Resources/Info.plist`, and the existing `Resources/AppIcon.icns` into `dist/SkyTTS.app`, and ad-hoc signs the bundle when `codesign` is available. It does not regenerate or delete the local iconset or preview files. Signing does not grant permission.

The app icon is original artwork: a pale macOS tile, cyan sky glow, and a navy microphone. It is intentionally similar in spirit to a sky-themed companion app, and the microphone keeps Sky TTS distinguishable. Rebuild it with `./Scripts/build-icon.sh`. The source renderer is `Scripts/render-icon.swift`; the 1024 px master is `Resources/AppIcon/SkyTTS-1024.png`.

Useful commands:

| Command | Purpose |
| --- | --- |
| `swift build` | Compile the app and core library |
| `swift test` | Run automated unit tests |
| `./Scripts/build-icon.sh` | Regenerate the PNG master and `AppIcon.icns` |
| `./Scripts/build-app.sh debug` | Create `dist/SkyTTS.app` |
| `./Scripts/verify-icon.sh` | Check that the built bundle contains the icon |
| `./Scripts/diagnose-signing.sh` | Print bundle ID, cdhash, and designated requirement |
| `open dist/SkyTTS.app` | Launch the GUI |

## Permissions

Screen capture requires **Screen Recording**. Sky TTS first checks `CGPreflightScreenCaptureAccess` and shows the bundle identifier and path so you can match the running app to the System Settings entry.

- **Request Access** calls `CGRequestScreenCaptureAccess`. That only asks macOS to show the system prompt. You must approve it.
- If the prompt does not appear, or access was denied earlier, enable the current **dist/SkyTTS.app** yourself in **System Settings → Privacy & Security → Screen Recording**, then return to the app.
- The permission indicator refreshes about every 1.5 seconds.
- **Start** no longer stops solely because preflight is false. Start asks ScreenCaptureKit directly. If capture works, the indicator turns granted for that launch. If ScreenCaptureKit also denies access, status returns to permission needed.
- This project does not run `tccutil`, edit TCC, query unrelated TCC rows, or change System Settings.

Sky TTS does not grant permissions and does not open or edit System Settings for you. It does not request microphone, camera, accessibility, or network access. Speech uses the system voices already installed on the Mac.

### Verified signing and identity findings

These were checked locally on the rebuilt `dist/SkyTTS.app`:

- Bundle identifier is `local.skytts.app`.
- The bundle is ad-hoc signed. `codesign` reports `Signature=adhoc` and no Team ID.
- The designated requirement is the binary cdhash, not a certificate identity.
- Measured cdhashes from successive local rebuilds differed. Those values are build-specific and become stale after the next rebuild, so they are not published here.
- The permission indicator uses `CGPreflightScreenCaptureAccess()` for the current process.
- First manual smoke test on the current rebuilt `dist/SkyTTS.app`, after an earlier Settings entry had been toggled on: the indicator said Screen Recording not granted. After selecting visible neutral text and pressing **Start**, status became **Screen Recording permission needed** and **Not running**. No text was recognized or spoken. The app was then quit.
- Follow-up retest on the same unchanged bundle: the old Settings entry was removed and this exact `dist/SkyTTS.app` was added and showed enabled. On launch, preflight reported granted. Selecting neutral ChatGPT help text and pressing **Start** produced **Capturing**, recognized text, **Speaking**, matching **Last spoken** text, and audible speech. **Stop** returned **Stopped** / **Not running**, and the app was quit.

### Remaining permission caveat

- A future ad-hoc rebuild may need Screen Recording reauthorization. That is an operational caveat, not a verified explanation of the first failed smoke test.
- Diagnosis did not query the TCC database and does not assert a specific system cause for the first failure.

## Use

1. Launch `dist/SkyTTS.app`.
2. Grant Screen Recording if the Permissions section says it is not granted.
3. Click **Select Area**. Each display shows a dim overlay. Drag a rectangle around Skydive’s response text only. The selection is kept on the display where the drag started and must be at least 20 × 20 points. Press **Esc** to cancel.
4. Confirm the capture-area readout (display ID and rectangle) and the green border around the selection.
5. Click **Start**. Status changes among **Capturing**, **Recognizing text**, and **Speaking**.
6. Choose a voice and move the rate slider as needed. Changes apply to the next spoken utterance.
7. Click **Stop** to end capture and interrupt speech.
8. Click **Reselect Area** if the response moves, the window layout changes, or displays are rearranged. Reselecting stops an active capture session.

The **Latest local text** panel shows the most recent OCR result and the last spoken phrase. That text stays in the app UI on this Mac.

### What gets spoken

Capture runs about every 0.4 seconds on the selected area.

- OCR text is normalized (whitespace collapsed, blank lines removed).
- A string shorter than 2 characters is treated as empty noise.
- Text must match exactly, after normalization, for **two** consecutive reads before it is considered stable.
- A stable string is spoken only when it is new.
- The same response is not spoken again while it remains on screen.
- After a response has been spoken, small OCR jitter of that same response is ignored.
- If the response grows and the new stable text extends the previous text, only the new suffix is spoken.
- If the response changes to different text, the new text is spoken in full.
- If the area stays empty for **three** consecutive reads, speech stops and history resets. A later identical response can then be spoken again.
- **Start** also resets history, so the text currently in the rectangle can be spoken once it is stable.

Sky TTS windows are excluded from capture when the app is launched as `SkyTTS.app`, so the control window and green border are less likely to be read aloud. Other apps’ text inside the rectangle can still be spoken.

## Architecture

The package has two Swift targets plus tests:

```
Sources/SkyTTSCore/          Testable logic with no UI or capture
Sources/SkyTTS/              macOS app: selection, capture, OCR, speech, UI
Tests/SkyTTSCoreTests/       Unit tests for core logic
Resources/Info.plist         Bundle ID local.skytts.app, icon name, Screen Recording usage text
Resources/AppIcon.icns       App bundle icon
Resources/AppIcon/           1024 px master PNG
Scripts/render-icon.swift    Original icon renderer
Scripts/build-icon.sh        Regenerates the iconset and .icns
Scripts/build-app.sh         Builds dist/SkyTTS.app
Scripts/verify-icon.sh       Checks icon integration in the built bundle
```

Runtime flow:

1. **Area selection** (`AreaSelector`) puts a borderless overlay on every `NSScreen`. The chosen rectangle is stored in AppKit global coordinates with the display ID from `NSScreenNumber`.
2. **Capture** (`ScreenCapturer`) uses ScreenCaptureKit. It converts the rectangle into display-local coordinates, crops with `SCStreamConfiguration.sourceRect`, excludes Sky TTS windows, and takes a still image with `SCScreenshotManager`.
3. **OCR** (`OCRService`) runs `VNRecognizeTextRequest` at the accurate level, with language correction and automatic language detection. Recognized lines are sorted top-to-bottom, then left-to-right.
4. **Deduplication** (`SpeechDeduplicator` in `SkyTTSCore`) decides whether to speak, stay silent, or treat the area as cleared.
5. **Speech** (`SpeechService`) uses `AVSpeechSynthesizer`. A new utterance stops any current speech first.
6. **UI** (`ContentView` / `AppModel`) shows permission state, selected area, Start/Stop, capture status, voice, and rate.

`SkyTTSCore` holds normalization, near-duplicate comparison, speech deduplication, and multi-display coordinate math so those rules can be tested without capturing the screen.

## Multi-display coordinates

macOS uses two coordinate spaces:

- **AppKit** (`NSScreen`, mouse selection): origin at the bottom-left of the primary display, Y upward. Secondary displays can have negative X or Y above the primary height.
- **ScreenCaptureKit / Core Graphics**: origin at the top-left of the primary display, Y downward.

Sky TTS stores the selection in AppKit global coordinates, converts it with the primary display height, then subtracts the captured display’s frame to get `sourceRect`. Pixel width and height use that display’s backing scale factor.

The drag is clamped to one display. Capture does not span monitors. After you rearrange, add, or remove displays, reselect the area. If the stored display ID is missing, capture falls back to another available display and may read the wrong region until you reselect.

## Tests

### Automated verification

From this folder:

```bash
swift test
```

These tests do **not** capture the screen, speak audio, or need Screen Recording permission. They cover:

- Speech deduplication: stability, no repeat of the same response, flicker, changed text, growing suffixes, cleared text, near-duplicate jitter, whitespace normalization, short noise, and reset
- Text normalization
- Near-duplicate comparison
- Multi-display coordinate conversion, clamping, Retina pixel size, and minimum selection size

A successful `swift build` or `./Scripts/build-app.sh` shows that the app target compiles and that the icon is copied into the bundle. `./Scripts/verify-icon.sh` checks the source PNG size, `CFBundleIconFile`, and the bundled `.icns`. Those checks are still not a live capture test.

### Manual testing

These checks need a person, the GUI, and usually Screen Recording permission. They are **not** covered by `swift test`:

1. Launch `dist/SkyTTS.app` and confirm the window, status, permission indicator, and Dock/Finder icon appear.
2. Confirm **Start** without permission reports that Screen Recording is needed.
3. Grant Screen Recording yourself, then confirm the indicator turns to granted.
4. Select an area on the primary display and on a secondary display if you have one. Confirm the green border matches the drag and that Esc cancels.
5. Put Skydive’s response in the rectangle, click **Start**, and confirm new stable text is spoken once.
6. Leave the same response on screen and confirm it is not spoken repeatedly.
7. Change the response and confirm the new text is spoken.
8. Clear the response and confirm speech history resets.
9. Change voice and rate, then confirm the next utterance uses them.
10. Click **Stop** and confirm capture and speech end.
11. Confirm Skydive continues to operate normally while Sky TTS is running.
12. Confirm the latest recognized text appears only in the Sky TTS window.

A manual session already confirmed one live path on an earlier build: after Screen Recording was granted, selecting a visible text region produced recognized text and audible speech, then capture was stopped and Sky TTS was quit. That session did not exhaust the remaining checklist items, including multi-display selection, repeat suppression, suffix growth, cleared-text reset, and voice/rate changes.

On the current rebuilt `dist/SkyTTS.app`, the first smoke test failed: the indicator said not granted, **Start** ended at **Screen Recording permission needed** / **Not running**, and no text was recognized or spoken. After the old Settings entry was removed and this exact bundle was added and enabled, a retest on the same unchanged app succeeded: preflight reported granted, **Start** captured and spoke neutral help text, **Last spoken** matched, and **Stop** ended the session. Remaining checklist items such as multi-display selection, repeat suppression, suffix growth, cleared-text reset, and voice/rate changes were not part of that retest.

Live OCR accuracy, real multi-display capture, and spoken audio can only be judged manually.

## Troubleshooting

**`swift` is not found**  
Install or select Xcode command-line tools using your normal Mac setup. This project will not install them.

**The app builds, but Start never captures**  
Launch `dist/SkyTTS.app`. A raw `.build/.../SkyTTS` binary may not appear as Sky TTS in Screen Recording settings.

**Screen Recording stays “not granted” after a rebuild**  
This local app is ad-hoc signed. On the current bundle, a first smoke test failed after an earlier Settings toggle, and a later retest succeeded after the old entry was removed and this exact `dist/SkyTTS.app` was added and enabled. If a future rebuild shows not granted, do not assume an older Settings row authorizes the new binary. You can remove the old SkyTTS.app entry, add the current bundle, enable it, then quit and reopen that same app. The project will not reset TCC or change those settings. A future ad-hoc rebuild may need that reauthorization. Inspect signing with `./Scripts/diagnose-signing.sh`.

**Status says “Select an area to capture”**  
Choose a rectangle at least 20 × 20 points. A tiny or cancelled drag is discarded.

**Wrong content is spoken, or the border is on the wrong display**  
Reselect the area. After display rearrangement, the stored rectangle can point at the wrong place. Tighten the rectangle so it contains only the response.

**Nothing is spoken**  
Confirm capture is running, the recognized-text panel is updating, and the text stays unchanged long enough to become stable. Very short strings are ignored. Also check system volume and the selected voice.

**The same sentence is spoken again**  
That happens after **Start**, after the area stays empty long enough to reset, or when OCR changes the text enough that it no longer looks like the previous response.

**Speech is delayed**  
The app waits for two matching OCR reads and captures about every 0.4 seconds. Fast-changing or animated text may never stabilize.

**Wrong region after unplugging or rearranging a display**  
Stop, reselect the area on a display that is still connected, and start again. If the original display ID is gone, capture may fall back to another display until you reselect.

**Gatekeeper or “unidentified developer” warning**  
This is a local ad-hoc signed build. Open it from Finder with your usual local-app approval if macOS blocks the first launch. That approval is yours to give; the project does not change Gatekeeper settings.

## Privacy

- Screen images are captured only from the selected rectangle, kept in memory for OCR, and discarded.
- Recognized text is used for local deduplication, on-screen display in Sky TTS, and speech.
- The app does not write capture images or transcripts to disk as part of normal operation.
- The app does not use the network, analytics, or remote OCR/TTS services.
- Sky TTS does not read Skydive files, processes, or private APIs.

## OCR limitations

Vision OCR is best-effort. Expect mistakes in real use:

- Small, thin, low-contrast, animated, blurred, or decorative text is often misread.
- Punctuation, capitalization, and similar glyphs (`I` / `l`, `0` / `O`) can be wrong.
- Fast-updating text may be delayed until it stabilizes, or skipped if it never settles.
- Vision may drop fragments or join lines in an unexpected order in complex layouts.
- Anything inside the selected rectangle can be spoken, including unrelated labels, timestamps, buttons, or another window.
- Overlapping windows, transparency, video, and dark or busy backgrounds reduce accuracy.
- Automatic language detection can fail on mixed or uncommon languages.
- The stability filter reduces chatter, but it cannot correct a consistently wrong OCR reading.

For better results, select a tight rectangle around still, high-contrast response text, keep that text large on screen, and reselect if Skydive’s layout changes.

## Project layout

| Path | Role |
| --- | --- |
| `Package.swift` | SwiftPM package for macOS 15+ |
| `Sources/SkyTTS/` | App UI and macOS capture/OCR/speech |
| `Sources/SkyTTSCore/` | Deduplication and coordinate math |
| `Tests/SkyTTSCoreTests/` | Automated unit tests |
| `Resources/Info.plist` | App bundle metadata, including `CFBundleIconFile` |
| `Resources/AppIcon.icns` | macOS app icon |
| `Resources/AppIcon/SkyTTS-1024.png` | 1024 px icon master |
| `Scripts/render-icon.swift` | Original icon source renderer |
| `Scripts/build-icon.sh` | Reproducible icon build |
| `Scripts/build-app.sh` | App bundle build |
| `Scripts/verify-icon.sh` | Icon integration check |
| `Scripts/diagnose-signing.sh` | Local signing and bundle-identity check |
| `dist/SkyTTS.app` | Built application (created by the build script) |

Local-only files such as `.build/`, `dist/`, `.tmp-icon-ref/`, generated iconsets, and `Resources/AppIcon/preview-*.png` are kept on disk when present and excluded from the public repository by `.gitignore`.
