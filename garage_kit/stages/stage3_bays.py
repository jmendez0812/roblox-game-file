"""Stage 3 — Bay architecture & props.

Built on the cumulative Stage 1+2 plan (`prev`). Every prop is placed by
s3_site.Site3 from earlier geometry: rooms' inner faces, OPN_* doors and
windows, SLOT_* car slots, RES_PaintBooth, ANC_* anchors, LNE_* lanes and
every Stage 1/2 solid. Site3 also emits the CLR_* clearance zones that the
validator re-checks (no prop may stand in a doorway, walkway, drive-out path,
spawn pad or on/near a floor lane).

Props are instanced: one PropDef (shared mesh per material piece) + many
PropInstances (position + yaw). Sub-modules, one per area:

  s3_common.py   workbench, tool chest, air / diagnostic carts, parts shelf
  s3_lobby.py    two-post + scissor lifts on the 14 slots, gap carts, concierge island
  s3_paint.py    paint booth fit-out, gun rack, wrap racks, swatch walls, light displays
  s3_wheels.py   wheel / tyre racks, brake boards, changer + balancer, alignment rack
  s3_engine.py   engine pallets / stand, coilover + steering boards, seats, benches
  s3_aero.py     aero pallet shelving, fender boards, bumper stand, fab bench
  s3_exhaust.py  dyno bay + console + fan + extraction, exhaust / turbo boards
  s3_south.py    parts shop, welcome desk + info kiosk, lounge & cafe
"""

from __future__ import annotations

from ..plan import Plan
from . import s3_aero, s3_engine, s3_exhaust, s3_lobby, s3_paint, s3_south, s3_wheels
from .s3_site import Site3

ORDER = (s3_lobby, s3_paint, s3_wheels, s3_engine, s3_aero, s3_exhaust, s3_south)


def build(prev: Plan) -> Plan:
    site = Site3(prev)
    for mod in ORDER:
        mod.build(site)
    return Plan(stage=3, markers=list(site.clearances), prop_defs=dict(site.defs), props=list(site.instances))
