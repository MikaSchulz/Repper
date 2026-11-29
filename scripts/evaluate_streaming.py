#!/usr/bin/env python3
"""Score the counter the app runs against hand-tapped ground truth.

    python3 scripts/evaluate_streaming.py [samples/real] [--offline] [--csv out.csv]

`scripts/evaluate_exports.py` scores the offline pipeline, which sees a whole set at
once. This one replays each recording through `repper.streaming.RepCounter` at the app's
own update cadence, so the number it reports is the number the phone would have shown.

With `--offline` it reports both, side by side, which is the only way to see what the
window, the frontier and the two-sightings rule are worth.
"""
from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path

import numpy as np

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "src"))

from repper.io import load                                    # noqa: E402
from repper.pipeline import detect_reps                       # noqa: E402
from repper.streaming import count_recording                  # noqa: E402


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("directory", nargs="?", default=str(ROOT / "samples" / "real"))
    ap.add_argument("--offline", action="store_true",
                    help="also run the offline pipeline, for comparison")
    ap.add_argument("--csv", help="write the per-recording table here")
    args = ap.parse_args()

    d = Path(args.directory)
    index = json.loads((d / "index.json").read_text())
    rows = []

    for rec in index:
        raw = rec.get("rawFile")
        if not raw or not (d / raw).exists():
            continue
        t, x, y, z = load(d / raw)
        truth = int(rec.get("trueReps") or 0)
        live = count_recording(t, x, y, z).count
        off = detect_reps(t, x, y, z).count if args.offline else None
        rows.append({"file": raw, "label": (rec.get("label") or "").strip(),
                     "duration_s": round(float(t[-1]), 1), "truth": truth,
                     "app_at_the_time": int(rec.get("count") or 0),
                     "streaming": live, "offline": off})
        flag = "" if abs(live - truth) <= 1 else "  <-"
        line = (f"{raw[-14:-4]}  {float(t[-1]):6.1f}s  truth {truth:3d}  "
                f"streaming {live:3d}")
        if off is not None:
            line += f"  offline {off:3d}"
        print(line + flag)

    if not rows:
        print("nothing to score")
        return

    n = len(rows)
    reps = sum(r["truth"] for r in rows)
    err_live = sum(abs(r["streaming"] - r["truth"]) for r in rows)
    err_then = sum(abs(r["app_at_the_time"] - r["truth"]) for r in rows)
    print(f"\n{n} recordings, {reps} tapped repetitions")
    print(f"  streaming, as the app counts     {err_live:4d}"
          f"   ({100 * err_live / reps:.1f} %)")
    if args.offline:
        err_off = sum(abs(r["offline"] - r["truth"]) for r in rows)
        print(f"  offline, whole set at once       {err_off:4d}"
              f"   ({100 * err_off / reps:.1f} %)")
    print(f"  what the app counted at the time {err_then:4d}"
          f"   ({100 * err_then / reps:.1f} %)")

    worst = sorted(rows, key=lambda r: -abs(r["streaming"] - r["truth"]))[:5]
    print("\nfurthest off:")
    for r in worst:
        print(f"  {r['file'][-14:-4]}  truth {r['truth']:3d}  "
              f"streaming {r['streaming']:3d}  {r['label'][:40]}")

    if args.csv:
        keys = list(rows[0])
        out = [",".join(keys)]
        out += [",".join(str(r[k]) for k in keys) for r in rows]
        Path(args.csv).write_text("\n".join(out) + "\n")
        print(f"\nwrote {args.csv}")


if __name__ == "__main__":
    main()
