# Real recordings with hand-tapped ground truth

Seventy-eight sets recorded with the app between 24 and 29 November 2026: 1314
repetitions with a known true count, three sets of a phone left motionless, five with a
measured travel.

The first 56 were mostly moved up and down by hand at varying tempo, with a tap at the
top and at the bottom of each repetition put in while moving. The 38 of those up to 27
November 16:52 are the sets the counter was developed on; the 18 after them are a
holdout, recorded once the rules had settled and never used to choose one. See [the
holdout](#the-holdout-27-to-29-november). The last 22 were lifted on machines in a gym,
the phone on the weight stack. See [machine sets](#machine-sets-29-november).

These are the first recordings in this project that are neither synthetic nor
out-of-domain. Everything before them was generated from the published phase-duration
tables, which is circular — tuning a detector against a generator measures the
generator. A threshold that survives these files has met something the generator did
not produce.

## Files

`index.json` holds one record per set: what the detector counted (`count`), the
repetition times it committed (`repTimes`), the taps (`manualMarks` at the top,
`manualBottoms` at the bottom), and `trueReps`, which follows the top taps. Each record
names its raw signal in `rawFile`. Three records carry a `trueRepsNote`: two hold a
double tap, kept as recorded, with `trueReps` one less than the taps say; the third
explains a movement made before the taps begin. Five carry `measuredTravel` [m], the
distance the load was moved, measured for that set.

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
| 11-29 10:39 | 6 | 6 | 4.4 s | 27 s | 40cm hub |
| 11-29 10:40 | 6 | 6 | 4.0 s | 24 s | 60 cm hub |
| 11-29 10:42 | 20 | 20 | 2.0 s | 42 s | 10 cm hub schnell |
| 11-29 10:43 | 6 | 7 | 5.3 s | 37 s | 10 cm hub langsam |
| 11-29 10:44 | 12 | 12 | 3.0 s | 36 s | 30 cm hub |
| 11-29 12:57 | 18 | 18 | 3.7 s | 73 s | — |
| 11-29 14:20 | 17 | 18 | 2.2 s | 47 s | Lat 45 |
| 11-29 14:23 | 19 | 19 | 3.1 s | 64 s | Lat 53 |
| 11-29 14:26 | 14 | 14 | 3.1 s | 50 s | Lat 53 |
| 11-29 14:28 | 10 | 10 | 3.4 s | 38 s | Lat 53 |
| 11-29 14:31 | 15 | 15 | 3.2 s | 53 s | Ruder am Gerät 45 |
| 11-29 14:33 | 11 | 11 | 3.0 s | 38 s | Ruder am Gerät 45 |
| 11-29 14:37 | 15 | 15 | 3.4 s | 55 s | Ruder am Gerät 45 |
| 11-29 14:42 | 16 | 16 | 2.6 s | 51 s | Reverse fly 35 |
| 11-29 14:45 | 10 | 10 | 3.0 s | 36 s | Reverse fly 30 |
| 11-29 14:49 | 10 | 10 | 3.0 s | 45 s | Reverse fly 30 |
| 11-29 14:53 | 18 | 18 | 4.5 s | 84 s | Bizeps SZ 40 |
| 11-29 14:56 | 12 | 12 | 4.1 s | 60 s | Bizeps SZ 45 |
| 11-29 14:59 | 11 | 11 | 4.2 s | 51 s | Bizeps SZ 45 |
| 11-29 15:05 | 13 | 13 | 4.3 s | 59 s | Hammer curl cable 35 |
| 11-29 15:08 | 10 | 10 | 3.8 s | 46 s | Hammer curl cable 40 |
| 11-29 15:11 | 16 | 16 | 3.1 s | 59 s | Back extension 50 |
| 11-29 15:14 | 14 | 14 | 3.4 s | 54 s | Back extension 50 |
| 11-29 15:17 | 10 | 10 | 3.1 s | 40 s | Back extension 55 |
| 11-29 15:20 | 20 | 20 | 3.2 s | 67 s | Core Extension |
| 11-29 15:23 | 13 | 13 | 3.9 s | 52 s | Core Extension |
| 11-29 15:26 | 8 | 8 | 3.8 s | 32 s | Core Extension |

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

The eighteen sets from 11-27 17:55 on were recorded after the counter had settled, and
none of them was used to choose a rule or a constant. The phone counted them with the
rules this repository holds, all but the pass on Stop, so their `counted` column is
the counter itself and not a predecessor.

| | 38 sets, 746 reps | holdout, 18 sets, 268 reps |
|---|---|---|
| the phone, at the time | 129 (17.3 %), peak rule | 15 (5.6 %) |
| the counter as it is now | 17 (2.3 %) | 13 (4.9 %) |
| offline, whole set at once | 58 (7.8 %) | 25 (9.3 %) |

On sets it had not seen the error more than doubled. 2.3 % is what these rules achieve
on the recordings that shaped them; 4.9 % is the better estimate of what they achieve.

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
11-28 13:30, a measurement set with no taps at all, is not here. 11-29 10:43 has six top
taps and seven bottom taps, and the signal one more 10 cm up-and-down at 1.0 s, before
the first tap at 5.5 s; the counter and the offline pass both count seven. Probably a
repetition made before tapping began, but the taps say six and that is what stands.

## Machine sets: 29 November

Twenty-two sets from one gym session, the phone lying on the weight stack: lat
pulldown, seated row, reverse fly, biceps curl with an SZ bar, hammer curl on a cable,
back extension and core extension, plus one unlabelled set at 12:57. 300 repetitions,
2.2 to 4.5 s each, the load moving 28 to 63 cm. Only 12:57 and 14:20 carry taps. For the
rest the true count was entered after the set in the history, whose stepper starts at
the app's count: confirming that count takes a tap on + and one on −, so agreeing was a
decision, but one made by someone who had just seen the number.

| | errors over 300 repetitions |
|---|---|
| the phone, at the time | 1 |
| the counter as it is now | 0 |
| offline, whole set at once | 2 |

The phone's one is 14:20, the lat pulldown at 45. It counted the grip that lifts the
stack off its rest, at 3.3 s, 1.3 s before the first tapped repetition: the case of
issue #1. The replay does not count it; that commit sits at the edge of the two-sightings
rule, where the phone's timer and the replay's even cadence part.

What these sets do not contain: no pause inside a set longer than 7 s (#2), no partial
repetition (#3), and no pickup before Stop (#4). After the last repetition the phone lay
still for 3 to 14 s before Stop, and nothing was counted in that time.

On tilt, for #4: on the stack machines the direction of gravity in the phone's own axes
moved by 0.1° (p95) over the whole set. On the core extension the phone tilted by 60 to
73° (p95) during each set and by up to 175° near its end, and those three sets are
counted right. A rule that stops counting once the phone tilts would have stopped all
three within their first seconds. Tilt can only tell a pickup if the phone is known to
lie on a stack, and nothing tells the counter that.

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
withdraw changes the total by nothing.

The mechanism is the recentring. Its 20 s moving average reaches 10 s past the newest
sample, and the moving average fills that stretch with the newest sample repeated. So
near the edge the zero line follows whatever phase the movement is in at that instant:
on 11-28 13:09 the line under the trough between the repetitions at 32.3 and 33.6 s
reads +0.94, +0.61, +0.16, -0.16, -0.16, +0.65 m/s in six analyses 0.26 s apart, and
the two lobes merge whenever it drops. The same swing is what merges the halves of a
slow repetition that has split, which is why merging cannot simply go. Measured over the
56 sets, against 30 errors as things stand:

| change | errors |
|---|---|
| merge only on lobes ending 3, 5 or 10 s before the edge | 31, 31, 32 |
| merge only on a lobe that a later whole lobe follows | 33 |
| moving average over the samples that exist, no repeated edge sample | 37 |
| the same, and no merging | 65 |
| no merging | 46 |
| lobes joined when the load sinks less than 0.3 / 0.5 / 0.7 of the smaller rise between them, no merging | 40 / 44 / 57 |
| the same, with merging | 195 / 407 / 538 |

The first wins back two of the three repetitions 11-27 21:04 loses and costs the slow
sets about as much; the second costs them without winning anything. Both cut the
repeated announcements, from 28 to between 17 and 23. None is an improvement. The sets
this class costs most on, 11-27 21:04 and 11-28 13:09, move the phone 55 to 75 cm at 1
to 1.5 s a repetition, by hand; a weight stack seldom travels that far that fast, so
recordings on a machine are what would tell whether this class matters there at all.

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

The five sets of 11-29 10:39 to 10:44 were moved over a measured distance: 10 cm twice,
fast and slow, then 30, 40 and 60 cm. Against those, the integral itself is right. One
analysis over the whole set puts the set's median at 1.01 to 1.04 times the measurement,
0.88 on the 40 cm set, and the middle 80 % of its single repetitions within 0.90 to
1.15.

What was wrong was the moment the app read it. It took the distance from the analysis
that committed the repetition, when the lobe sits at the newest edge of the window, and
the middle 80 % of single repetitions came out at 0.65 to 1.68 times the measurement,
and the fast 10 cm set's median at 1.56; the phone and the replay disagreed on single
repetitions by up to 31 cm, depending on which pass happened to commit them. Every
analysis that
sees a repetition's lobe whole now reads it again, and the reading taken farthest from
the window's edges stands: set medians 0.88 to 1.04, single repetitions mostly within
0.87 to 1.12 (the middle 80 %). Re-reading on the last sighting is as good on these
short sets but worse on long ones, where the last sighting is at the window's other
edge; the median of all sightings is worse on these and no better on long ones.

All five sets are shorter than the window. On longer ones the reading can only be
compared with the whole-set analysis, which it matches to 0.91 to 1.10 per set.
