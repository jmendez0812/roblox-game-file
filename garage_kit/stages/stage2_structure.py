"""Stage 2 — Structure, glass, catwalks & lanes.

Built on top of the cumulative Stage 1 plan (`prev`): every placement is
derived from Stage 1 rooms, resolved walls and markers (OPN_*, SLOT_*,
RES_Mezzanine, ZONE_*) and the TRS_BearingLine placeholders, which the steel
trusses replace. Sub-modules (dimensions live at the top of each):

  s2_roof.py       lobby pitched roof + skylights, trusses, purlins, wing flat roofs
  s2_lights.py     hex LED clusters + linear fixtures (steel frame / Neon diffuser)
  s2_glazing.py    window / storefront / entry glazing, paint booth glass shell
  s2_doors.py      roll-up door guides, coil housings, curtains
  s2_mezzanine.py  mezzanine deck, stairs, east catwalk, railings
  s2_floor.py      colour-coded lanes, hazard stripes, slot outlines, arrows

Pure Python: returns a Plan. No bpy here.
"""

from __future__ import annotations

from ..plan import Plan
from . import s2_doors, s2_floor, s2_glazing, s2_lights, s2_mezzanine, s2_roof
from .s2_site import Site


def build(prev: Plan) -> Plan:
    site = Site(prev)
    plan = Plan(stage=2)
    roof, replaces, _ = s2_roof.build(site)
    plan.assemblies += roof
    plan.replaces += replaces
    plan.assemblies += s2_lights.build(site)
    glazing, markers = s2_glazing.build(site)
    plan.assemblies += glazing
    plan.markers += markers
    plan.assemblies += s2_doors.build(site)
    mezz, mezz_info = s2_mezzanine.build(site)
    plan.assemblies += mezz
    plan.assemblies += s2_floor.build(site, mezz_info)
    return plan
