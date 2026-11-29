"""The counter the app actually runs, in Python.

`pipeline.detect_reps` sees a whole recording at once. The app does not: it re-analyses
a trailing window several times a second and commits repetitions as they stabilise, and
it may never revise a commit. The two therefore disagree legitimately, and until this
module existed nothing in the repository measured the one that matters — the number on
the phone during a set.

This is a direct port of `ios/Shared/RepCounter.swift`, kept line-for-line close to it
on purpose. Two implementations of the same rule are the only thing that finds a porting
bug; the JavaScript port used to be the second one and is gone.

Where Swift and numpy differ in convention, Swift wins here, because the point is to
reproduce the phone:

* `Signal.percentile(x, p)` indexes `s[int(p * (n - 1))]` with no interpolation, while
  `np.percentile` interpolates between neighbours. `_percentile` below truncates.
* Two places take `sorted[n // 2]` rather than a median — the upper of the two middle
  values on an even count. `_mid` below does the same. `Signal.median`, used for the
  gravity offset and the travel bar, is a real median and `np.median` matches it.
"""
from __future__ import annotations

from dataclasses import dataclass, field

import numpy as np

from .pipeline import (detrend_poly, hampel, integrate, magnitude, moving_average,
                       positive_lobes, recentre, resample_uniform)


@dataclass
class StreamConfig:
    """Tuning constants. Mirror of `RepConfig` in ios/Shared/RepCounter.swift."""

    fs: float = 100.0            # resampling grid [Hz]
    window_s: float = 60.0       # trailing analysis window [s]; must span several reps
    min_rep_s: float = 0.6       # minimum time between repetitions
    travel_frac: float = 0.45    # a lobe counts at this fraction of the set's median
    baseline_span_s: float = 20.0
    smooth_s: float = 0.25
    hampel_s: float = 0.10
    detrend_order: int = 2
    confirm_lag_s: float = 0.35  # a peak counts only once this much newer data exists
    sightings: int = 2           # a peak must survive this many consecutive analyses
    min_window_s: float = 4.0    # do not judge a window shorter than this
    min_velocity: float = 0.02   # p90(|v|) below this [m/s]: nothing is moving


@dataclass
class Analysis:
    """One pass over the trailing window. Mirror of `Analysis` in the Swift counter."""

    t: np.ndarray
    acc: np.ndarray
    vel: np.ndarray
    peaks: np.ndarray
    travel: np.ndarray           # distance covered over each kept lobe [m]
    rate: float
    quiet: bool
    full_lobes: int
    whole_lobes: list = field(default_factory=list)   # (start_s, end_s, travel_m) per whole lobe


def _percentile(x: np.ndarray, p: float) -> float:
    """`Signal.percentile`: truncating index, no interpolation. Not `np.percentile`."""
    if len(x) == 0:
        return 0.0
    s = np.sort(x)
    return float(s[int(p * (len(s) - 1))])


def _mid(values: list[float]) -> float:
    """`sorted[n // 2]`, as the Swift counter spells it. Upper middle on an even count."""
    s = sorted(values)
    return s[len(s) // 2]


def analyse(t: np.ndarray, mag: np.ndarray, cfg: StreamConfig) -> Analysis | None:
    """magnitude -> Hampel -> resample -> gravity -> integrate -> detrend -> smooth."""
    keep = np.concatenate([[True], np.diff(t) > 0])      # strictly increasing only
    t, mag = t[keep], mag[keep]
    if len(t) < 20:
        return None

    rate = (len(t) - 1) / (t[-1] - t[0])
    clean = hampel(mag, win=int(round(cfg.hampel_s * rate)))
    tg, sig = resample_uniform(t, clean, cfg.fs)
    if len(tg) <= 4:
        return None

    acc = sig - float(np.median(sig))
    vel = detrend_poly(integrate(acc, cfg.fs), order=cfg.detrend_order)
    vel = moving_average(vel, int(round(cfg.smooth_s * cfg.fs)))

    # Idle guard. A lobe is kept against the median travel of the set, so a window
    # holding nothing but sensor noise would have that noise rescaled into
    # "repetitions". The scale is its own guard: a phone lying still integrates to a
    # velocity no real movement comes near. Measured on velocity and not on the
    # acceleration band ratio, which runs backwards on slow movement -- see the comment
    # at the same place in pipeline.detect_reps.
    scale = _percentile(np.abs(vel), 0.9)
    quiet = scale < cfg.min_velocity or (tg[-1] - tg[0]) < cfg.min_window_s

    peaks: list[int] = []
    kept_travel: list[float] = []
    full_lobes = 0
    whole: list[tuple[float, float, float]] = []
    if not quiet:
        centred = recentre(vel, cfg.fs, cfg.baseline_span_s)
        lp, travel, at_edge, bounds = positive_lobes(centred, cfg.fs)
        full_lobes = int(np.count_nonzero(~at_edge)) if len(at_edge) else 0
        for k, (a, b) in enumerate(bounds):
            if not at_edge[k]:
                whole.append((float(tg[a]), float(tg[min(b - 1, len(tg) - 1)]),
                              float(travel[k])))
        if len(lp):
            bar = cfg.travel_frac * float(np.median(travel))
            for k in range(len(lp)):
                if travel[k] >= bar:
                    peaks.append(int(lp[k]))
                    kept_travel.append(float(travel[k]))

    return Analysis(t=tg, acc=acc, vel=vel, peaks=np.array(peaks, dtype=int),
                    travel=np.array(kept_travel), rate=rate, quiet=quiet,
                    full_lobes=full_lobes, whole_lobes=whole)


class RepCounter:
    """Streaming counter. Push samples, call `update()`, read `count`."""

    def __init__(self, config: StreamConfig | None = None):
        self.cfg = config or StreamConfig()
        self.reps: list[float] = []
        # How far the load moved over each counted repetition [m], same order as `reps`.
        # Re-read from every analysis that sees the repetition's lobe whole; see
        # `_reread_travel`. Against a measured travel of 10 to 60 cm the set's median
        # comes out within 12 %, single repetitions mostly within 15 %.
        self.travels: list[float] = []
        self._travel_room: list[float] = []   # edge distance of the reading in `travels`
        self.phases: list[tuple[float, float] | None] = []
        self.last: Analysis | None = None
        self._t: list[float] = []
        self._mag: list[float] = []
        self._frontier = -np.inf
        self._pending: list[tuple[float, int]] = []

    # -- input ------------------------------------------------------------

    def push(self, t: float, ax: float, ay: float, az: float) -> None:
        self._t.append(float(t))
        self._mag.append(float(np.sqrt(ax * ax + ay * ay + az * az)))

    @property
    def count(self) -> int:
        return len(self.reps)

    @property
    def median_travel(self) -> float | None:
        """Median distance covered per counted repetition [m]. An estimate."""
        return float(np.median(self.travels)) if self.travels else None

    @property
    def travel_spread(self) -> float | None:
        """Mean absolute deviation of the per-repetition distance, over its median.

        How evenly the set was performed. A set that shortens as it tires rises here.
        """
        if len(self.travels) < 3:
            return None
        m = self.median_travel
        if not m or m <= 0:
            return None
        return float(np.mean(np.abs(np.array(self.travels) - m)) / m)

    @property
    def travel_ratios(self) -> list[float]:
        """Each repetition as a fraction of the set's median distance."""
        m = self.median_travel
        return [v / m for v in self.travels] if m and m > 0 else []

    @property
    def tut(self) -> float:
        """Span from the first to the last counted repetition."""
        return self.reps[-1] - self.reps[0] if self.reps else 0.0

    @property
    def median_phases(self) -> tuple[float, float] | None:
        done = [p for p in self.phases if p is not None]
        if not done:
            return None
        con = sorted(p[0] for p in done)
        ecc = sorted(p[1] for p in done)
        return con[len(con) // 2], ecc[len(ecc) // 2]

    # -- the pass ---------------------------------------------------------

    def update(self, final: bool = False) -> Analysis | None:
        if len(self._t) < int(self.cfg.fs / 2):
            return None
        t_now = self._t[-1]
        frm = t_now - self.cfg.window_s

        # Drop what has scrolled out, with a second of slack, as the app does.
        drop = 0
        while len(self._t) - drop > 4 and self._t[drop] < frm - 1:
            drop += 1
        if drop:
            del self._t[:drop]
            del self._mag[:drop]

        ts = np.asarray(self._t)
        sel = ts >= frm
        r = analyse(ts[sel], np.asarray(self._mag)[sel], self.cfg)
        if r is None:
            return None
        self.last = r

        # Bootstrap. The cadence is unknown, and a detrend over roughly one repetition
        # can split that repetition in two. Commit nothing until the window covers at
        # least three apparent repetition periods.
        if not self.reps:
            if len(r.peaks) < 2:
                return r
            gaps = [(r.peaks[i] - r.peaks[i - 1]) / self.cfg.fs
                    for i in range(1, len(r.peaks))]
            if (r.t[-1] - r.t[0]) < 3 * _mid(gaps):
                return r

        # A peak has to show up in consecutive analyses before it counts. A single
        # knock against the stack can look like a repetition in one window; it does not
        # survive the next one.
        #
        # Except on the last pass: no further analysis is coming, so waiting for one
        # would lose a repetition finished just before Stop. A lobe that has closed
        # inside the data counts on that one sighting; one still open is a movement the
        # set did not finish, and does not.
        tol = self._merge_tolerance()
        lag = 0.0 if final else self.cfg.confirm_lag_s
        needed = 1 if final else self.cfg.sightings
        seen: list[tuple[float, int]] = []
        for k, p in enumerate(r.peaks):
            tp = float(r.t[p])
            if tp > t_now - lag:                         # too fresh to be stable
                continue
            if tp <= self._frontier + tol:               # same repetition, shifted
                continue
            if final and not any(a <= tp <= b for a, b, _ in r.whole_lobes):
                continue                                 # still open when the set ended
            prior = next((n for pt, n in self._pending if abs(pt - tp) < tol), 0)
            entry = (tp, prior + 1)
            seen.append(entry)
            if entry[1] >= needed:
                self.reps.append(tp)
                self.travels.append(float(r.travel[k]) if k < len(r.travel) else 0.0)
                self._travel_room.append(-np.inf)        # any whole sighting beats it
                self.phases.append(None)                 # resolved once the ecc lands
                self._frontier = tp
        self._pending = [e for e in seen if e[1] < needed]

        self._merge_inside_lobes(r)
        self._reread_travel(r)
        self._resolve_phases(r)
        return r

    def finish(self) -> Analysis | None:
        """The pass the app makes on Stop. See `update` for what it relaxes."""
        return self.update(final=True)

    # -- self-correction --------------------------------------------------

    def _merge_inside_lobes(self, r: Analysis) -> None:
        """Repetitions sharing one whole lobe were one repetition all along.

        Early in a slow set the window is short relative to a single repetition, the
        detrend oscillates across it, and the crossings that creates split that
        repetition into several commits. Two repetitions later the same span sits inside
        one lobe, and a lobe is one repetition, so the commits inside it collapse to the
        first. Only lobes the window sees whole are used: one cut off by the window's
        own edge proves nothing.
        """
        if not r.whole_lobes or len(self.reps) < 2:
            return
        kept = list(self.reps)
        for start, end, _ in r.whole_lobes:
            inside = [x for x in kept if start <= x <= end]
            for extra in inside[1:]:
                i = kept.index(extra)
                del kept[i]
                if i < len(self.phases):
                    del self.phases[i]
                if i < len(self.travels):
                    del self.travels[i]
                    del self._travel_room[i]
        if len(kept) == len(self.reps):
            return
        self.reps = kept
        self._frontier = self.reps[-1] if self.reps else -np.inf

    def _reread_travel(self, r: Analysis) -> None:
        """Keep, per repetition, the distance read farthest from the window's edges.

        At the moment a repetition is committed its lobe sits at the newest edge, where
        the detrend and the recentring see one side only, and the distance read there
        was off by up to 1.7x against a measured stack travel. Every later analysis that
        sees the lobe whole reads it again; the reading taken with the most room to the
        nearer edge stands.
        """
        if not r.whole_lobes or not len(r.t):
            return
        t0, t1 = float(r.t[0]), float(r.t[-1])
        for i, rep in enumerate(self.reps):
            for start, end, travel in r.whole_lobes:
                if start <= rep <= end:
                    room = min(start - t0, t1 - end)
                    if room >= self._travel_room[i]:
                        self.travels[i] = travel
                        self._travel_room[i] = room
                    break

    def _merge_tolerance(self) -> float:
        """Half the observed cadence, floored at `min_rep_s`."""
        if len(self.reps) < 2:
            return self.cfg.min_rep_s
        gaps = [self.reps[i] - self.reps[i - 1] for i in range(1, len(self.reps))]
        return max(self.cfg.min_rep_s, 0.45 * _mid(gaps))

    def _resolve_phases(self, r: Analysis) -> None:
        """Fill in phase durations for repetitions whose eccentric lobe has arrived."""
        end = len(r.vel) - 1
        if end <= 0:
            return
        for i in range(len(self.reps)):
            if self.phases[i] is not None:
                continue
            t = self.reps[i]
            if t < r.t[0] or t > r.t[end]:
                continue
            p = min(end, max(0, int(round((t - r.t[0]) * self.cfg.fs))))
            a = p
            while a > 0 and r.vel[a] > 0:
                a -= 1
            b = p
            while b < end and r.vel[b] > 0:
                b += 1
            c = b
            while c < end and r.vel[c] <= 0:
                c += 1
            if a == 0 or b == end or c == end:
                continue                                 # lobe not fully inside
            self.phases[i] = (float(r.t[b] - r.t[a]), float(r.t[c] - r.t[b]))


def count_recording(t, ax, ay, az, config: StreamConfig | None = None,
                    update_hz: float = 4.0) -> RepCounter:
    """Replay a whole recording through the counter at the app's update cadence.

    The app's UI timer fires four times a second, so the counter is asked for a verdict
    every 250 ms of signal time, and once more through `finish` when the set is
    stopped. Replaying exactly that is what makes the result comparable to the number
    the phone showed. An extra plain `update` at the end, which this function used to
    make and the phone never did, flattered the score by two repetitions.
    """
    c = RepCounter(config)
    step = 1.0 / update_hz
    next_update = 0.0
    for i in range(len(t)):
        c.push(t[i], ax[i], ay[i], az[i])
        if t[i] >= next_update:
            c.update()
            next_update = t[i] + step
    c.finish()
    return c


__all__ = ["RepCounter", "StreamConfig", "Analysis", "analyse", "count_recording",
           "magnitude"]
