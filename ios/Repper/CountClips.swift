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
    /// worth choosing by the voice in it, not by the word "Aufnahme".
    let voiceName: String
    /// The highest number rendered. Past it the synthesiser takes over: sets that long
    /// are rare enough not to be worth carrying the files for.
    private let highest: Int

    private var players: [Int: AVAudioPlayer] = [:]

    /// Fails when the clips were never rendered into the bundle, which is the normal
    /// state of a fresh checkout — the script writes them, git does not carry them.
    init?() {
        guard let manifest = Bundle.main.url(forResource: "counts", withExtension: "json"),
              let data = try? Data(contentsOf: manifest),
              let parsed = try? JSONDecoder().decode(Manifest.self, from: data),
              parsed.max > 0
        else { return nil }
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
        guard let url = Bundle.main.url(forResource: "count-\(number)",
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
