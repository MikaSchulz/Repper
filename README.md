# Repper

Counting gym repetitions from a smartphone accelerometer lying on a machine's weight
stack. Velocity domain, after Viecelli et al. 2020 (`10.1371/journal.pone.0235156`).

What is here: the pipeline in Python, the same pipeline ported to Swift for the app, a
generator for synthetic sets with ground truth, 78 real recordings with a known true
count, tests for both implementations, and an iPhone app with a watch companion.

Dependencies: Python 3.10+ with numpy. Xcode, for the app. Nothing else.

## What this branch holds

`main` used to hold only the method as published — every peak in the velocity is a
repetition, nothing weighed. It now holds the whole thing: the counting rule that
replaced peak detection, the recordings that forced it, the measurement mode that
produced them, and the app. The `full` and `baseline` branches are older attempts at the
same ground and are not maintained.

The published rule is still the thing to beat, and it is still in the history at
`8be5d9a` if you want to run it.

## How a repetition is counted

```
magnitude -> Hampel -> clean timestamps and resample -> subtract gravity (median)
          -> integrate once -> polynomial detrend (order follows length)
          -> moving average -> re-centre on a 20 s baseline
          -> positive lobes, kept by travel -> phases from zero crossings
```

A repetition is **one positive velocity lobe bounded by zero crossings**, and the
integral of that lobe is how far the load travelled. A lobe counts when its travel
reaches 45 % of the set median (`travel_frac`), so the scale comes from the exercise
being done rather than from a constant.

### Departures from the paper, each measured

- **Gravity removed as a constant median**, not as a moving baseline. A moving baseline
  is a high-pass filter; at a 4 s window it costs 37 % of F-score on 8 s repetitions,
  because the ripple it leaves creates peaks of its own. The drift is handled instead by
  the polynomial fit in the velocity domain.

- **Detrend order follows the recording's length**, one degree per 30 s, minimum 2
  (`auto_detrend_order`). Order 2 comes from the live counter, which never sees more
  than 60 s. Offline a whole set goes in at once, and past three minutes a parabola no
  longer follows the integration drift: the repetitions sit on the residual slope and
  lose their prominence. On a 189 s set with 52 tapped repetitions, order 2 counts 49
  and order 6 counts all 52. Anything under 60 s stays at order 2, so the offline
  pipeline and the live counter compute the same thing on every window the counter sees.

- **Lobes, not peaks.** A peak detector returns 47 peaks for 13 repetitions at an 8 s
  cadence: a slow repetition has structure inside it, and every bump in that structure
  is a peak. Recordings above and below the 60 s window break the same way, so it is the
  tempo and not the window.

- **The zero line is local.** Counting lobes alone cost 27 repetitions on a 149 s set of
  70 fast ones — 54 lobes for 70 repetitions — because the residual offset left by the
  detrend held consecutive repetitions above zero so they never separated. Re-centring
  the velocity on a 20 s moving average puts the zero line where the movement is.

- **Commits that share one whole lobe collapse to the first.** This is what lets the
  counter revise an early mistake without discarding the evidence it has accumulated
  since. The first repetitions are the ones that identify the movement, so being wrong
  about them and staying wrong is worse than being wrong and recovering.

- **The idle guard reads velocity, not acceleration.** It used to compare movement-band
  energy to residual energy on acceleration, and slow movement has little acceleration
  by its nature, so the ratio ran backwards on the two cases it existed to tell apart: a
  genuine stack set scored 0.44 and was thrown away, a phone untouched for 102 s scored
  0.66 and counted 16. Velocity separates those two by a factor of eighteen. The guard
  is now the velocity p90 against `min_velocity`, default 0.02 m/s.

Defaults: `min_rep_s=0.6`, `travel_frac=0.45`, `baseline_span_s=20.0`,
`min_velocity=0.02`, `smooth_s=0.25`, `hampel_s=0.10`, detrend order automatic.

They sit at the centre of their plateau rather than at an optimum found on these files.
An ablation also removed three rules that earned nothing, and they are not coming back.

---

## Three corrections to the handout

**1. The raw data is not published.** Both Dataverse datasets (`10.7910/DVN/R3ZKYH`,
1.9 MB; `10.7910/DVN/A6QHLF`, 0.6 MB) contain one table each of **phase durations in
milliseconds** — per subject, machine, set and contraction, scored by two video raters
and two smartphones. No acceleration signal, no time series. The paper links no code
repository either, only the pseudocode in S1. Step 1 of the proposal — "rebuild the
pipeline and reproduce the 0.16 % at the desk" — cannot be done with these files.

What the data does give is the real cadence distribution, which is used here to set
thresholds and to make synthetic signals realistic (`scripts/reference_stats.py`,
`src/repper/synth.py`).

**2. `acceleration` without gravity destroys the algorithm.** The magnitude trick only
works on the *raw* signal:

```
f = a_device - g   ->   |f| = g + a_axis       (axis parallel to gravity)
```

The magnitude carries the sign of the direction of travel, which is why the phone's
orientation does not matter. Subtract gravity first (`userAcceleration`,
`DeviceMotionEvent.acceleration`) and the magnitude `|a|` gives only the absolute value:
the integral then runs away monotonically instead of swinging about zero, and there is
nothing left to find. So `accelerationIncludingGravity` or `CMAccelerometerData`, and
the gravity offset comes off *after* the magnitude.

For data that only exists gravity-free there is `gravity_removed=True`, which takes the
axis with the largest excursion and gives up orientation independence.

**3. The minimum spacing has to go below 0.84 s.** The handout assumes 2–4 s per
repetition. The fastest repetition in the reference data takes **1.44 s** (2020 study, 9
machines, 60 % 1RM) or **0.84 s** (2021 tempo study). Default here: `min_rep_s = 0.6`.

---

## Results

### Synthetic sets, known ground truth

9 machines × 5 sets × 10 repetitions per tempo at 100 Hz, the rate Core Motion gives,
cadences drawn from the reference distributions:

| tempo | precision | recall | F | error | rep timing bias | LoA |
|---|---|---|---|---|---|---|
| self-paced (60 % 1RM) | 1.0000 | 1.0000 | 1.0000 | 0.00 % | −0.000 s | ±0.05 s |
| fast (~1 s/rep) | 1.0000 | 1.0000 | 1.0000 | 0.00 % | +0.000 s | ±0.01 s |
| slow (~8 s/rep) | 1.0000 | 1.0000 | 1.0000 | 0.00 % | +0.007 s | ±0.42 s |

At 60 Hz, half the rate Core Motion gives, self-paced and fast stay
at F = 1.0000 and slow falls to F = 0.9944 — 0.56 % error, 1 false positive and 4 misses
out of 450. So the native app's 100 Hz is not irrelevant, but 60 Hz is still inside the
error of a video reference.

### Real recordings, hand-tapped ground truth

78 recordings in `samples/real`, 1314 repetitions with a known true count, three of
them a phone left motionless. The first 56 were mostly moved by hand, with a tap at the
top and at the bottom of each repetition put in while moving. The counter was developed
on the first 38; the 18 after them were recorded once it had settled and never used to
choose anything. The last 22 are the first sets lifted on machines in a gym, the phone
on the weight stack, with the true count entered after each set.

| total error | 38 sets, 746 reps | holdout, 18 sets, 268 reps | machines, 22 sets, 300 reps |
|---|---|---|---|
| what the phone counted at the time | 129 (17.3 %), peak detection | 15 (5.6 %), velocity lobes | 1 (0.3 %) |
| velocity lobes, offline over the whole set | 58 (7.8 %) | 25 (9.3 %) | 2 (0.7 %) |
| velocity lobes, as the app counts now | **17 (2.3 %)** | **13 (4.9 %)** | **0** |

On sets it had not seen, moved by hand, the error more than doubled: 2.3 % is what
these rules achieve on the recordings that shaped them. On the use they are built for,
a phone lying on a stack at 2 to 4.5 s a repetition, they made no error in one session
of 300 repetitions; one person, one gym, and no pauses, partial repetitions or pickups
among them. Over all 78, 30 errors, 2.3 %; largest single error 4.

The last line is the one that matters, and it is the one that was unmeasurable until
`repper.streaming` existed. The offline pipeline sees a whole set at once; the counter on
the phone sees a 60 s window, requires a repetition in two consecutive analyses before
it counts it, and may never revise a commit except by merging. Those rules exist because
a streaming counter needs them — and they turn out to be worth 41 repetitions on the
first group and 12 on the holdout over seeing everything at once. What the holdout
found, and what was tried against it, is in `samples/real/README.md`.

**These numbers are not a substitute for the paper's 0.16 %.** They say the rule works
on one person's recordings from one phone. A second device or a second body is the
highest-value data this project does not have.

Phase bounds are weaker than the count. The concentric phase is overestimated by +0.21 s
at fast tempo, +0.25 s at self-paced and +0.50 s at slow tempo, from zero crossings on
the smoothed signal. Same direction as the bias reported in the paper, larger.

---

## Using it

Fetch the reference data and look at the cadence statistics:

```bash
python3 scripts/fetch_reference.py && python3 scripts/reference_stats.py
```

Tests. The Python suite skips the synthetic fixtures until the generator has run; the
real recordings in `test/real` are checked either way:

```bash
python3 scripts/make_fixtures.py && python3 -m pytest test -q
```

Both counters against the same pins — the Python one, then the app's:

```bash
python3 -m pytest test/test_streaming.py -q
swiftc -O ios/Shared/Signal.swift ios/Shared/RepCounter.swift \
       ios/Tests/run_parity.swift -o /tmp/repper-parity && /tmp/repper-parity
```

Score both counters against the hand-tapped truth:

```bash
python3 scripts/evaluate_streaming.py --offline
```

Validation sweep:

```bash
python3 scripts/validate_synthetic.py --sets 5 --fs 60
```

Score a recording offline:

```bash
PYTHONPATH=src python3 -m repper.cli samples/real/set_20261126T164029.csv --verbose
```

---

## Layout

```
src/repper/pipeline.py   the offline pipeline, plain numpy
src/repper/streaming.py  the counter the app runs, ported from Swift
src/repper/synth.py      synthetic sets with ground truth
src/repper/io.py         load CSV/JSON recordings, including .gz
src/repper/cli.py        PYTHONPATH=src python3 -m repper.cli <file>
scripts/                 fetch_reference, reference_stats, validate_synthetic,
                         make_fixtures, evaluate_exports, evaluate_streaming,
                         render_icon
test/fixtures/           synthetic, generated, not in version control
test/real/               real recordings with hand counts, gzipped: the 189 s set
                         that found the length dependence, and the 102 s still
                         recording that the idle guard is tested against
test/streaming_pins.json what both streaming counters must count
samples/real/            78 recordings with a known true count, and what
                         each one broke
```

The live counter adds five things the offline pipeline does not need: a 60 s analysis
window, a frontier so a peak whose position wanders is not counted twice, a rule that a
repetition must be seen in two consecutive analyses before it counts so a single knock
against the stack does not survive, a merging step that collapses commits sharing one
whole lobe, and a last pass on Stop in which a lobe that has closed counts on one
sighting, so the repetition finished just before Stop is not lost.
`src/repper/streaming.py` is that counter in Python, and it is what makes the figures
above measurable.

---

## The iOS app

`ios/` holds two apps in one Xcode project: the iPhone app, and a watch app embedded in
it. Setup: [ios/SETUP.md](ios/SETUP.md).

```
ios/Shared/        Signal, RepCounter, demo signal, watch link -- both targets
ios/Repper/        iPhone app (SwiftUI, Core Motion, CSV export)
ios/RepperWatch/   watch app (mirror mode and counting on its own)
ios/Tests/         the app's counter against the same fixtures as Python
```

**Training** counts live. **Measurement** records: the set can be named, and while
moving, a tap on the upper zone marks the top of each repetition and a tap on the lower
zone marks the bottom. The two together bracket every repetition, which gives the phase
durations a reference as well as the count. A stored set can be opened on its own curve
and corrected by hand — zoom, pan, undo, drag a mark to the sample, or shift every mark
at once — because a tap put in while moving is sometimes wrong, and the ground truth has
to be better than the detector it judges.

Each counted repetition also carries how far the load moved over it — the integral of
its velocity lobe, which is a distance because the signal is an acceleration. The main
screen shows the set's median and how unevenly it held that range, and the history keeps
the per-repetition figures with the set. Against five sets moved over a measured 10 to
60 cm the set's median lands within 12 %, single repetitions mostly within 15 %. That
holds because each repetition's distance is re-read by every later analysis that sees
its lobe whole, and the reading farthest from the window's edges is kept; read once at
the moment of commit, as it first was, it missed by up to 56 % on a set's median.

Settings exports the whole history as one file. The way back in:

```bash
python3 scripts/evaluate_exports.py ~/Downloads/repper           # score the counting
python3 scripts/evaluate_exports.py ~/Downloads/repper --sweep   # search parameters
```

`--sweep` runs the Python pipeline over the raw signals and says which thresholds would
have done best on *your* sets.

The watch app does two things. **Phone counts** — the phone lies on the stack, the watch
shows the count and ticks once per repetition, and start, stop and reset work from
either side. **Watch on the stack** — the watch comes off the wrist, lies on the stack
and counts on its own. For that it starts an `HKWorkoutSession`, or watchOS suspends it
as soon as the wrist drops. It can also mark repetitions by hand, like the phone.

---

## What is missing

1. **Real recordings with a video reference.** Without them every number above is
   measured against either a generator or a human tapping a screen. Three machines,
   filmed in parallel, annotated in Kinovea.

2. **A second device and a second body.** All 78 recordings come from one person and one
   iPhone. Nothing here shows the thresholds survive a different sensor.

3. **Three ways the counter still miscounts**, all found on the holdout, none fixed.
   Two repetitions that fall into one lobe at the window's right edge for a single
   analysis withdraw a commit, and the voice repeats the number when it comes back. A
   tempo that more than doubles after a long slow stretch falls inside the merge
   tolerance. The first window of a set slower than about ten seconds a repetition
   counts wobbles. Each is described, with what was tried, in `samples/real/README.md`.

4. **Measured travel on short sets only.** The five sets with a measured distance are
   all shorter than the 60 s window. On longer sets the distance is checked against the
   whole-set analysis alone, not against a measurement.

5. **Phase bounds**, the +0.25 s concentric bias.

6. **The watch app cannot be installed from this machine.** Xcode 27 is Apple-silicon
   only, and no Xcode that runs on Intel carries a developer disk image for watchOS 27,
   so there is no direct install path to a watch on that OS from an Intel Mac.

Reference data licence: CC-BY 4.0, citation required.
