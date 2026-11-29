import Foundation

/// Tuning constants. Identical to the defaults in `src/repper/pipeline.py`.
struct RepConfig: Equatable {
    var fs = 100.0              // resampling grid [Hz]
    var windowS = 60.0          // trailing analysis window [s]; must span several reps
    var minRepS = 0.6           // minimum distance between repetitions
    var travelFrac = 0.45       // a lobe counts at this fraction of the set's median travel
    // 0.45 is the middle of a broad basin: 0.35 to 0.60 all land between 17 and 19
    // errors over 38 real recordings, and it rises on both sides -- 0.20 gives 21,
    // 0.80 gives 29. The old 0.30 sat on the shoulder, which is the worst place to
    // stand. It also has a meaning outside the data: a repetition has to cover about
    // half the usual range, which is what makes a half repetition not one.
    var baselineSpanS = 20.0    // the zero line is a moving average over this span [s]
    var smoothS = 0.25
    var hampelS = 0.10
    var detrendOrder = 2
    var confirmLagS = 0.35      // a peak is only counted once this much newer data exists
    var sightings = 2           // a peak must survive this many consecutive analyses
    var minWindowS = 4.0        // do not judge a window shorter than this
    var minVelocity = 0.02      // p90(|v|) below this [m/s]: nothing is moving

    static let `default` = RepConfig()
}

struct Analysis {
    var t: [Double]             // uniform time grid [s]
    var acc: [Double]           // conditioned acceleration [m/s^2]
    var vel: [Double]           // detrended, smoothed velocity [m/s]
    var peaks: [Int]
    var travel: [Double]        // how far the load moved over each kept lobe [m]
    var rate: Double            // measured input sampling rate [Hz]
    var snr: Double
    var quiet: Bool
    var fullLobes: Int          // lobes the window did not cut off
    /// Time spans of the lobes the window sees whole. A lobe is one repetition by
    /// definition, so anything counted twice inside one of these was counted twice.
    var wholeLobes: [(start: Double, end: Double, travel: Double)]
}

/// One sample of specific force (acceleration INCLUDING gravity), in m/s^2.
struct MotionSample {
    var t: Double
    var x: Double
    var y: Double
    var z: Double

    var magnitude: Double { (x * x + y * y + z * z).squareRoot() }
}

/// Streaming repetition counter, the method as published.
///
/// Feed it accelerometer samples that still contain gravity: the vector magnitude minus
/// the gravity offset is the signed acceleration along the stack axis, which is why the
/// phone can lie on the stack in any orientation. Gravity-free data (`userAcceleration`)
/// loses the sign of the movement direction and does not work here.
///
/// A repetition is one positive velocity lobe bounded by zero crossings, kept when the
/// distance the load covered over it reaches `travelFrac` of the set's median. That is
/// what rejects the grip that lifts the stack into position and a last repetition that
/// only makes it half way, and it is what makes slow repetitions work at all.
///
/// `src/repper/streaming.py` is this class in Python, held to the same pins.
final class RepCounter {

    private(set) var reps: [Double] = []            // confirmed repetition times [s]
    /// How far the load moved over each counted repetition [m], same order as `reps`.
    ///
    /// The integral of the lobe, which is a distance because the signal is an
    /// acceleration. Re-read from every analysis that sees the repetition's lobe whole;
    /// see `rereadTravel`. Against a measured travel of 10 to 60 cm the set's median
    /// comes out within 12 %, single repetitions mostly within 15 %.
    private(set) var travels: [Double] = []
    private var travelRoom: [Double] = []           // edge distance of each reading
    private(set) var phases: [(con: Double, ecc: Double)?] = []
    private(set) var last: Analysis?

    private var samples: [MotionSample] = []
    private var frontier = -Double.infinity
    private var pending: [(t: Double, seen: Int)] = []
    private let cfg: RepConfig

    init(config: RepConfig = .default) { cfg = config }

    var count: Int { reps.count }

    var medianPhases: (con: Double, ecc: Double)? {
        let done = phases.compactMap { $0 }
        guard !done.isEmpty else { return nil }
        let con = done.map(\.con).sorted()
        let ecc = done.map(\.ecc).sorted()
        return (con[con.count / 2], ecc[ecc.count / 2])
    }

    /// Median distance covered per counted repetition [m], an estimate (see `travels`).
    var medianTravel: Double? {
        guard !travels.isEmpty else { return nil }
        return Signal.median(travels)
    }

    /// How evenly the set was performed: the spread of the per-repetition distance
    /// around its median, as a fraction. A set that shortens as it tires rises here.
    var travelSpread: Double? {
        guard travels.count >= 3, let m = medianTravel, m > 0 else { return nil }
        let dev = travels.map { abs($0 - m) }.reduce(0, +) / Double(travels.count)
        return dev / m
    }

    /// Each repetition as a fraction of the set's median distance.
    var travelRatios: [Double] {
        guard let m = medianTravel, m > 0 else { return [] }
        return travels.map { $0 / m }
    }

    /// Span from the first to the last counted repetition.
    var tut: Double {
        guard let first = reps.first, let lastRep = reps.last else { return 0 }
        return lastRep - first
    }

    func reset() {
        samples.removeAll()
        reps.removeAll()
        travels.removeAll()
        travelRoom.removeAll()
        phases.removeAll()
        pending.removeAll()
        frontier = -.infinity
        last = nil
    }

    func push(_ s: MotionSample) { samples.append(s) }

    /// Re-analyse the trailing window and confirm any new repetitions.
    @discardableResult
    func update(final: Bool = false) -> Analysis? {
        guard samples.count >= Int(cfg.fs / 2) else { return nil }
        let tNow = samples[samples.count - 1].t
        let from = tNow - cfg.windowS
        while samples.count > 4 && samples[0].t < from - 1 { samples.removeFirst() }
        let win = samples.filter { $0.t >= from }

        guard let r = Self.analyse(win, cfg: cfg) else { return nil }
        last = r

        // Bootstrap: the cadence is unknown, and a detrend over roughly one repetition
        // can split that repetition in two. Commit nothing until the window covers at
        // least three apparent repetition periods.
        if reps.isEmpty {
            guard r.peaks.count >= 2 else { return r }
            var gaps: [Double] = []
            for i in 1..<r.peaks.count {
                gaps.append(Double(r.peaks[i] - r.peaks[i - 1]) / cfg.fs)
            }
            gaps.sort()
            let span = r.t[r.t.count - 1] - r.t[0]
            if span < 3 * gaps[gaps.count / 2] { return r }
        }

        // A peak has to show up in consecutive analyses before it counts. A single knock
        // against the stack can look like a repetition in one window; it does not
        // survive the next one.
        //
        // Except on the last pass: no further analysis is coming, so waiting for one
        // would lose a repetition finished just before Stop. A lobe that has closed
        // inside the data counts on that one sighting; one still open is a movement the
        // set did not finish, and does not.
        let tol = mergeTolerance
        let lag = final ? 0 : cfg.confirmLagS
        let needed = final ? 1 : cfg.sightings
        var seen: [(t: Double, seen: Int)] = []
        for (k, p) in r.peaks.enumerated() {
            let tp = r.t[p]
            if tp > tNow - lag { continue }                 // too fresh to be stable
            if tp <= frontier + tol { continue }            // same repetition, shifted
            if final && !r.wholeLobes.contains(where: { tp >= $0.start && tp <= $0.end }) {
                continue                                    // still open when the set ended
            }
            let prior = pending.first { abs($0.t - tp) < tol }
            let entry = (t: tp, seen: (prior?.seen ?? 0) + 1)
            seen.append(entry)
            if entry.seen >= needed {
                reps.append(tp)
                travels.append(k < r.travel.count ? r.travel[k] : 0)
                travelRoom.append(-.infinity)               // any whole sighting beats it
                phases.append(nil)                          // resolved once the ecc lands
                frontier = tp
            }
        }
        pending = seen.filter { $0.seen < needed }

        mergeInsideLobes(r)
        rereadTravel(r)
        resolvePhases(r)
        return r
    }

    /// The pass to make on Stop. See `update(final:)` for what it relaxes.
    @discardableResult
    func finish() -> Analysis? { update(final: true) }

    /// Repetitions sharing one whole lobe were one repetition all along.
    ///
    /// Early in a slow set the window is short relative to a single repetition, the
    /// detrend oscillates across it, and the crossings that creates split that
    /// repetition into several commits. Two repetitions later the same span sits
    /// inside one lobe, and a lobe is one repetition — so the commits inside it
    /// collapse to the first.
    ///
    /// Only lobes the window sees whole are used: one cut off by the window's own edge
    /// proves nothing. Re-deriving the entire window instead was tried and is far
    /// worse (87 against 39 over the recorded sets) — the frontier is not merely
    /// conservative, it accumulates evidence across passes, and discarding that leaves
    /// the count at the mercy of whatever the newest window happens to think.
    private func mergeInsideLobes(_ r: Analysis) {
        guard !r.wholeLobes.isEmpty, reps.count > 1 else { return }
        var kept = reps
        for lobe in r.wholeLobes {
            let inside = kept.filter { $0 >= lobe.start && $0 <= lobe.end }
            guard inside.count > 1 else { continue }
            for extra in inside.dropFirst() {
                if let i = kept.firstIndex(of: extra) {
                    kept.remove(at: i)
                    if i < phases.count { phases.remove(at: i) }
                    if i < travels.count {
                        travels.remove(at: i)
                        travelRoom.remove(at: i)
                    }
                }
            }
        }
        guard kept.count != reps.count else { return }
        reps = kept
        frontier = reps.last ?? -.infinity
    }

    /// Keep, per repetition, the distance read farthest from the window's edges.
    ///
    /// At the moment a repetition is committed its lobe sits at the newest edge, where
    /// the detrend and the recentring see one side only, and the distance read there
    /// was off by up to 1.7x against a measured stack travel. Every later analysis that
    /// sees the lobe whole reads it again; the reading taken with the most room to the
    /// nearer edge stands.
    private func rereadTravel(_ r: Analysis) {
        guard !r.wholeLobes.isEmpty, let t0 = r.t.first, let t1 = r.t.last else { return }
        for (i, rep) in reps.enumerated() {
            guard let lobe = r.wholeLobes.first(where: { rep >= $0.start && rep <= $0.end })
            else { continue }
            let room = Swift.min(lobe.start - t0, t1 - lobe.end)
            if room >= travelRoom[i] {
                travels[i] = lobe.travel
                travelRoom[i] = room
            }
        }
    }

    /// Half the observed cadence, floored at minRepS: how far a re-detected peak may
    /// wander between passes without being taken for a second repetition.
    private var mergeTolerance: Double {
        guard reps.count >= 2 else { return cfg.minRepS }
        var gaps: [Double] = []
        for i in 1..<reps.count { gaps.append(reps[i] - reps[i - 1]) }
        gaps.sort()
        return max(cfg.minRepS, 0.45 * gaps[gaps.count / 2])
    }

    /// Fill in concentric/eccentric durations for repetitions whose eccentric lobe has
    /// since arrived. A repetition is placed at its velocity peak, so its eccentric
    /// phase is usually still outside the window at that moment.
    private func resolvePhases(_ r: Analysis) {
        let end = r.vel.count - 1
        guard end > 0 else { return }
        for i in 0..<reps.count where phases[i] == nil {
            let t = reps[i]
            guard t >= r.t[0], t <= r.t[end] else { continue }
            var p = Int(((t - r.t[0]) * cfg.fs).rounded())
            p = min(end, max(0, p))
            var a = p
            while a > 0 && r.vel[a] > 0 { a -= 1 }
            var b = p
            while b < end && r.vel[b] > 0 { b += 1 }
            var c = b
            while c < end && r.vel[c] <= 0 { c += 1 }
            if a == 0 || b == end || c == end { continue }  // lobe not fully inside
            phases[i] = (con: r.t[b] - r.t[a], ecc: r.t[c] - r.t[b])
        }
    }

    /// The pipeline itself: magnitude -> Hampel -> resample -> gravity offset ->
    /// integrate -> detrend -> smooth -> peaks.
    static func analyse(_ samples: [MotionSample], cfg: RepConfig = .default) -> Analysis? {
        var t: [Double] = []
        var mag: [Double] = []
        var prev = -Double.infinity
        for s in samples where s.t > prev {
            prev = s.t
            t.append(s.t)
            mag.append(s.magnitude)
        }
        guard t.count >= 20 else { return nil }

        let rate = Double(t.count - 1) / (t[t.count - 1] - t[0])
        let clean = Signal.hampel(mag, window: Int((cfg.hampelS * rate).rounded()))
        let (tg, sig) = Signal.resample(t, clean, fs: cfg.fs)
        guard tg.count > 4 else { return nil }

        let g = Signal.median(sig)
        let acc = sig.map { $0 - g }
        var vel = Signal.detrendPoly(Signal.integrate(acc, fs: cfg.fs), order: cfg.detrendOrder)
        vel = Signal.movingAverage(vel, window: Int((cfg.smoothS * cfg.fs).rounded()))

        // Idle guard. The prominence threshold is a fraction of the window's own
        // amplitude, so a window holding nothing but sensor noise would have that noise
        // rescaled into "repetitions". The scale is its own guard: a phone lying still
        // integrates to a velocity that no real movement comes near.
        //
        // This used to compare movement-band energy against residual energy on
        // acceleration. That measure is not merely tight here, it is backwards: slow
        // movement has little acceleration by its nature, so a genuine set on a weight
        // stack read 0.44 and was dropped, while a phone left untouched for 102 s read
        // 0.66 and was let through to count 16 repetitions. Velocity separates those
        // two by a factor of 18.
        let scale = Signal.percentile(vel.map(abs), 0.9)
        let quiet = scale < cfg.minVelocity || (tg[tg.count - 1] - tg[0]) < cfg.minWindowS

        let band = Signal.movingAverage(acc, window: Int((0.3 * cfg.fs).rounded()))
        var resid = [Double](repeating: 0, count: acc.count)
        for i in 0..<acc.count { resid[i] = acc[i] - band[i] }
        let residSd = Signal.std(resid)
        let snr = residSd > 0 ? Signal.std(band) / residSd : .infinity   // diagnostics only

        var peaks: [Int] = []
        var travel: [Double] = []
        var fullLobes = 0
        var wholeLobes: [(start: Double, end: Double, travel: Double)] = []
        if !quiet {
            // The zero line decides where a repetition ends, and the polynomial
            // detrend leaves a residual offset that wanders. Where it sits above zero,
            // consecutive repetitions never dip below the line and merge into one
            // lobe; on a 149 s set of 70 fast repetitions that cost 27 of them.
            let centred = Signal.recentre(vel, fs: cfg.fs, spanS: cfg.baselineSpanS)
            let lobes = Signal.positiveLobes(centred, fs: cfg.fs)
            fullLobes = lobes.atEdge.filter { !$0 }.count
            for k in 0..<lobes.bounds.count where !lobes.atEdge[k] {
                let (a, b) = lobes.bounds[k]
                wholeLobes.append((start: tg[a], end: tg[Swift.min(b - 1, tg.count - 1)],
                                   travel: lobes.travel[k]))
            }
            // One bar for every lobe. A higher bar for lobes the window cut off, a
            // median over a lobe's neighbours rather than all of them, and a minimum
            // number of whole lobes were each measured against 38 real recordings and
            // each cost nothing; removed together they left 22 errors where all three
            // present gave 23.
            let bar = cfg.travelFrac * Signal.median(lobes.travel)
            for k in 0..<lobes.peaks.count where lobes.travel[k] >= bar {
                peaks.append(lobes.peaks[k])
                travel.append(lobes.travel[k])
            }
        }

        return Analysis(t: tg, acc: acc, vel: vel, peaks: peaks, travel: travel,
                        rate: rate, snr: snr, quiet: quiet, fullLobes: fullLobes,
                        wholeLobes: wholeLobes)
    }
}
