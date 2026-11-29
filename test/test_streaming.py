#!/usr/bin/env python3
"""The streaming counter against the pins the app's counter is held to.

    python3 -m pytest test/test_streaming.py -q

This is the second implementation. `test/streaming_pins.json` is the same file
`ios/Tests/run_parity.swift` asserts against, so a disagreement here means one of the
two ports drifted -- which is the only way a porting bug ever gets found.
"""
from __future__ import annotations

import json
import sys
import unittest
from pathlib import Path

import numpy as np

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "src"))

from repper.io import load                                    # noqa: E402
from repper.streaming import (RepCounter, StreamConfig,        # noqa: E402
                              count_recording)

FIX = ROOT / "test" / "fixtures"
REAL = ROOT / "test" / "real"
PINS = ROOT / "test" / "streaming_pins.json"


class TestAgainstTheAppsPins(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        if not (FIX / "expected.json").exists():
            raise unittest.SkipTest("run scripts/make_fixtures.py first")
        cls.pins = json.loads(PINS.read_text())

    def test_counts_match_the_swift_counter(self):
        for name, pin in self.pins.items():
            with self.subTest(name):
                a = np.loadtxt(FIX / f"{name}.csv", delimiter=",", skiprows=1)
                c = count_recording(a[:, 0], a[:, 1], a[:, 2], a[:, 3])
                self.assertEqual(c.count, pin)

    def test_every_fixture_has_a_pin(self):
        """A fixture nobody pinned is a fixture nobody checks."""
        have = {p.stem for p in FIX.glob("*.csv")}
        self.assertEqual(have, set(self.pins), "fixtures and pins drifted apart")


class TestBehaviour(unittest.TestCase):
    def test_a_still_phone_counts_nothing(self):
        t, x, y, z = load(REAL / "idle_phone.csv.gz")
        self.assertEqual(count_recording(t, x, y, z).count, 0)

    def test_nothing_is_committed_before_the_window_holds_three_periods(self):
        """The bootstrap guard, which is why the first repetition is never alone.

        A detrend over roughly one repetition can split that repetition in two, so the
        counter commits nothing until the window covers at least three apparent
        periods. Feeding it one second of a set must therefore leave it at zero
        whatever the signal looks like.
        """
        t, x, y, z = load(REAL / "set_20261126T164029.csv.gz")
        c = RepCounter()
        for i in range(len(t)):
            if t[i] > 1.0:
                break
            c.push(t[i], x[i], y[i], z[i])
            c.update()
        self.assertEqual(c.count, 0)

    def test_a_commit_is_never_revised_except_by_merging(self):
        """Counts only ever rise, or fall because two commits shared one lobe.

        The frontier accumulates evidence across passes and nothing else may undo a
        commit. Re-deriving the whole window on every pass was measured and is far
        worse: 87 errors against 39 over the recorded sets.
        """
        t, x, y, z = load(REAL / "set_20261126T164029.csv.gz")
        c = RepCounter()
        counts, step, nxt = [], 0.25, 0.0
        for i in range(len(t)):
            c.push(t[i], x[i], y[i], z[i])
            if t[i] >= nxt:
                c.update()
                counts.append(c.count)
                nxt = t[i] + step
        drops = [(a, b) for a, b in zip(counts, counts[1:]) if b < a]
        for a, b in drops:
            self.assertLess(a - b, 4, "a drop that large is not a merge")
        self.assertGreater(counts[-1], 40)

    def test_travel_is_one_value_per_repetition(self):
        """The two lists are read in parallel, so they have to stay in step.

        Merging removes a repetition from the middle of both, which is exactly where an
        off-by-one would hide: the count would stay right while every distance after the
        merge belonged to the wrong repetition.
        """
        t, x, y, z = load(REAL / "set_20261126T164029.csv.gz")
        c = count_recording(t, x, y, z)
        self.assertEqual(len(c.travels), c.count)
        self.assertEqual(len(c.phases), c.count)
        self.assertTrue(all(v > 0 for v in c.travels))

    def test_the_distance_per_repetition_is_physically_plausible(self):
        """Not a tight bound -- nothing has measured a real stack travel.

        A hand moving a phone up and down covers something between a few centimetres
        and about a metre. This pins the order of magnitude, which is what would break
        if the gravity offset or the integration scale ever went wrong.
        """
        t, x, y, z = load(REAL / "set_20261126T164029.csv.gz")
        c = count_recording(t, x, y, z)
        m = c.median_travel
        self.assertTrue(0.03 < m < 1.5, f"{m:.3f} m per repetition")
        ratios = c.travel_ratios
        self.assertEqual(len(ratios), c.count)
        self.assertAlmostEqual(float(np.median(ratios)), 1.0, places=6)
        self.assertTrue(0 < c.travel_spread < 1.0, c.travel_spread)

    def test_the_phase_durations_resolve(self):
        t, x, y, z = load(REAL / "set_20261126T164029.csv.gz")
        c = count_recording(t, x, y, z)
        resolved = [p for p in c.phases if p is not None]
        self.assertGreater(len(resolved), 0.8 * c.count)
        con, ecc = c.median_phases
        self.assertTrue(0.5 < con < 4.0, con)
        self.assertTrue(0.5 < ecc < 4.0, ecc)


    def test_stop_counts_a_closed_lobe_and_nothing_still_open(self):
        """The pass on Stop relaxes the two-sightings rule, and only that far.

        Stopping the same set at every half second from 20 to 60 s: the last pass adds at
        most one repetition, never takes one away, and whatever it adds lies inside a
        lobe that closed before the data ended. Somewhere in that range it has to add one,
        or the test proves nothing.
        """
        import copy
        t, x, y, z = load(REAL / "set_20261126T164029.csv.gz")
        c = RepCounter()
        nxt, cut, gained = 0.0, 20.0, 0
        for i in range(len(t)):
            c.push(t[i], x[i], y[i], z[i])
            if t[i] >= nxt:
                c.update()
                nxt = t[i] + 0.25
            if t[i] >= cut:
                stopped = copy.deepcopy(c)
                before = list(stopped.reps)
                stopped.finish()
                added = stopped.reps[len(before):]
                self.assertEqual(stopped.reps[:len(before)], before, f"stop at {cut:.1f} s")
                self.assertLessEqual(len(added), 1, f"stop at {cut:.1f} s")
                for v in added:
                    self.assertTrue(any(a <= v <= b for a, b, _ in stopped.last.whole_lobes),
                                    f"stop at {cut:.1f} s counted an open lobe at {v:.2f} s")
                gained += len(added)
                cut += 0.5
                if cut > 60.0:
                    break
        self.assertGreater(gained, 0)

    def test_the_distance_matches_a_measured_travel(self):
        """Five sets whose travel was measured, 10 to 60 cm.

        The set's median distance has to land within 15 % of the measurement. Read at
        the moment of commit, as the app did before, it missed by up to 56 %.
        """
        index = json.loads((ROOT / "samples" / "real" / "index.json").read_text())
        measured = [r for r in index if r.get("measuredTravel")]
        self.assertGreaterEqual(len(measured), 5)
        for rec in measured:
            with self.subTest(rec["rawFile"]):
                t, x, y, z = load(ROOT / "samples" / "real" / rec["rawFile"])
                m = count_recording(t, x, y, z).median_travel
                self.assertLess(abs(m / rec["measuredTravel"] - 1), 0.15,
                                f"{100 * m:.0f} cm for {100 * rec['measuredTravel']:.0f} cm")

class TestSwiftConventions(unittest.TestCase):
    """Two places where numpy would quietly disagree with the app."""

    def test_percentile_truncates_like_the_app(self):
        from repper.streaming import _percentile
        x = np.array([0.0, 1.0, 2.0, 3.0])
        # Signal.percentile indexes s[int(0.9 * 3)] = s[2]; np.percentile interpolates.
        self.assertEqual(_percentile(x, 0.9), 2.0)
        self.assertNotEqual(_percentile(x, 0.9), float(np.percentile(x, 90)))

    def test_mid_takes_the_upper_middle(self):
        from repper.streaming import _mid
        self.assertEqual(_mid([1.0, 2.0, 3.0, 4.0]), 3.0)
        self.assertNotEqual(_mid([1.0, 2.0, 3.0, 4.0]), float(np.median([1, 2, 3, 4])))

    def test_config_matches_the_swift_one(self):
        """Every constant in RepConfig has to exist here with the same value."""
        swift = (ROOT / "ios" / "Shared" / "RepCounter.swift").read_text()
        block = swift[swift.index("struct RepConfig"):swift.index("static let `default`")]
        pairs = {}
        for line in block.splitlines():
            line = line.strip()
            if not line.startswith("var "):
                continue
            name, _, rest = line[4:].partition(" = ")
            pairs[name.strip()] = rest.split("//")[0].strip()
        self.assertTrue(pairs, "could not read RepConfig")

        camel = {"fs": "fs", "windowS": "window_s", "minRepS": "min_rep_s",
                 "travelFrac": "travel_frac", "baselineSpanS": "baseline_span_s",
                 "smoothS": "smooth_s", "hampelS": "hampel_s",
                 "detrendOrder": "detrend_order", "confirmLagS": "confirm_lag_s",
                 "sightings": "sightings", "minWindowS": "min_window_s",
                 "minVelocity": "min_velocity"}
        cfg = StreamConfig()
        self.assertEqual(set(camel), set(pairs), "RepConfig gained or lost a constant")
        for swift_name, py_name in camel.items():
            with self.subTest(swift_name):
                self.assertAlmostEqual(float(pairs[swift_name]),
                                       float(getattr(cfg, py_name)), places=9)


if __name__ == "__main__":
    unittest.main(verbosity=2)
