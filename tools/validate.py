"""Validate the layout without Blender.   python tools/validate.py [--stage N]"""

from __future__ import annotations

import argparse
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT))

from garage_kit.stages import LATEST, build_plan  # noqa: E402
from garage_kit.validate import estimate_tris, validate  # noqa: E402


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--stage", type=int, default=LATEST)
    args = ap.parse_args()
    plan = build_plan(args.stage)
    errors, warns = validate(plan)
    print(f"Stage {plan.stage}: {len(plan.rooms)} rooms, {len(plan.walls)} walls, "
          f"{len(plan.solid_boxes())} solid boxes, {len(plan.markers)} markers, "
          f"~{sum(estimate_tris(plan).values())} tris")
    for wl in plan.walls:
        print(f"  {wl.name:22s} {wl.axis}-wall  span {wl.lo:g}..{wl.hi:g}  h={wl.h:g} t={wl.t:g}  "
              f"openings={len(wl.spec.openings)} pieces={len(wl.piece_ranges())}")
    for w in warns:
        print(f"[warn]  {w}")
    for e in errors:
        print(f"[ERROR] {e}")
    print("OK" if not errors else f"FAILED: {len(errors)} error(s)")
    return 1 if errors else 0


if __name__ == "__main__":
    raise SystemExit(main())
