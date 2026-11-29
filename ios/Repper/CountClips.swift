import AVFoundation
import Foundation

/// The counted numbers, rendered to audio ahead of time by `scripts/render_counts.sh`.
///
/// The app's whole spoken vocabulary is the numbers of a set, so it fits in a folder.
/// Playing a file beats synthesising one at the moment it is needed: the synthesiser has
/// to start up, and the announcement is already half a second behind the repetition it
/// reports. It also sounds the same on every phone, rather than depending on whether its
/// owner ever went into the accessibility settings and downloaded a voice.
@MainActor
final class CountClips {

    /// The voice the clips were rendered with, for the settings sheet. A recording is
    /// worth choosing by the voice in it, not by the word "Recording".
    let voiceName: String
    /// The highest number rendered. Past it the synthesiser takes over: sets that long
    /// are rare enough not to be worth carrying the files for.
    private let highest: Int
    /// The language the clips speak, as it appears in their file names.
    private let language: String

    private var players: [Int: AVAudioPlayer] = [:]

    /// The clips in the language the app is running in.
    ///
    /// Fails when none were rendered for it, which is the normal state of a fresh
    /// checkout — the script writes them, git does not carry them — and of a language
    /// whose clips simply have not been made yet. Either way the caller falls back to
    /// the synthesiser, so the count is never silent, and never in the wrong language:
    /// German numbers under an English interface would read as a bug, not a voice.
    init?() {
        // The language the app actually runs in, not the phone's: an English phone
        // running the German app should hear German, because that is what it reads.
        let language = Bundle.main.preferredLocalizations.first
            .map { Locale(identifier: $0).language.languageCode?.identifier ?? $0 }
            ?? "en"
        guard let manifest = Bundle.main.url(forResource: "counts-\(language)",
                                             withExtension: "json"),
              let data = try? Data(contentsOf: manifest),
              let parsed = try? JSONDecoder().decode(Manifest.self, from: data),
              parsed.max > 0
        else { return nil }
        self.language = language
        voiceName = parsed.voice
        highest = parsed.max
    }

    private struct Manifest: Decodable {
        let voice: String
        let max: Int
    }

    /// `nil` for a number that was never rendered, which is the caller's cue to speak it.
    func player(for number: Int) -> AVAudioPlayer? {
        guard number >= 1, number <= highest else { return nil }
        if let cached = players[number] { return cached }
        guard let url = Bundle.main.url(forResource: "count-\(language)-\(number)",
                                        withExtension: "m4a"),
              let player = try? AVAudioPlayer(contentsOf: url)
        else { return nil }
        player.prepareToPlay()
        players[number] = player
        return player
    }

    /// Decodes the numbers a set is likely to reach before it starts, so the first
    /// repetition is not the one that pays for it. The rest are decoded as they come.
    func warmUp() {
        for number in 1...Swift.min(highest, 15) { _ = player(for: number) }
    }
}
