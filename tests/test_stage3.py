"""Stage 3 — bay architecture & props.

Pure Python (no Blender). Placement is read from the Stage 1/2 plan (slots,
doors, RES_PaintBooth, anchors, lanes), so these keep holding if layout.py moves.
"""

from __future__ import annotations

import dataclasses
import math
from collections import Counter

import pytest

from garage_kit import config
from garage_kit.config import to_roblox
from garage_kit.plan import Plan, placed_aabb, placed_parts
from garage_kit.stages import LATEST, build_plan
from garage_kit.stages.s3_lobby import CAR_CLEAR, DRIVE_OVER
from garage_kit.validate import estimate_tris, find_clearance_violations, find_overlaps, prop_mesh_tris, validate

AREAS = {
    "Lobby": {"TwoPostLift", "ScissorLift", "ToolChest", "AirCart", "DiagCart", "ConciergeIsland"},
    "Paint": {"PaintBoothFitout", "SprayGunRack", "WrapRollRackA", "SwatchWall", "LightDisplay"},
    "Wheels": {"WheelRack", "TireRack", "BrakeBoard", "TireChanger", "WheelBalancer", "AlignmentRack"},
    "Engine": {"EnginePallet", "CoiloverBoard", "SeatDisplay", "SteeringBoard", "Workbench"},
    "Aero": {"AeroShelfA", "AeroShelfB", "FenderWall", "BumperStand"},
    "Exhaust": {"DynoBay", "DynoConsole", "ExhaustBoard", "TurboBoard", "ToolChest"},
    "PartsShop": {"PartsShelf", "DisplayCounter", "CheckoutDesk"},
    "Concourse": {"WelcomeDesk", "InfoKiosk"},
    "Lounge": {"BarCounter", "BarStool", "CafeBackCounter", "VendingDrinks", "CafeTableSet"},
}


@pytest.fixture(scope="module")
def p2() -> Plan:
    return build_plan(2)


@pytest.fixture(scope="module")
def plan() -> Plan:
    return build_plan(3)


def _by_prop(plan, name):
    return [i for i in plan.props if i.prop == name]


def _aabb(plan, inst):
    return placed_aabb(plan.prop_defs[inst.prop], inst)


# ---- whole-plan health -----------------------------------------------------
def test_latest_stage_is_3():
    assert LATEST >= 3


def test_stage3_validates_clean(plan):
    errors, warns = validate(plan)
    assert errors == []
    assert find_overlaps(plan) == []                       # prop-on-wall, prop-on-prop, prop-in-prop
    assert find_clearance_violations(plan) == []           # doors, walkways, drive paths, lanes


def test_earlier_stages_untouched(p2):
    assert p2.props == [] and p2.prop_defs == {}
    assert not any(m.kind == "clearance" for m in p2.markers)
    assert validate(p2)[0] == []
    p3 = build_plan(3)
    names3 = {a.name for a in p3.assemblies} | {b.name for b in p3.boxes} | {m.name for m in p3.markers}
    assert {a.name for a in p2.assemblies} | {b.name for b in p2.boxes} | {m.name for m in p2.markers} <= names3


def test_every_area_is_fitted_out(plan):
    have: dict[str, set] = {}
    for i in plan.props:
        have.setdefault(i.room, set()).add(i.prop)
    for room, need in AREAS.items():
        assert need <= have.get(room, set()), (room, need - have.get(room, set()))


def test_props_are_instanced_and_lean(plan):
    uses = Counter(i.prop for i in plan.props)
    assert len(plan.props) >= 3 * len(plan.prop_defs) // 2
    for name in ("WheelRack", "TireRack", "BarStool", "ToolChest", "AeroShelfA"):
        assert uses[name] >= 3, name
    for name, t in prop_mesh_tris(plan).items():
        assert t < config.ROBLOX_MAX_TRIS_PER_MESH // 10, name
    assert sum(estimate_tris(plan).values()) <= config.STAGE_TRI_BUDGET[3]
    assert sum(prop_mesh_tris(plan).values()) < 40_000        # unique (shared) prop geometry


def test_metadata_names_and_yaw(plan):
    for d in plan.prop_defs.values():
        for pc in d.pieces:
            assert pc.material in config.MATERIALS and pc.collision in {"Box", "Hull", "Precise", "None"}
        assert any(pc.collide for pc in d.pieces), d.name
    for i in plan.props:
        assert i.name.startswith(f"PRP_{i.room}_{i.prop}_") and i.group == config.GROUPS_S3[i.room]
        assert abs(i.yaw / 90 - round(i.yaw / 90)) < 1e-9


# ---- lobby -------------------------------------------------------------------
def test_a_lift_on_every_slot(plan):
    slots = [m for m in plan.markers if m.kind == "slot"]
    assert len(slots) == 14
    lifts = [i for i in plan.props if i.prop in ("TwoPostLift", "ScissorLift")]
    on = {dict(i.props)["slot"]: i for i in lifts}
    assert set(on) == {s.name for s in slots}
    for s in slots:
        assert on[s.name].position[:2] == s.position[:2]
        (x0, y0, _), (x1, y1, _) = _aabb(plan, on[s.name])
        assert x0 >= s.position[0] - s.size[0] / 2 - 1e-6 and x1 <= s.position[0] + s.size[0] / 2 + 1e-6
        assert y0 >= s.position[1] - s.size[1] / 2 - 1e-6 and y1 <= s.position[1] + s.size[1] / 2 + 1e-6


def test_lifts_leave_the_car_path_free(plan):
    # Anything taller than a drive-over plate stays outside the car's track (|x| < CAR_CLEAR).
    for name in ("TwoPostLift", "ScissorLift"):
        d = plan.prop_defs[name]
        for pc in d.pieces:
            for p in pc.parts:
                (x0, _, _), (x1, _, z1) = p.aabb()
                if name == "TwoPostLift" and z1 > DRIVE_OVER + 1e-6:
                    assert x1 <= -CAR_CLEAR + 1e-6 or x0 >= CAR_CLEAR - 1e-6, (name, pc.suffix)


def test_concierge_island_in_the_aisle(plan):
    (isl,) = _by_prop(plan, "ConciergeIsland")
    c = next(m for m in plan.markers if m.name == "ANC_LobbyCenter").position
    assert math.dist(isl.position[:2], c[:2]) <= 12
    (x0, _, _), (x1, _, _) = _aabb(plan, isl)
    assert -config.CLEARANCE["aisle_edge"] < x0 and x1 < config.CLEARANCE["aisle_edge"]
    assert dict(isl.props)["prompt"]


# ---- wings ---------------------------------------------------------------------
def test_paint_booth_fitout_on_reserve(plan):
    res = next(m for m in plan.markers if m.name == "RES_PaintBooth")
    (fit,) = _by_prop(plan, "PaintBoothFitout")
    assert fit.position == res.position
    grates = next(pc for pc in plan.prop_defs[fit.prop].pieces if pc.suffix == "Grates")
    for p in grates.parts:
        (x0, y0, _), (x1, y1, _) = p.aabb()
        assert abs(x0) < res.size[0] / 2 + 1e-6 and abs(x1) < res.size[0] / 2 + 1e-6
        assert abs(y0) < res.size[1] / 2 + 1e-6 and abs(y1) < res.size[1] / 2 + 1e-6


def test_drive_in_bays_line_up_with_bay_doors(plan):
    doors = {m.name: m for m in plan.markers if m.kind == "opening"}
    for name in ("DynoBay", "AlignmentRack"):
        (inst,) = _by_prop(plan, name)
        door = doors[dict(inst.props)["door"]]
        fx, fy = door.forward[0], door.forward[1]
        along = 1 if abs(fx) > abs(fy) else 0          # the door's lateral axis
        assert inst.position[along] == pytest.approx(door.position[along])
        # the prop's front (-local Y) points at the door
        a = math.radians(inst.yaw)
        front = (math.sin(a), -math.cos(a))
        to_door = (door.position[0] - inst.position[0], door.position[1] - inst.position[1])
        assert front[0] * to_door[0] + front[1] * to_door[1] > 0


def test_welcome_desk_near_spawn(plan):
    sp = next(m for m in plan.markers if m.name == "ANC_PlayerSpawn").position
    for name in ("WelcomeDesk", "InfoKiosk"):
        (inst,) = _by_prop(plan, name)
        assert inst.room == "Concourse" and math.dist(inst.position[:2], sp[:2]) < 24


# ---- checker + exporters ---------------------------------------------------------
def test_injected_prop_clashes_are_reported(plan):
    chest = _by_prop(plan, "ToolChest")[0]
    door = next(m for m in plan.markers if m.kind == "clearance" and m.props[0][1] == "walk_door")
    bad = Plan(stage=3, rooms=plan.rooms, walls=plan.walls, boxes=plan.boxes, markers=plan.markers,
               assemblies=plan.assemblies, prop_defs=plan.prop_defs,
               props=plan.props + [dataclasses.replace(chest, name="PRP_Test_01", position=door.position)])
    assert any("PRP_Test_01" in v and door.name in v for v in find_clearance_violations(bad))
    twin = dataclasses.replace(chest, name="PRP_Test_02", position=(chest.position[0] + 0.5, *chest.position[1:]))
    bad.props = plan.props + [twin]
    assert any("PRP_Test_02" in a or "PRP_Test_02" in b for a, b, _ in find_overlaps(bad))


def test_roblox_yaw_matches_blender(plan):
    # GarageBlockout places props with CFrame.new(pivot) * CFrame.Angles(0, rad(yaw), 0).
    for inst in plan.props[:40]:
        d = plan.prop_defs[inst.prop]
        a = math.radians(inst.yaw)
        piv = to_roblox(inst.position)
        for (pc, world), local in zip(placed_parts(d, inst), (p for pc in d.pieces for p in pc.parts)):
            lx, ly, lz = to_roblox(local.vertices()[0])
            rx = piv[0] + lx * math.cos(a) + lz * math.sin(a)
            rz = piv[2] - lx * math.sin(a) + lz * math.cos(a)
            wx, wy, wz = to_roblox(world.vertices()[0])
            assert (rx, piv[1] + ly, rz) == pytest.approx((wx, wy, wz), abs=1e-6)


def test_luau_props_manifest_is_up_to_date(plan):
    import tools.export_roblox_layout as exp
    assert exp.OUT_PROPS.read_text(encoding="utf-8") == exp.generate_props(), "run: python tools/export_roblox_layout.py"
    layout = exp.OUT.read_text(encoding="utf-8")
    # the manifest is generated at the LATEST stage: every Stage 3 prop / zone is in it
    latest = build_plan(LATEST)
    assert layout.count('name = "PRP_') == len(latest.props)
    assert all(f'name = "{i.name}"' in layout for i in plan.props)
    assert layout.count('name = "CLR_') == sum(1 for m in latest.markers if m.kind == "clearance")
    assert all(f'name = "{m.name}"' in layout for m in plan.markers if m.kind == "clearance")


def test_stage3_svg_is_up_to_date():
    import tools.plan_svg as svg
    text = svg.generate(3)
    assert "clearance" in text and (svg.ROOT / "docs/plans/stage3_plan.svg").read_text(encoding="utf-8") == text
