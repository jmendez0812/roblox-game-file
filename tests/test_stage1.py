"""Pure-Python tests (no Blender needed):  python -m pytest -q"""

from __future__ import annotations

from collections import Counter

import pytest

from garage_kit import layout as L
from garage_kit.config import to_roblox, to_roblox_size
from garage_kit.plan import Box, Opening, Plan, WallSpec
from garage_kit.stages import build_plan
from garage_kit.validate import validate
from garage_kit.walls import resolve_walls


@pytest.fixture(scope="module")
def plan() -> Plan:
    return build_plan(1)


def walls_by_id(plan):
    return {w.id: w for w in plan.walls}


def test_stage1_validates_clean(plan):
    errors, warns = validate(plan)
    assert errors == []
    assert warns == []


def test_wall_joins(plan):
    w = walls_by_id(plan)
    # equal-height L corners: the east-west wall extends, the north-south wall trims
    assert (w["Lobby_N"].lo, w["Lobby_N"].hi) == (-73, 73)
    assert (w["Lobby_W"].lo, w["Lobby_W"].hi) == (-95, 95)
    # lower wing wall meeting the taller lobby corner trims to its face
    assert (w["Paint_N"].lo, w["Paint_N"].hi) == (-145, -73)
    # T-junctions stop at the face of the wall they hit
    assert (w["Engine_Aero"].lo, w["Engine_Aero"].hi) == (73, 143)
    assert (w["Shop_Entry"].lo, w["Shop_Entry"].hi) == (-135, -97)
    # the facade: concourse (24 high) yields to the 28-high wing walls
    assert (w["Concourse_S"].lo, w["Concourse_S"].hi) == (-71, 71)
    assert (w["Wheels_S"].lo, w["Exhaust_S"].hi) == (-145, 145)


def test_wall_pieces_conserve_volume(plan):
    for w in plan.walls:
        solid = w.length * w.h * w.t
        holes = sum(o.width * o.height * w.t for o in w.spec.openings)
        pieces = sum(b.size[0] * b.size[1] * b.size[2] for b in w.piece_boxes())
        assert pieces == pytest.approx(solid - holes), w.id


def test_wall_mesh_is_watertight_except_floor_contact(plan):
    for w in plan.walls:
        edges = Counter()
        for corners, _ in w.quads():
            pts = [tuple(round(c, 5) for c in p) for p in corners]
            for i in range(4):
                edges[frozenset((pts[i], pts[(i + 1) % 4]))] += 1
        for e, n in edges.items():
            if n != 2:
                assert n == 1 and all(p[2] == 0 for p in e), f"{w.id}: open edge {sorted(e)} used {n}x"


def test_openings_cut_through(plan):
    w = walls_by_id(plan)["Lobby_N"]
    # middle of every track exit is a hole; the wall above it is solid
    for o in w.spec.openings:
        u = o.at - w.lo
        i = next(k for k in range(len(w.u_breaks) - 1) if w.u_breaks[k] < u < w.u_breaks[k + 1])
        j = next(k for k in range(len(w.v_breaks) - 1) if w.v_breaks[k] < o.height / 2 < w.v_breaks[k + 1])
        assert not w.solid[i][j]
        assert w.solid[i][-1]


def test_validator_catches_problems():
    specs = [
        WallSpec("A", (0, 0), (40, 0), 20, 2, "M_Wall_Panel", (Opening("walk_door", 1, 8, 10),)),   # too close to end
        WallSpec("B", (0, 20), (40, 20), 20, 2, "M_Wall_Panel",
                 (Opening("window", 10, 8, 4, 2), Opening("window", 15, 8, 4, 2))),               # overlapping
    ]
    p = Plan(stage=1, walls=resolve_walls(specs))
    p.boxes = [
        Box("X1", "g", (100, 0, 5), (4, 4, 10), "M_Steel_Dark"),
        Box("X2", "g", (101, 0, 5), (4, 4, 10), "M_Steel_Dark"),                                  # overlaps X1
    ]
    errors, _ = validate(p)
    text = "\n".join(errors)
    assert "must leave >= 1 stud" in text
    assert "overlap or leave < 1 stud pier" in text
    assert "Overlap" in text and "X1" in text
    specs2 = [WallSpec("C", (0, 0), (40, 0), 20, 2, "M_Wall_Panel", (Opening("walk_door", 20, 8, 10),))]
    p2 = Plan(stage=1, walls=resolve_walls(specs2),
              boxes=[Box("COL_X", "g", (20, 2, 5), (2, 2, 10), "M_Steel_Dark", kind="column")])
    assert any("blocks" in e for e in validate(p2)[0])


def test_track_link_anchor_in_roblox_space(plan):
    a = next(m for m in plan.markers if m.name == "ANC_TrackLink")
    assert to_roblox(a.position) == (0.0, 0.0, -L.APRON_Y)
    assert to_roblox(a.forward) == (0.0, 0.0, -1.0)       # Roblox "forward" (-Z) = north/track
    assert to_roblox_size((1, 2, 3)) == (1, 3, 2)


def test_every_opening_has_a_marker(plan):
    n_openings = sum(len(w.spec.openings) for w in plan.walls)
    assert sum(1 for m in plan.markers if m.kind == "opening") == n_openings


def test_luau_manifest_is_up_to_date():
    # The committed manifests describe the latest stage (cumulative).
    import tools.export_roblox_layout as exp
    assert exp.OUT.read_text(encoding="utf-8") == exp.generate(), "run: python tools/export_roblox_layout.py"
    assert exp.OUT_DETAIL.read_text(encoding="utf-8") == exp.generate_detail(), "run: python tools/export_roblox_layout.py"


def test_stage1_plan_svg_is_up_to_date():
    import tools.plan_svg as svg
    committed = (svg.ROOT / "docs/plans/stage1_plan.svg").read_text(encoding="utf-8")
    assert committed == svg.generate(1), "run: python tools/plan_svg.py"
