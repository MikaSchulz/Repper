# Getting the app onto an iPhone

## 1. Xcode

Install Xcode from the App Store, open it once and accept the licence; it fetches the
rest of its components on that first start. The project builds with Xcode 26.5.

## 2. Signing

```bash
open ios/Repper.xcodeproj
```

Select **Repper** at the top of the navigator, then **Signing & Capabilities**.

- **Team**: "Add an Account…", sign in with an Apple ID, pick it as the team. A free
  account is enough.
- **Bundle Identifier**: `com.mikaschulz.repper`. If Xcode cannot register it, append
  something, e.g. `com.mikaschulz.repper2`.

## 3. The phone

Connect it by cable and confirm "Trust This Computer". Developer Mode has to be on:
**Settings → Privacy & Security → Developer Mode**, which restarts the phone.

## 4. Build and install

In Xcode: pick the iPhone as the run destination and press **⌘R**. Or from the
repository root, which is how it is usually done here:

```bash
xcodebuild -project ios/Repper.xcodeproj -scheme Repper -configuration Release -destination 'generic/platform=iOS' -derivedDataPath build/dd -allowProvisioningUpdates build
```

```bash
xcrun devicectl list devices
```

```bash
xcrun devicectl device install app --device <identifier from the list> build/dd/Build/Products/Release-iphoneos/Repper.app
```

Release, not Debug: a Debug build carries debug dylibs that the watch refuses to
install.

## 5. Trust the developer

The first launch fails with "Untrusted Developer". On the phone: **Settings → General →
VPN & Device Management → your Apple ID → Trust**.

## Seven days

With a free account the provisioning profile expires after seven days and the app stops
launching. Install it again the same way; the stored sets survive.

---

## The Apple Watch

The watch app is part of the same project and builds with it. It cannot be installed
from an Intel Mac onto a watch running watchOS 27: Xcode 27 runs on Apple silicon only,
and no Xcode that runs on Intel carries the developer disk image for watchOS 27. From an
Apple-silicon Mac with a current Xcode it goes onto the paired watch along with the phone
app.

On first launch it asks for Health access. Only a running workout session lets watchOS
keep the app counting with the wrist down; without it only the mirror mode works.

The button in the middle switches between three modes:

- **Phone counts**: the phone lies on the stack, the watch shows its count and taps the
  wrist at every repetition. Start, Stop and Reset work from either side.
- **Watch on stack**: the watch, taken off, lies on the stack and counts by itself.
- **Record**: counts nothing, records acceleration and attitude at 100 Hz, asks for the
  true count afterwards and sends the file to the phone's history. It stays on the
  watch until the phone confirms it. Nothing in this repository analyses these
  recordings any more; the wrist detector was removed.

---

## Using it

**Training** is what the app opens in. Press **Start**, put the phone on top of the
weight stack, lift. How the phone lies does not matter: the counter works on the
magnitude of the acceleration. Each counted repetition vibrates and, if switched on,
is spoken; each number is said once. **Stop** makes one last pass, so a repetition
finished just before it still counts. Under the count: the set's duration and how far
the load moved per repetition, the median over the set.

**Timer**, next to Start, delays the recording by 3, 5, 10 or 15 s, time to put the
phone down and get into position. Nothing is recorded during the countdown.

**The strip above Start** takes the exercise and weight, stamped onto every set until
changed.

**History**, the list icon, keeps the last 50 sets. Each is stored on Stop, and also on
Reset, so Reset never throws a set away. Enter the true count of a set and its count
turns green when it matches and orange when not. Opening a set shows its curve with the
repetitions counted and the marks tapped: marks can be moved, added and deleted, with
zoom, pan, undo and redo.

**Settings**, the gear: vibration, the voice and a sample of it, and the watch link.

**Developer mode**, the switch at the bottom of the settings, is for checking the
counter rather than training. It unlocks:

- **Measurement mode** on the main screen: the plot and the strip under it become two
  tap areas, top and bottom of each repetition, tapped while lifting. The arrow takes
  back the last tap. The sampling rate and the phase durations appear under the count.
- **Export**: every stored set as one ZIP, each raw signal as a CSV plus an
  `index.json` with count, taps, label and mode. AirDrop it to the Mac.
- **Delete all**, under the export, so the order on offer is share first, then clear.
- **Demo**: a recorded set played back without the sensor.

## On the Mac

Unzip an export into a folder of its own and score the sets that carry a true count:

```bash
python3 scripts/evaluate_streaming.py <folder> --offline
```

Sets without a true count are scored against zero, so leave them out or enter the count
first. A single recording through the offline pipeline:

```bash
PYTHONPATH=src python3 -m repper.cli <file.csv> --verbose
```

## Good to know

**No permission prompt.** The raw accelerometer needs none on iOS. The display stays on
while a set is recorded.

**Language.** German and English, following the phone (per app under Settings › Apps ›
Repper › Language); any other language gets English. The code holds the English
strings, the German ones live in `Shared/Localizable.xcstrings`, the Info.plist texts
in one `InfoPlist.xcstrings` per target. Xcode adds a new string to the catalogue when
it builds; only the German has to be filled in.
