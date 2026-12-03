import AVFoundation

/// Optional on-device English/Chinese voice prompts requested by the game when its
/// bundled voice track is unavailable. Uses system voices only; nothing leaves the device.
@MainActor
final class NarrationVoice {
    private static let supportedLanguages: Set<String> = ["en-US", "zh-CN", "zh-TW"]
    private var synthesizer: AVSpeechSynthesizer?

    func speak(_ text: String, language: String) {
        guard text.utf8.count <= 1_024,
              Self.supportedLanguages.contains(language) else { return }
        let line = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !line.isEmpty, line.count <= 280,
              let voice = AVSpeechSynthesisVoice.speechVoices()
                .filter({ $0.language == language && !$0.voiceTraits.contains(.isPersonalVoice)
                    && !$0.voiceTraits.contains(.isNoveltyVoice) })
                .max(by: { $0.quality.rawValue < $1.quality.rawValue }) else { return }

        let speech = synthesizer ?? AVSpeechSynthesizer()
        speech.usesApplicationAudioSession = false
        synthesizer = speech
        stop()
        let utterance = AVSpeechUtterance(string: line)
        utterance.voice = voice
        utterance.rate = AVSpeechUtteranceDefaultSpeechRate * 0.91
        utterance.volume = 0.78
        speech.speak(utterance)
    }

    func stop() {
        synthesizer?.stopSpeaking(at: .immediate)
    }
}
