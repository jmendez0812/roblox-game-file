"""Stage 2 — structure, glass, roll-up doors, mezzanine, floor lanes.

Pure Python (no Blender). Every check reads placement from the Stage 1 plan,
so the tests keep holding if layout.py changes.
"""

from __future__ import annotations

import pytest

from garage_kit import config
from garage_kit.geom import Prism, penetration
from garage_kit.plan import Assembly, Plan
from garage_kit.roblox_parts import prism_parts
from garage_kit.stages import LATEST, build_plan
from garage_kit.stages.s2_site import Site
from garage_kit.validate import estimate_tris, find_overlaps, validate


@pytest.fixture(scope="module")
def p1() -> Plan:
    return build_plan(1)


@pytest.fixture(scope="module")
def plan() -> Plan:
    return build_plan(2)


@pytest.fixture(scope="module")
def site(p1) -> Site:
    return Site(p1)


def _asm(plan: Plan) -> dict[str, Assembly]:
    return {a.name: a for a in plan.assemblies}


# ---- whole-plan health -----------------------------------------------------
def test_latest_stage_is_2():
    assert LATEST >= 2


def test_stage2_validates_clean(plan):
    errors, _ = validate(plan)
    assert errors == []
    assert find_overlaps(plan) == []


def test_stage1_untouched_by_stage2(p1):
    # Building stage 2 must not mutate or extend the stage 1 plan.
    again = build_plan(1)
    assert [b.name for b in again.boxes] == [b.name for b in p1.boxes]
    assert again.assemblies == [] and p1.assemblies == []
    assert validate(again)[0] == []


def test_tri_budgets(plan):
    for a in plan.assemblies:
        assert a.tri_count() < config.ROBLOX_MAX_TRIS_PER_MESH // 4, a.name
    assert sum(estimate_tris(plan).values()) <= config.STAGE_TRI_BUDGET[2]


def test_names_groups_materials(plan):
    prefixes = ("ROF_", "TRS_", "LGT_", "GLZ_", "BTH_", "DOR_", "MEZ_", "CAT_", "STR_", "LNE_", "MRK_")
    groups = set(config.GROUPS_S2.values())
    for a in plan.assemblies:
        assert a.name.startswith(prefixes), a.name
        assert a.group in groups, a.name
        assert a.material in config.MATERIALS, a.name
        assert a.stage == 2
    names = [a.name for a in plan.assemblies]
    assert len(names) == len(set(names))


# ---- roof & trusses ----------------------------------------------------------
def test_truss_placeholders_replaced(plan, p1, site):
    placeholders = [b.name for b in p1.boxes if b.kind == "truss_placeholder"]
    assert placeholders
    names = {b.name for b in plan.boxes}
    assert not names & set(placeholders)
    trusses = [a for a in plan.assemblies if a.kind == "truss"]
    assert len(trusses) == len(site.truss_lines)
    for t, line in zip(sorted(trusses, key=lambda a: a.aabb()[0][1]), site.truss_lines):
        (x0, y0, z0), (x1, y1, z1) = t.aabb()
        assert y0 < line.center[1] < y1           # sits on its bearing line
        assert site.H - 3 <= z0 <= site.H         # bottom chord hangs just under the eaves
        assert x1 - x0 > 0.9 * (site.x_in * 2)    # spans the hall


def test_every_room_is_roofed(plan):
    roofed = {a.name for a in plan.assemblies if a.kind == "roof"}
    for r in plan.rooms:
        if r.height <= 0:          # open apron
            continue
        assert f"ROF_{r.id}" in roofed or f"ROF_{r.id}_Deck" in roofed, r.id


# ---- glazing -------------------------------------------------------------------
def test_glazed_openings(plan, site):
    a = _asm(plan)
    ops = site.openings("window", "storefront", "entry")
    assert ops
    for o in ops:
        frame, glass = a[f"GLZ_{o.tag}_Frame"], a[f"GLZ_{o.tag}_Glass"]
        assert glass.material == "M_Glass" and frame.material == "M_Steel_Dark"
        for part in glass.parts:            # glass stays inside the opening
            (mn, mx) = part.aabb()
            assert mn[2] >= o.sill - 1e-6 and mx[2] <= o.top + 1e-6
    assert config.MATERIALS["M_Glass"]["transparency"] > 0
    assert "BTH_PaintBooth_Glass" in a and "RES_PaintBooth" in {m.name for m in plan.markers}


# ---- roll-up doors ---------------------------------------------------------------
def test_rollup_doors(plan, site):
    a = _asm(plan)
    ops = site.openings("track_exit", "showroom", "bay_door")
    assert sum(o.kind == "track_exit" for o in ops) == 3
    for o in ops:
        frame, curtain = a[f"DOR_{o.tag}_Frame"], a[f"DOR_{o.tag}_Curtain"]
        props = {k: float(v) for k, v in curtain.props if k.endswith("_bottom")}
        assert props["closed_bottom"] == pytest.approx(o.sill)
        assert props["closed_bottom"] <= props["rest_bottom"] <= props["open_bottom"]
        (mn, mx) = curtain.aabb()
        assert mn[2] == pytest.approx(props["rest_bottom"], abs=1e-6)
        assert mx[2] >= o.top                       # curtain reaches the head
        assert frame.aabb()[1][2] > o.top           # coil housing above the head


# ---- mezzanine -------------------------------------------------------------------
def test_mezzanine_on_reserve(plan):
    a = _asm(plan)
    res = next(m for m in plan.markers if m.name == "RES_Mezzanine")
    deck_h = float(dict(res.props).get("deck_height", 18))
    deck = a["MEZ_Deck"]
    (mn, mx) = deck.aabb()
    assert mx[2] == pytest.approx(deck_h)
    hx, hy = res.size[0] / 2, res.size[1] / 2
    assert res.position[0] - hx - 1e-6 <= mn[0] and mx[0] <= res.position[0] + hx + 1e-6
    assert res.position[1] - hy - 1e-6 <= mn[1] and mx[1] <= res.position[1] + hy + 1e-6
    for name in ("MEZ_Railing", "MEZ_ObservationGlass", "CAT_East_Deck", "STR_Mezz_Treads"):
        assert name in a
    treads = a["STR_Mezz_Treads"]
    assert treads.aabb()[1][2] == pytest.approx(deck_h, abs=1.01)
    rail_top = max(p.aabb()[1][2] for p in a["MEZ_Railing"].parts)
    assert rail_top >= deck_h + 3.4               # >= 3.4 studs guard height


# ---- floor markings --------------------------------------------------------------
def test_lanes_reach_every_wing(plan, site):
    a = _asm(plan)
    for room, mat in config.LANE_MATERIALS.items():
        if room in ("Concourse", "TrackLink"):
            continue
        lane = a[f"LNE_{room}"]
        assert lane.material == mat
        assert dict(lane.props)["room"] == room
        # the lane's far end (arrow head) lies inside its wing
        r = next(r for r in plan.rooms if r.id == room)
        (mn, mx) = lane.aabb()
        far_x = mn[0] if r.rect[2] <= site.lobby.rect[0] else mx[0]
        assert r.rect[0] - 1e-6 <= far_x <= r.rect[2] + 1e-6
        # and it starts in the entry concourse
        con = next(r for r in plan.rooms if r.id == "Concourse")
        assert mn[1] <= con.rect[3]


def test_floor_paint_is_offset_not_coplanar(plan):
    for a in plan.assemblies:
        if a.kind != "floor_marking":
            continue
        assert not a.collide and a.skip_bottom
        for p in a.parts:
            (mn, mx) = p.aabb()
            assert mn[2] >= 0 and 0 < mx[2] <= 0.1, a.name


def test_slot_lines_and_hazards(plan):
    a = _asm(plan)
    assert "MRK_Lobby_SlotLines" in a and "MRK_Lobby_Arrows" in a
    slots = [m for m in plan.markers if m.kind == "slot"]
    assert len(slots) == 14
    lines = a["MRK_Lobby_SlotLines"]
    for s in slots:   # every slot outline has paint on each side
        x, y = s.position[0], s.position[1]
        near = [p for p in lines.parts
                if abs(p.centroid()[0] - x) <= s.size[0] / 2 + 1 and abs(p.centroid()[1] - y) <= s.size[1] / 2 + 1]
        assert len(near) >= 4
    assert any(n.startswith("MRK_Hazard_Lobby_N_TrackExit") for n in a)


# ---- lights ------------------------------------------------------------------------
def test_lights_have_emissive_slots(plan):
    a = _asm(plan)
    frames = [n for n in a if n.startswith("LGT_") and n.endswith("_Frame")]
    assert frames
    for f in frames:
        d = a[f[: -len("_Frame")] + "_Diffuser"]
        assert d.material == "M_Light_Emissive" and config.MATERIALS[d.material]["roblox"] == "Neon"
        assert not d.collide
    assert sum(n.startswith("LGT_Lobby_Hex_") for n in frames) >= 5


# ---- geometry core -------------------------------------------------------------------
def test_sat_overlap_detection():
    a = Prism.box((0, 0, 0), (2, 2, 2))
    assert penetration(a, Prism.box((2, 0, 0), (4, 2, 2))) == 0          # touching
    assert penetration(a, Prism.box((1.5, 0, 0), (4, 2, 2))) == pytest.approx(0.5)
    tri = Prism.extrude([(0, 0), (4, 0), (0, 4)], "xy", 0, 2)          # diagonal face x+y=4
    assert penetration(tri, Prism.box((2.1, 2.1, 0), (3, 3, 2))) == 0
    assert penetration(tri, Prism.box((1.5, 1.5, 0), (3, 3, 2))) > 0


def test_injected_clash_is_reported(plan):
    clash = Assembly("MEZ_Test_Clash", "S2_Mezzanine", "M_Steel_Dark",
                     (Prism.box((-2, -90, 17), (2, -86, 19)),))       # through the deck
    bad = Plan(stage=2, rooms=plan.rooms, walls=plan.walls, boxes=plan.boxes,
               markers=plan.markers, assemblies=plan.assemblies + [clash])
    hits = find_overlaps(bad)
    assert hits and any("MEZ_Test_Clash" in str(h) for h in hits)


def test_roblox_parts_are_exact_for_boxes_and_triangles():
    box = prism_parts(Prism.box((0, 0, 0), (3, 6, 2)))
    assert len(box) == 1 and box[0]["shape"] == "Block" and not box[0]["approx"]
    assert tuple(round(v, 6) for v in box[0]["size"]) == (3, 2, 6)
    tri = prism_parts(Prism.extrude([(0, 0), (6, 0), (0, 3)], "xz", 0, 1))
    assert [p["shape"] for p in tri] == ["Wedge", "Wedge"] and not any(p["approx"] for p in tri)


def test_stage2_svg_shows_lanes_and_mezzanine():
    import tools.plan_svg as svg
    text = svg.generate(2)
    from garage_kit.config import LANE_MATERIALS, MATERIALS
    for room, mat in LANE_MATERIALS.items():
        if room not in ("Concourse", "TrackLink"):
            assert MATERIALS[mat]["plan"] in text, room      # lane paint drawn
    assert "RES_Mezzanine (deck +18)" in text and "Lanes" in text
    assert (svg.ROOT / "docs/plans/stage2_plan.svg").read_text(encoding="utf-8") == text, "run: python tools/plan_svg.py"
