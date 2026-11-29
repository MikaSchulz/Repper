# Real recordings with hand-tapped ground truth

Fifty-one sets recorded with the app between 24 and 29 November 2026, most of them with
the phone held and moved up and down by hand at varying tempo. Every set carries a tap
at the top and at the bottom of each repetition, put in while moving: 964 marked
repetitions in all, three sets of a phone left motionless.

They come in two groups. The 38 up to 27 November 16:52 are the sets the counter was
developed on. The 13 after them are a holdout: recorded once the rules had settled and
never used to choose one. See [the holdout](#the-holdout-27-to-29-november).

These are the first recordings in this project that are neither synthetic nor
out-of-domain. Everything before them was generated from the published phase-duration
tables, which is circular — tuning a detector against a generator measures the
generator. A threshold that survives these files has met something the generator did
not produce.

## Files

`index.json` holds one record per set: what the detector counted (`count`), the
repetition times it committed (`repTimes`), the taps (`manualMarks` at the top,
`manualBottoms` at the bottom), and `trueReps`, which follows the top taps. Each record
names its raw signal in `rawFile`. Two records carry a `trueRepsNote`: their taps hold a
double tap, kept as recorded, and `trueReps` is one less than the taps say.

The CSVs are `t,x,y,z` — raw accelerometer including gravity, in m/s², at 100 Hz, with
timestamps relative to the first sample of that recording.

## What they show

`counted` is what the app on the phone did at the time of recording, all of it under the
peak-counting rule. Bold marks an error of more than one.

| recorded | truth | counted | cadence | length | label |
|---|---|---|---|---|---|
| 11-24 09:58 | 3 | 3 | 1.4 s | 8 s | — |
| 11-24 10:26 | 4 | 4 | 2.0 s | 9 s | — |
| 11-24 10:30 | 48 | 48 | 2.0 s | 102 s | Handy hochkant, hoch und r |
| 11-24 10:32 | 4 | 4 | 2.0 s | 9 s | Handy hochkant, hoch und r |
| 11-24 10:33 | 5 | 5 | 4.5 s | 22 s | Handy hochkant, hoch und r |
| 11-26 16:36 | 22 | 22 | 2.5 s | 69 s | Handy hochkant, hoch und r |
| 11-26 16:40 | 52 | 53 | 2.7 s | 189 s | Handy hochkant, hoch und r |
| 11-26 17:24 | 54 | 54 | 2.3 s | 211 s | Handy hochkant, hoch und r |
| 11-26 17:25 | 13 | **30** | 5.6 s | 72 s | Handy hochkant, hoch und r |
| 11-26 17:26 | 25 | 25 | 2.4 s | 72 s | Handy hochkant, hoch und r |
| 11-26 17:44 | 8 | **15** | 6.5 s | 50 s | Langsam und kurz |
| 11-26 17:47 | 23 | **28** | 5.2 s | 123 s | Langsam und lang |
| 11-26 17:49 | 13 | **50** | 8.0 s | 110 s | Sehr langsam und lang |
| 11-26 17:56 | 14 | **21** | 0.0 s | 70 s | Sehr langsam und lang |
| 11-26 18:09 | 5 | 5 | 2.5 s | 13 s | Sehr langsam und lang |
| 11-26 18:10 | 15 | **11** | 3.5 s | 53 s | Sehr langsam und lang |
| 11-26 18:17 | 0 | **16** | 0.0 s | 102 s | Still keine Bewegung |
| 11-26 18:29 | 15 | 15 | 2.5 s | 39 s | Sehr langsam und lang |
| 11-26 18:47 | 0 | 0 | 0.0 s | 101 s | Still |
| 11-26 18:48 | 24 | 24 | 2.7 s | 67 s | Handy flach, Stack |
| 11-26 18:49 | 18 | 18 | 2.5 s | 46 s | Handy flach, Stack |
| 11-26 18:51 | 24 | **28** | 1.3 s | 38 s | Sehr kurze Wiederholungen |
| 11-26 18:51 | 26 | 26 | 1.2 s | 32 s | Sehr kurze Wiederholungen |
| 11-26 18:52 | 11 | 11 | 1.4 s | 17 s | Sehr kurze Wiederholungen |
| 11-26 18:53 | 29 | **36** | 1.7 s | 51 s | Schnell, kurvig |
| 11-26 18:53 | 18 | **23** | 2.2 s | 40 s | Schnell, kurvig |
| 11-26 18:56 | 70 | **81** | 2.0 s | 149 s | Schnell, lange Bewegung |
| 11-26 18:57 | 28 | 28 | 1.5 s | 41 s | Schnell, kurvig |
| 11-26 18:58 | 25 | 24 | 1.7 s | 41 s | Schnell, kurvig |
| 11-27 16:39 | 0 | 0 | 0.0 s | 87 s | Still |
| 11-27 16:42 | 9 | **13** | 13.4 s | 121 s | Langsam 6-8 sek pro Wieder |
| 11-27 16:44 | 20 | 20 | 2.2 s | 47 s | Schnell gerade |
| 11-27 16:45 | 21 | 21 | 1.7 s | 39 s | Schnell gerade |
| 11-27 16:46 | 20 | 20 | 1.3 s | 28 s | Schnell gerade |
| 11-27 16:47 | 25 | 25 | 1.5 s | 43 s | Schnell kurvig |
| 11-27 16:48 | 32 | 32 | 1.5 s | 49 s | Schnell kurvig |
| 11-27 16:49 | 19 | 19 | 1.7 s | 35 s | Kurz und schnell |
| 11-27 16:52 | 4 | **7** | 16.7 s | 67 s | Kurz und schnell |
| 11-27 17:55 | 21 | **18** | 6.4 s | 148 s | Unterschiedlich |
| 11-27 19:31 | 8 | 8 | 1.8 s | 15 s | — |
| 11-27 21:04 | 43 | **39** | 1.5 s | 69 s | Sehr langsam |
| 11-28 13:09 | 35 | 34 | 1.5 s | 48 s | Sehr langsam |
| 11-28 13:14 | 18 | 18 | 1.7 s | 35 s | Sehr langsam |
| 11-28 13:31 | 8 | 8 | 1.7 s | 15 s | Gebogen |
| 11-28 13:31 | 9 | 9 | 2.0 s | 18 s | Gebogen |
| 11-28 13:54 | 4 | 4 | 1.5 s | 7 s | Gebogen |
| 11-28 13:55 | 4 | **6** | 11.4 s | 41 s | Gebogen |
| 11-28 14:03 | 8 | 8 | 2.0 s | 17 s | Gebogen |
| 11-29 00:29 | 40 | **38** | 2.0 s | 78 s | — |
| 11-29 00:35 | 9 | **11** | 11.1 s | 108 s | — |
| 11-29 00:36 | 11 | 11 | 4.3 s | 48 s | — |

The label is the note typed into the app, and it is not always about the set it sits
on: "Sehr langsam" on sets at 1.5 s per repetition looks like a note left standing from
the set before.

The first twenty-nine sets, 596 tapped repetitions, two of them a phone left
motionless, are where three distinct failures showed up, in this order, each one only
visible because the recording before it had ruled something out.

**Slow repetitions split.** On the 8 s set the peak detector returns 47 peaks for 13
repetitions, median spacing 1.85 s. Recorded above and below the 60 s analysis window at
the same tempo: both break, so it is the tempo, not the window.

**The idle guard ran backwards.** It compared movement-band energy to residual energy on
acceleration, and slow movement has little acceleration by its nature. A genuine stack
set scored 0.44 and was dropped whole; a phone untouched for 102 s scored 0.66 and
counted 16. Velocity separates the same two by a factor of 18.

**Fast repetitions merge.** Counting lobes instead of peaks fixed the slow sets and then
cost 27 repetitions on a 149 s set of 70 fast ones -- 54 lobes for 70 repetitions,
because the residual offset left by the polynomial detrend held consecutive repetitions
above zero so they never separated. Re-centring the velocity on a 20 s moving average
restores the crossings.

Total error across all of it, against what was tapped: 122 for the peak rule the phone
was running, 39 for what the repository holds now. The sets recorded last were a holdout
-- they existed before the fix was measured against them, and they are what caught the
merging.

## The holdout: 27 to 29 November

The thirteen sets from 11-27 17:55 on were recorded after the counter had settled, and
none of them was used to choose a rule or a constant. The phone counted them with the
rules this repository holds, all but the pass on Stop, so their `counted` column is
the counter itself and not a predecessor.

| | 38 sets, 746 reps | holdout, 13 sets, 218 reps |
|---|---|---|
| the phone, at the time | 129 (17.3 %), peak rule | 14 (6.4 %) |
| the counter as it is now | 17 (2.3 %) | 12 (5.5 %) |
| offline, whole set at once | 58 (7.8 %) | 24 (11.0 %) |

On sets it had not seen the error more than doubled. 2.3 % is what these rules achieve
on the recordings that shaped them; 5.5 % is the better estimate of what they achieve.

Replaying the exported sets through `repper.streaming` the way the phone ran then, an
analysis every 250 ms and nothing on Stop, reproduces the phone: the same count on 24
of the 25 sets exported in those days, tapped or not, and the same repetition times to
within 0.05 s on nearly all of them. The one exception, an untapped set, is one off,
which is where the phone's timer and a replay's even cadence part. The replay used to
make one more analysis after the last sample than the phone ever did, which flattered it
by two repetitions over the 51 sets; that is gone.

**Truth corrections.** Two sets were tapped twice at one top, with no bottom tap between
the two: 11-27 21:04 at 5.0 and 5.2 s (44 taps, 43 repetitions) and 11-28 13:55 at 39.5
and 40.2 s (5 taps, 4). The taps are kept as recorded; `trueReps` and `trueRepsNote`
carry the correction. 11-27 19:31 is missing one bottom tap, which changes nothing.
11-28 13:30, a measurement set with no taps at all, is not here.

### What the holdout found

Four causes, by what they cost. Only the first is fixed.

**A repetition finished just before Stop was lost.** It had been seen once and was
waiting for its second sighting when the data ended. On Stop the counter now makes one
last pass in which a lobe that has closed inside the data counts on a single sighting; a
lobe still open does not. Three sets regain their last repetition (11-26 18:56,
11-27 21:04, 11-29 00:29), none changes otherwise: 32 → 29 over all 51.

**A commit is withdrawn by a merge that lasts one analysis.** Near the window's right
edge two repetitions can fall into one lobe in one analysis and be two again in the
next, 0.26 s later: 11-28 13:09 at 33.6 s alternates between two lobes of about 90 cm
and one of 300 cm. Committing takes two consecutive sightings, withdrawing takes one, so
the merge wins often enough to cost a repetition. 11-27 21:04 loses three this way and
11-26 18:56 three more. (11-26 18:58 misses three as well, but those were never
committed: a different failure.) While it happens the count runs
24 → 25 → 24 → 25, and the voice says the number again each time it comes back: 28
repeated announcements across 11 of the 51 sets. Merging cannot simply go: without it
the total rises by 17, because splitting is real too. Requiring two analyses to
withdraw changes the total by nothing. The cause is that the segmentation near the
right edge is unstable, where the detrend and the recentring see only one side.

**A tempo that more than doubles after a long slow stretch falls inside the merge
tolerance.** The tolerance is 0.45 of the median gap over every repetition so far.
11-27 17:55 runs at seven to fifteen seconds a repetition for 90 s, then speeds up to
about three: the tolerance is 4.2 s by then, and the peaks at 108.5, 114.8 and 120.4 s, stable across
every analysis at 30 to 55 cm, are each taken for the repetition before them. Treating
each lobe as its own repetition, with no time tolerance at all, counts this set right
and adds four on the two super-slow sets below: one worse overall. A median over the
last four gaps instead: four worse.

**The start of a super-slow set counts wobbles.** At ten seconds or more per repetition
the first window is shorter than a repetition, the detrend takes most of the movement
out, and what is left are lobes of 0 to 2 cm, which pass a bar set relative to lobes of
0 to 2 cm. 11-28 13:55 and 11-29 00:35 gain two each. A floor on the distance would also
reject the real first repetition, which measures 2 cm at that moment too.

### The distance per repetition

The app shows how far the load moved, from the lobe at the moment it is committed. Two
analyses of the same data, the app's and one over the whole set, put it at 0.6 to 1.7
times each other at tempos up to 5 s per repetition, and the app's figure is about half
the other's above that, where the lobe is measured while it is still close to the
window's edge. Neither has been compared with a measured stack travel, so neither is
the right one; what this shows is the size of the uncertainty.
