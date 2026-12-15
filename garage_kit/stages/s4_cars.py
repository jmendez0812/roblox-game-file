"""Stage 4 — hero display cars + player car spawn pads.

Four stylised, mid-poly static car shells with distinct silhouettes (built
from convex prisms, ~0.6-0.9k tris each, no wheel/body overlaps):

  WidebodyCoupe   bolt-on flares (+0.4 per side), big GT wing, splitter
  GTTrackCar      long low nose, fastback cabin, swan-neck-style wing
  TunerSedan      upright 4-door cabin, flat trunk with a ducktail
  Supercar        very low wedge, cab-forward bubble, raised fenders, falling engine cover

Local frame (plan.PropDef): origin on the floor under the car's centre,
FRONT (nose) toward -Y, width along X. Wheels sit just outside a central tub
(|x| <= TUB); outer body panels are cut away around each wheel, fenders sit
above the tyre top, so tyres only ever touch the body side.

Placement (`build`): one hero car on two lobby lifts per side, on the
alignment rack and on the dyno rollers. Each car is dropped onto its host with
an exact SAT settle (tyres rest ON runways / turn plates / rollers). Every
slot WITHOUT a hero car becomes a player spawn pad: an ANC_CarSpawn_* anchor
at the lift deck height (forward = nose direction, toward the aisle and the
track exits), teal corner brackets and a floor label.
"""

from __future__ import annotations

import math
from dataclasses import dataclass
from functools import lru_cache

from ..config import CLEARANCE, GROUPS_S4
from ..geom import Prism, clip_halfplane, clean_polygon
from ..plan import Marker, SignSpec
from ..propkit import PB, cyl, side_profile
from .s2_site import asm
from .s3_exhaust import WELL
from .s4_site import Site4

TUB = 2.3            # |x| of the central tub's side faces (= tyre inner faces)
TIRE_A = 1.15        # tyre apothem (radius ~1.19): 2.3-stud wheels
TIRE_W = 0.85
WHEELBASE = 9.5
RIDE = 0.45          # body underside


@dataclass(frozen=True)
class Style:
    name: str
    length: float
    nose_h: float          # top of the nose
    belt: float            # beltline (top of the body sides / tub)
    tail_h: float          # top of the rear face
    roof: float            # roof top
    cabin: tuple[float, float, float, float]   # windscreen base y, rear glass base y, roof front y, roof rear y
    flare: float = 0.0     # extra outer panel width (widebody)
    wing: bool = False
    ducktail: bool = False
    fender_h: float = 0.0  # supercar: fenders rise above the hood


STYLES = {
    "WidebodyCoupe": Style("WidebodyCoupe", 15.6, 1.8, 2.75, 2.75, 4.3, (-2.2, 3.6, -0.6, 2.4), flare=0.4, wing=True),
    "GTTrackCar":    Style("GTTrackCar", 16.0, 1.5, 2.6, 2.6, 4.1, (-2.0, 4.6, -0.2, 2.2), wing=True),
    "TunerSedan":    Style("TunerSedan", 16.0, 2.2, 2.95, 2.95, 4.8, (-3.0, 3.8, -1.6, 2.8), ducktail=True),
    "Supercar":      Style("Supercar", 15.4, 1.35, 2.35, 1.9, 3.75, (-2.8, 1.6, -1.2, 0.8), fender_h=2.75),
}
RIMS = {"WidebodyCoupe": "M_Metal_Bronze", "GTTrackCar": "M_Paint_Black", "TunerSedan": "M_Chrome",
        "Supercar": "M_Metal_Titanium"}


def _clip(poly, clips):
    for q, n in clips:
        poly = clip_halfplane(poly, q, n)
    return clean_polygon(poly)


@lru_cache(maxsize=None)
def hero_car(style: str, paint: str):
    """A static showcase shell. paint = colour word of an M_CarPaint_<paint> slot."""
    s = STYLES[style]
    pb = PB(f"Hero{style}{paint}", "hero_car", note="static showcase shell; nose toward local -Y")
    B, G, Tr, Rm, Hl, Tl, Cb = (pb.piece("Body", f"M_CarPaint_{paint}", "Precise"),
                                pb.piece("Glass", "M_Glass_Car", "None"),
                                pb.piece("Tires", "M_Rubber_Tire", "Hull"), pb.piece("Rims", RIMS[style], "None"),
                                pb.piece("Headlights", "M_Light_Emissive", "None"),
                                pb.piece("Taillights", "M_Light_Red", "None"), pb.piece("Trim", "M_Carbon", "None"))
    L2 = s.length / 2
    yw0, yw1, yr0, yr1 = s.cabin
    outer = TUB + TIRE_W + 0.1 + s.flare
    # lower body side profile (y, z): vertical nose + tail faces, hood slope, flat deck under the cabin
    prof = clean_polygon([(-L2, RIDE + 0.3), (-L2 + 0.5, RIDE), (L2 - 0.4, RIDE), (L2, RIDE + 0.4), (L2, s.tail_h),
                          (yw1, s.belt), (yw0, s.belt), (-L2 + 0.35, s.nose_h), (-L2, s.nose_h - 0.25)])
    pb.add(B, side_profile(prof, -TUB, TUB))                                      # central tub
    wheels = (-WHEELBASE / 2, WHEELBASE / 2)
    gap = TIRE_A / math.cos(math.pi / 12) + 0.12                                  # tyre radius + clearance
    cuts = [-1e9, wheels[0] - gap, wheels[0] + gap, wheels[1] - gap, wheels[1] + gap, 1e9]
    for sx in (-1, 1):
        xa, xb = sorted((sx * TUB, sx * outer))
        for k in range(0, 5, 2):                                                  # panels between the wheel arches
            sec = _clip(prof, [((cuts[k], 0.0), (-1.0, 0.0)), ((cuts[k + 1], 0.0), (1.0, 0.0))])
            if len(sec) >= 3:
                pb.add(B, side_profile(sec, xa, xb))
        for yw in wheels:                                                         # fenders above the tyre tops
            top_z = 2 * TIRE_A + 0.12
            sec = _clip(prof, [((yw - gap, 0.0), (-1.0, 0.0)), ((yw + gap, 0.0), (1.0, 0.0)),
                               ((0.0, top_z), (0.0, -1.0))])
            if s.fender_h > 0 or len(sec) < 3:
                fh = max(s.fender_h, top_z + 0.4)
                sec = [(yw - gap, top_z), (yw + gap, top_z), (yw + gap - 0.4, fh), (yw - gap + 0.4, fh)]
            pb.add(B, side_profile(sec, xa, xb))
        # tyre + rim (rim face flush with the tyre's outer face)
        for yw in wheels:
            pb.add(Tr, cyl((sx * (TUB + TIRE_W / 2), yw, TIRE_A), TIRE_A, TIRE_W, "x", n=12))
            pb.add(Rm, cyl((sx * (TUB + TIRE_W + 0.05), yw, TIRE_A), TIRE_A * 0.68, 0.1, "x", n=12))
    # cabin: glass trapezoid on the flat deck, roof plate on top
    xg = TUB - 0.25
    pb.add(G, side_profile([(yw0, s.belt), (yw1, s.belt), (yr1, s.roof - 0.2), (yr0, s.roof - 0.2)], -xg, xg))
    pb.add(B, side_profile([(yr0, s.roof - 0.2), (yr1, s.roof - 0.2), (yr1 - 0.1, s.roof), (yr0 + 0.1, s.roof)],
                           -xg, xg))
    for sx in (-1, 1):                                                            # mirrors
        xa, xb = sorted((sx * (TUB + 0.3), sx * (outer + 0.2)))
        pb.box(B, xa, yw0 + 0.25, s.belt, xb, yw0 + 0.65, s.belt + 0.35)
    # lights: on the vertical nose / tail faces
    zf0, zf1 = RIDE + 0.3, s.nose_h - 0.25
    for sx in (-1, 1):
        xa, xb = sorted((sx * 1.2, sx * (outer - 0.3)))
        pb.box(Hl, xa, -L2 - 0.08, zf1 - 0.32, xb, -L2, zf1 - 0.05)
    pb.box(Cb, -1.0, -L2 - 0.08, zf0 + 0.05, 1.0, -L2, zf1 - 0.1)          # grille
    pb.box(Tl, -(outer - 0.2), L2, s.tail_h - 0.5, outer - 0.2, L2 + 0.08, s.tail_h - 0.2)
    pb.box(Cb, -outer, -L2 - 0.35, RIDE - 0.08, outer, -L2 + 1.2, RIDE)                # splitter under the nose
    if s.wing:                                                                    # rear wing on the flat deck
        yw_a, yw_b = L2 - 1.9, L2 - 0.2
        for sx in (-1, 1):
            xa, xb = sorted((sx * 1.3, sx * 1.5))
            pb.box(Cb, xa, L2 - 1.3, s.tail_h, xb, L2 - 0.9, s.tail_h + 1.0)
        pb.add(Cb, side_profile([(yw_a, s.tail_h + 1.05), (yw_b, s.tail_h + 1.0), (yw_b, s.tail_h + 1.25),
                                 (yw_a + 0.3, s.tail_h + 1.2)], -outer + 0.1, outer - 0.1))
        for sx in (-1, 1):                                                        # endplates
            xa, xb = sorted((sx * (outer - 0.1), sx * outer))
            pb.box(Cb, xa, yw_a - 0.1, s.tail_h + 0.75, xb, yw_b + 0.1, s.tail_h + 1.5)
    if s.ducktail:
        pb.add(B, side_profile([(L2 - 1.2, s.tail_h), (L2, s.tail_h), (L2, s.tail_h + 0.35)], -outer, outer))
    return pb.build()


# (style, paint) per host, in order: lobby lifts (W, W, E, E), alignment rack, dyno
LINEUP = [("WidebodyCoupe", "Purple"), ("TunerSedan", "Silver"), ("Supercar", "Orange"), ("GTTrackCar", "Red"),
          ("TunerSedan", "Blue"), ("Supercar", "Lime")]
HERO_SLOT_INDEX = (1, 4)          # per lobby side, sorted south -> north: 2nd and 5th slot get a hero car


def _rot(yaw: float, x: float, y: float):
    a = math.radians(yaw)
    return (x * math.cos(a) - y * math.sin(a), x * math.sin(a) + y * math.cos(a))


def _spawn_pad(site: Site4, slot: Marker, deck: float, n: int) -> None:
    """ANC_CarSpawn_* anchor + teal corner brackets + floor label for an open slot."""
    tag = slot.name.removeprefix("SLOT_")
    fx, fy = slot.forward[0], slot.forward[1]
    x, y, _ = slot.position
    along = slot.size[0] if abs(fx) > abs(fy) else slot.size[1]      # slot extent along the car
    across = slot.size[1] if abs(fx) > abs(fy) else slot.size[0]
    site.out_markers.append(Marker(f"ANC_CarSpawn_{tag}", "anchor", (x, y, deck), (fx, fy, 0.0), (7.0, 16.0, 1.0),
                                   (("slot", slot.name), ("deck", f"{deck:g}"), ("pad", str(n))),
                                   group=GROUPS_S4["markers"]))
    # brackets inset 0.8 from the slot edges (the Stage 2 outline is 0.4 inside the edge):
    # an L per corner = an arm along X + an arm along Y, meeting without overlap
    inset, arm, wid = 0.8, 2.0, 0.4
    hx, hy = slot.size[0] / 2 - inset, slot.size[1] / 2 - inset
    prisms = []
    for sx in (-1, 1):
        for sy in (-1, 1):
            cx, cy = x + sx * hx, y + sy * hy              # outer corner of the L
            ix, iy = -sx, -sy                              # inward
            xa, xb = sorted((cx, cx + ix * arm))
            ya, yb = sorted((cy, cy + iy * wid))
            prisms.append(Prism.box((xa, ya, 0.0), (xb, yb, 0.05)))
            xa, xb = sorted((cx, cx + ix * wid))
            ya, yb = sorted((cy + iy * wid, cy + iy * arm))
            prisms.append(Prism.box((xa, ya, 0.0), (xb, yb, 0.05)))
    site.add_assembly(asm(f"MRK_CarSpawn_{tag}", GROUPS_S4["floor"], "M_Paint_Teal", prisms, kind="floor_marking",
                          collide=False, skip_bottom=True, stage=4, props=(("slot", slot.name),)))
    # floor label between the lift ramps and the slot's front edge (read from the aisle)
    lc = (x + fx * (along / 2 - 1.3), y + fy * (along / 2 - 1.3), 0.06)
    site.signs.append(SignSpec(f"SGN_CarSpawn_{tag}", "spawn_pad", f"CAR SPAWN {n:02d}", f"MRK_CarSpawn_{tag}",
                               lc, (0.0, 0.0, 1.0), (across - 6.0, 1.4), "M_Neon_Teal", up=(-fx, -fy, 0.0),
                               room="Lobby"))


def build(site: Site4) -> None:
    lineup = iter(LINEUP)
    slots = site.markers("slot")
    lifts = {dict(i.props).get("slot"): i for i in site.prev.props if dict(i.props).get("slot")}
    probe = hero_car(*LINEUP[1])                         # a typical car for spawn-pad deck heights
    heroes = set()
    for side in (-1, 1):
        ss = sorted((m for m in slots if m.position[0] * side > 0), key=lambda m: m.position[1])
        for k in HERO_SLOT_INDEX:
            if k < len(ss):
                heroes.add(ss[k].name)
    spawn_n = 0
    for m in sorted(slots, key=lambda m: (m.position[0] > 0, m.position[1])):
        host = lifts.get(m.name)
        yaw = host.yaw if host else 0.0
        if m.name in heroes:
            d = hero_car(*next(lineup))
            z = site.settle(d, "Lobby", m.position[:2], yaw, 0.0)
            if z is not None:
                site.place_fine(d, "Lobby", (m.position[0], m.position[1], z), yaw, exact=True,
                                props=(("slot", m.name), ("host", host.name if host else ""), ("hero", "removable")))
        else:
            spawn_n += 1
            z = site.settle(probe, "Lobby", m.position[:2], yaw, 0.0)
            _spawn_pad(site, m, z if z is not None else 0.0, spawn_n)
    # alignment rack (car backed in: nose toward the bay door = same yaw as the rack)
    for rack in [i for i in site.prev.props if i.prop == "AlignmentRack"]:
        d = hero_car(*next(lineup))
        z = site.settle(d, rack.room, rack.position[:2], rack.yaw, 2.0)
        if z is not None:
            site.place_fine(d, rack.room, (rack.position[0], rack.position[1], z), rack.yaw, exact=True,
                            props=(("host", rack.name), ("door", dict(rack.props).get("door", "")),
                                   ("hero", "removable")))
    # dyno: nose away from the door (dyno local +Y), rear axle over the roller well
    for dyno in [i for i in site.prev.props if i.prop == "DynoBay"]:
        d = hero_car(*next(lineup))
        off = (WELL[1] + WELL[3]) / 2 + WHEELBASE / 2
        dx, dy = _rot(dyno.yaw, 0.0, off)
        xy = (dyno.position[0] + dx, dyno.position[1] + dy)
        yaw = (dyno.yaw + 180.0) % 360.0
        z = site.settle(d, dyno.room, xy, yaw, 1.0)
        if z is not None:
            site.place_fine(d, dyno.room, (xy[0], xy[1], z), yaw, exact=True,
                            props=(("host", dyno.name), ("door", dict(dyno.props).get("door", "")),
                                   ("hero", "removable")))


def car_envelope(anchor: Marker) -> tuple[tuple[float, float, float], tuple[float, float, float]]:
    """World AABB a player car needs above a spawn pad (config.CLEARANCE['car'])."""
    w, ln, h = CLEARANCE["car"]
    x, y, z = anchor.position
    fx, fy = anchor.forward[0], anchor.forward[1]
    ex = (abs(fx) * ln + abs(fy) * w) / 2
    ey = (abs(fy) * ln + abs(fx) * w) / 2
    return ((x - ex, y - ey, z + CLEARANCE["car_ground"]), (x + ex, y + ey, z + h))


__all__ = ["hero_car", "STYLES", "LINEUP", "car_envelope", "TUB", "TIRE_A", "WHEELBASE"]
