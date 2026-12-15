"""Stage 4 — signage, hero display cars, deferred props, collision proxies.

Built on the cumulative Stage 1-3 plan (`prev`) with s4_site.Site4, which
re-derives every Stage 3 clearance zone, lane corridor and solid. Sub-modules:

  s4_stations.py   window-tint station (Paint), roll-cage display + jig (Engine),
                   dyno safety fence (Exhaust; open at the drive-in end)
  s4_cars.py       hero display cars on lifts / alignment rack / dyno rollers,
                   ANC_CarSpawn_* pads (anchors + floor brackets + labels) on open slots
  s4_signs.py      wing / door / section / zone / facade signs + hanging arrow boards
  s4_prompts.py    ProximityPrompt text (prompt / prompt_object) on every interactive
                   prop; earlier-stage props via Plan.prop_updates
  s4_collision.py  COL_* proxies for every complex prop def (Stages 3 + 4)

Order matters: stations and cars first (props), then signs (they avoid props
and the hanging boards avoid the lights), collision proxies last.
"""

from __future__ import annotations

from dataclasses import replace

from ..config import GROUPS_S4
from ..plan import Plan
from . import s4_cars, s4_collision, s4_prompts, s4_signs, s4_stations
from .s4_site import Site4


def build(prev: Plan) -> Plan:
    site = Site4(prev)
    s4_stations.build(site)
    s4_cars.build(site)
    s4_signs.build(site)
    prompt_updates = s4_prompts.build(site, prev)
    defs = dict(prev.prop_defs)
    defs.update(site.defs)
    collision = s4_collision.build(defs)
    for k, inst in enumerate(site.instances):          # Stage 4 props: stage 4, S4_* collections
        d = defs[inst.prop]
        group = GROUPS_S4["Lobby"] if d.kind == "hero_car" else GROUPS_S4.get(inst.room, inst.group)
        site.instances[k] = replace(inst, stage=4, group=group)
    return Plan(stage=4, markers=list(site.out_markers) + list(site.new_clearances),
                assemblies=list(site.assemblies), prop_defs=dict(site.defs), props=list(site.instances),
                signs=list(site.signs), collision=collision, prop_updates=prompt_updates)
