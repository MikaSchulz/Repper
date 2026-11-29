import AVFoundation
import Foundation
#if canImport(UIKit)
import UIKit
#endif

extension AVSpeechSynthesisVoice {

    /// The language the count is spoken in: the one the app is showing, "de" or "en".
    ///
    /// Taken from the bundle rather than from the phone's language list, so the voice
    /// always matches the screen. A phone set to French gets the English app, and with
    /// it an English count, rather than a French number next to English labels.
    static var countLanguage: String {
        Bundle.main.preferredLocalizations.first.map { String($0.prefix(2)) } ?? "en"
    }

    /// The accent ranked first for that language: the phone's own when it speaks the
    /// app's language and a voice exists for it (a British phone gets British English),
    /// otherwise Germany for German and the US for English. An English phone set to the
    /// German region reports "en-DE", which no voice speaks.
    static var countDialect: String {
        let own = currentLanguageCode()
        if own.hasPrefix(countLanguage + "-"),
           speechVoices().contains(where: { $0.language == own }) {
            return own
        }
        return countLanguage == "de" ? "de-DE" : "en-US"
    }

    /// The best installed voice for the app's language.
    ///
    /// `AVSpeechSynthesisVoice(language:)` would hand back the compact voice, which reads
    /// a bare number like a parking machine. A phone whose owner downloaded an enhanced
    /// or premium voice has one that sounds like a person, so the pick is made from what
    /// is installed rather than named outright. Read fresh on every call rather than
    /// cached: voices are downloaded in the system settings while this app sits in the
    /// background. The novelty voices (Bells, Bubbles, Bad News) never qualify: English
    /// ships a dozen of them, and none of them is anyone's idea of a training partner.
    static var countVoice: AVSpeechSynthesisVoice? {
        let dialect = countDialect
        return speechVoices()
            .filter { $0.language.hasPrefix(countLanguage)
                      && !$0.voiceTraits.contains(.isNoveltyVoice) }
            .max {
                let (left, right) = (rank($0, dialect), rank($1, dialect))
                return left == right ? $0.name > $1.name : left < right
            }
    }

    /// Higher is better: quality first, then the expected accent over the others
    /// (Austrian or Swiss German, Australian or Irish English), then the plain system
    /// voice over the Eloquence cartoons (Grandma, Rocko), which rank as the same
    /// quality and would otherwise win ties by luck.
    private static func rank(_ voice: AVSpeechSynthesisVoice,
                             _ dialect: String) -> (Int, Int, Int) {
        (voice.quality.rawValue,
         voice.language == dialect ? 1 : 0,
         voice.identifier.contains(".eloquence.") ? 0 : 1)
    }
}

/// Tells the lifter a repetition was counted without them having to look at the screen.
///
/// Two reasons this matters beyond convenience. Mid-set the phone is on the weight stack
/// or in a hand that is busy, so the number on screen is unread. And during a measurement
/// run, feeling the detector's answer against your own sense of the repetition is the
/// only way to notice a miscount while it is still happening.
@MainActor
final class Feedback {

    var vibrate = true
    var speak = false

    #if canImport(UIKit)
    private let impact = UIImpactFeedbackGenerator(style: .medium)
    #endif
    private let voice = AVSpeechSynthesizer()
    private var sessionReady = false
    /// Activating the audio session starts the audio hardware, which can take a good
    /// part of a second; on the main thread the screen freezes for that long, and the
    /// system says so in the console. Every activation, deactivation and spoken number
    /// goes through this one serial queue, so none of them can overtake another.
    private let audioQueue = DispatchQueue(label: "Repper.audio-session",
                                           qos: .userInitiated)
    /// The audio session was claimed to play a sample in the settings sheet rather than
    /// for a set, so it is handed back when the sheet closes.
    private var sessionIsForPreview = false
    /// Bumped by every `prepare`, so a release waiting for the last number to finish can
    /// tell that a new set has claimed the voice in the meantime and leave it alone.
    private var claims = 0

    /// Warms up the taptic engine so the first repetition is not the sluggish one, and
    /// claims an audio session that mixes rather than interrupting whatever is playing.
    func prepare() {
        claims += 1
        #if canImport(UIKit)
        impact.prepare()
        #endif
        guard speak else { return }
        claimSession()
        sessionIsForPreview = false
    }

    func release() {
        silence()
        guard sessionReady else { return }
        sessionReady = false
        sessionIsForPreview = false
        audioQueue.async {
            try? AVAudioSession.sharedInstance().setActive(false, options:
                                                            .notifyOthersOnDeactivation)
        }
    }

    /// The set has ended: let the last number be heard, then hand the session back.
    ///
    /// Stop confirms the repetition finished just before it, and that number is on its
    /// way through the audio queue when Stop returns. `release` would cut it off, so
    /// this one queues behind it and waits for the voice to fall silent.
    func finish() {
        let claim = claims
        audioQueue.async { [weak self] in
            DispatchQueue.main.async {
                MainActor.assumeIsolated { self?.releaseWhenQuiet(claim, tries: 15) }
            }
        }
    }

    private func releaseWhenQuiet(_ claim: Int, tries: Int) {
        guard claim == claims else { return }             // a new set has started
        if voice.isSpeaking && tries > 0 {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) { [weak self] in
                MainActor.assumeIsolated { self?.releaseWhenQuiet(claim, tries: tries - 1) }
            }
            return
        }
        release()
    }

    /// One confirmed repetition.
    func counted(_ number: Int) {
        #if canImport(UIKit)
        if vibrate {
            impact.impactOccurred()
            impact.prepare()                      // ready for the next one
        }
        #endif
        guard speak else { return }
        prepare()
        announce(number)
    }

    /// A sample count for the settings sheet, so the voice can be heard before a set
    /// rather than during one. Deliberately works with the announcement switched off:
    /// hearing it is how you decide whether to switch it on.
    func speakSample() {
        let claimedNow = !sessionReady
        claimSession()
        if claimedNow, !speak { sessionIsForPreview = true }
        announce(12)
    }

    /// Hands the audio session back if a sample was the only reason it was being held.
    /// Called when the settings sheet closes, so a sample does not leave the app holding
    /// the audio session for the rest of the evening.
    func endPreview() {
        guard sessionIsForPreview else { return }
        release()
    }

    /// Spoken once the audio queue has caught up, so never before an activation still
    /// in flight: ahead of it the number would go out under the default category,
    /// which is silent with the ringer switch off.
    private func announce(_ number: Int) {
        audioQueue.async { [weak self] in
            DispatchQueue.main.async {
                MainActor.assumeIsolated { self?.speakNow(number) }
            }
        }
    }

    private func speakNow(_ number: Int) {
        // Released while this number was on its way: speaking now would make the
        // synthesizer claim the session back after the set has ended.
        guard sessionReady else { return }
        // A fast set can confirm the next repetition before the previous number is
        // finished. The current count is what matters, so the stale one is cut off.
        silence()
        voice.speak(utterance(for: number))
    }

    private func silence() {
        voice.stopSpeaking(at: .immediate)
    }

    private func claimSession() {
        guard !sessionReady else { return }
        sessionReady = true
        audioQueue.async {
            // .playback rather than .ambient: the count has to be audible with the
            // ringer switch off, which is how a phone lives in a gym bag. Mixed with
            // other apps' audio and not ducking it: the music keeps its volume while a
            // number is spoken over it.
            let session = AVAudioSession.sharedInstance()
            try? session.setCategory(.playback, mode: .spokenAudio,
                                     options: [.mixWithOthers])
            try? session.setActive(true)
        }
    }

    private func utterance(for number: Int) -> AVSpeechUtterance {
        let utterance = AVSpeechUtterance(string: "\(number)")
        utterance.voice = AVSpeechSynthesisVoice.countVoice
            ?? AVSpeechSynthesisVoice(language: AVSpeechSynthesisVoice.countDialect)
        utterance.rate = AVSpeechUtteranceDefaultSpeechRate * 1.15
        return utterance
    }
}
