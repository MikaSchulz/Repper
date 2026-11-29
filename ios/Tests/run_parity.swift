import Foundation

// Runs the app's counter against the shared fixtures in test/fixtures/, the same ones
// the Python and JavaScript implementations are checked against.
//
//   swiftc -O ios/Shared/Signal.swift ios/Shared/RepCounter.swift \
//          ios/Tests/run_parity.swift -o /tmp/repper-parity && /tmp/repper-parity

// The pins are shared with `src/repper/streaming.py`, which is the same counter in
// Python and the second implementation this test needs to mean anything. It agrees with
// this one on every fixture, `setup_and_fade` included -- which settles the one
// disagreement the removed JavaScript port had left behind: it counted 12 there, both
// of these count 13, so the JavaScript port was the one that was wrong.
//
// The gap to the offline Python run is printed on every line rather than asserted. The
// offline pass sees a whole set at once; this counter sees a 60 s window and may never
// revise a commit, so the two differ legitimately -- and over 38 real recordings this
// one is the better of the two, 17 total error against 58.

struct Expected: Decodable {
    let true_reps: Int
    let python_reps: Int
    let record_hz: Double
}

@main
struct Parity {
    static func main() throws {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()      // Tests
            .deletingLastPathComponent()      // ios
            .deletingLastPathComponent()      // repo root
        let fixtures = root.appendingPathComponent("test/fixtures")


        let expected = try JSONDecoder().decode(
            [String: Expected].self,
            from: Data(contentsOf: fixtures.appendingPathComponent("expected.json"))
        )

        // The pins live in test/streaming_pins.json, which is in version control, and
        // both ports assert against the same file. They used to live in expected.json,
        // which make_fixtures.py writes and .gitignore excludes, so the numbers existed
        // on one machine and nowhere else; when the key was renamed the generator was
        // never taught to write it, and both harnesses silently compared against a key
        // that was not there.
        let pins = try JSONDecoder().decode(
            [String: Int].self,
            from: Data(contentsOf: root.appendingPathComponent("test/streaming_pins.json"))
        )

        var failures = 0

        for name in expected.keys.sorted() {
            let exp = expected[name]!
            let csv = try String(contentsOf: fixtures.appendingPathComponent("\(name).csv"), encoding: .utf8)
            let counter = RepCounter()
            var nextUpdate = 0.0

            for line in csv.split(separator: "\n").dropFirst() {
                let f = line.split(separator: ",").map { Double($0) ?? 0 }
                guard f.count == 4 else { continue }
                counter.push(MotionSample(t: f[0], x: f[1], y: f[2], z: f[3]))
                if f[0] >= nextUpdate {                 // same 4 Hz cadence as the app's UI timer
                    counter.update()
                    nextUpdate = f[0] + 0.25
                }
            }
            counter.finish()                            // what the app does on Stop

            // Measured against the Python run, not against the truth: on the two sets
            // built from partial repetitions this detector counts the extra movements,
            // and every implementation has to do so identically.
            guard let pin = pins[name] else {
                print("no pin for \(name) in test/streaming_pins.json")
                exit(2)
            }
            let ok = counter.count == pin
            if !ok { failures += 1 }
            var line = "\(ok ? "PASS" : "FAIL")  \(name.padding(toLength: 18, withPad: " ", startingAt: 0))"
            line += "swift=\(counter.count) python=\(exp.python_reps) truth=\(exp.true_reps)"
            if counter.count != exp.true_reps {
                line += "  (+\(counter.count - exp.true_reps))"
            }
            if let p = counter.medianPhases {
                line += String(format: "  con/ecc median %.2f/%.2fs", p.con, p.ecc)
            }
            if let m = counter.medianTravel, let sp = counter.travelSpread {
                line += String(format: "  travel %.1fcm +/-%.0f%%", m * 100, sp * 100)
            }
            print(line)
        }

        print(failures == 0 ? "\nall fixtures pass" : "\n\(failures) failing fixture(s)")
        exit(failures == 0 ? 0 : 1)
    }
}
