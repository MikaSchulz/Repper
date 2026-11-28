import AVFoundation
import Foundation
#if canImport(UIKit)
import UIKit
#endif

extension AVSpeechSynthesisVoice {

    /// Every installed German voice, best first.
    ///
    /// Read fresh on every call rather than cached: voices are downloaded in the system
    /// settings, which happens while this app sits in the background, so a list taken at
    /// launch would not offer what was installed five minutes ago.
    static var germanVoices: [AVSpeechSynthesisVoice] {
        speechVoices()
            .filter { $0.language.hasPrefix("de") }
            .sorted {
                let (left, right) = (germanRank($0), germanRank($1))
                return left == right ? $0.name < $1.name : left > right
            }
    }

    /// Higher is better: quality first, then a German rather than an Austrian or Swiss
    /// accent, then the plain system voice over the Eloquence cartoons (Grandma, Rocko),
    /// which rank as the same quality and would otherwise win ties by luck.
    private static func germanRank(_ voice: AVSpeechSynthesisVoice) -> (Int, Int, Int) {
        (voice.quality.rawValue,
         voice.language == "de-DE" ? 1 : 0,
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

    /// Which voice reads the count: `clipsIdentifier` for the pre-rendered recordings,
    /// an `AVSpeechSynthesisVoice` identifier for a system voice, empty for the best
    /// system voice installed. The identifier of a voice that has since been deleted in
    /// the system settings also means that last one -- a stored name must never be able
    /// to silence the count.
    var voiceIdentifier = ""

    /// Not an identifier any voice can have, since those are reverse-DNS.
    static let clipsIdentifier = "clips"

    /// The voice the recordings were made with, or nil when this build carries none.
    var clipVoiceName: String? { clips?.voiceName }

    #if canImport(UIKit)
    private let impact = UIImpactFeedbackGenerator(style: .medium)
    #endif
    private let voice = AVSpeechSynthesizer()
    private let clips = CountClips()
    /// The clip being played, so the next repetition can cut it off.
    private var nowPlaying: AVAudioPlayer?
    private var sessionReady = false
    /// The audio session was claimed to play a sample in the settings sheet rather than
    /// for a set, so it is handed back when the sheet closes.
    private var sessionIsForPreview = false

    /// The voice the count is read in.
    ///
    /// `AVSpeechSynthesisVoice(language:)` would hand back the compact voice, which reads
    /// a bare number like a parking machine. Enhanced and premium voices sound like a
    /// person, but they exist only once they have been downloaded under Settings ›
    /// Accessibility › Spoken Content › Voices, so the automatic pick has to be made from
    /// whatever is installed rather than named outright.
    private var chosenVoice: AVSpeechSynthesisVoice? {
        if !voiceIdentifier.isEmpty,
           let picked = AVSpeechSynthesisVoice(identifier: voiceIdentifier) {
            return picked
        }
        return AVSpeechSynthesisVoice.germanVoices.first
            ?? AVSpeechSynthesisVoice(language: "de-DE")
    }

    /// Warms up the taptic engine so the first repetition is not the sluggish one, and
    /// claims an audio session that mixes rather than interrupting whatever is playing.
    func prepare() {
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
        try? AVAudioSession.sharedInstance().setActive(false, options:
                                                        .notifyOthersOnDeactivation)
        sessionReady = false
        sessionIsForPreview = false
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

    /// A sample count for the settings sheet, so a voice can be judged before a set
    /// rather than during one. Deliberately works with the announcement switched off:
    /// hearing it is how you decide whether to switch it on.
    func speakSample() {
        let claimedNow = !sessionReady
        claimSession()
        if claimedNow, !speak { sessionIsForPreview = true }
        announce(12)
    }

    /// Hands the audio session back if a sample was the only reason it was being held.
    /// Called when the settings sheet closes — ducking other apps' audio lasts as long as
    /// the session is active, so a sample must not leave music quiet for the evening.
    func endPreview() {
        guard sessionIsForPreview else { return }
        release()
    }

    /// A repetition is reported either by playing its recording or by speaking it.
    private func announce(_ number: Int) {
        // A fast set can confirm the next repetition before the previous number is
        // finished. The current count is what matters, so the stale one is cut off.
        silence()
        if voiceIdentifier == Self.clipsIdentifier,
           let clip = clips?.player(for: number) {
            clip.currentTime = 0
            clip.play()
            nowPlaying = clip
            return
        }
        // A system voice was chosen, or the count has run past the last number rendered.
        voice.speak(utterance(for: number))
    }

    private func silence() {
        voice.stopSpeaking(at: .immediate)
        nowPlaying?.stop()
        nowPlaying = nil
    }

    private func claimSession() {
        guard !sessionReady else { return }
        // .playback rather than .ambient: the count has to be audible with the ringer
        // switch off, which is how a phone lives in a gym bag.
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .spokenAudio,
                                                         options: [.mixWithOthers,
                                                                   .duckOthers])
        try? AVAudioSession.sharedInstance().setActive(true)
        sessionReady = true
        // Decoding costs a few milliseconds the first time a clip is played, and the
        // first repetition should not be the one that pays for it.
        if voiceIdentifier == Self.clipsIdentifier { clips?.warmUp() }
    }

    private func utterance(for number: Int) -> AVSpeechUtterance {
        let utterance = AVSpeechUtterance(string: "\(number)")
        utterance.voice = chosenVoice
        utterance.rate = AVSpeechUtteranceDefaultSpeechRate * 1.15
        return utterance
    }
}
