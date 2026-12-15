"""Stage registry. build_plan(n) returns the cumulative plan for stages 1..n.

To add a stage: create stageN_<name>.py with a build(prev: Plan) -> Plan
function (it may read the earlier stages' markers, e.g. OPN_* / ZONE_* /
SLOT_*), then register it in STAGES below.
"""

from __future__ import annotations

from ..plan import Plan
from . import stage1_shell, stage2_structure, stage3_bays, stage4_polish

STAGES = {
    1: ("Shell & Layout", lambda prev: stage1_shell.build()),
    2: ("Structure, Glass, Catwalks & Lanes", stage2_structure.build),
    3: ("Bay Architecture & Props", stage3_bays.build),
    4: ("Signage, Hero Cars, Deferred Props & Collision", stage4_polish.build),
}

LATEST = max(STAGES)


def build_plan(upto: int = LATEST) -> Plan:
    if upto not in STAGES:
        raise SystemExit(
            f"Stage {upto} is not implemented yet (have: {sorted(STAGES)}). "
            "See docs/STAGES.md for the plan and CLAUDE.md for how to add a stage."
        )
    plan = Plan(stage=0)
    for n in sorted(STAGES):
        if n > upto:
            break
        _, fn = STAGES[n]
        plan.extend(fn(plan))
    return plan
