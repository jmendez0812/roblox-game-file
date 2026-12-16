"""Stage 4: signage, hero cars + spawn pads, deferred props, collision proxies,
prompts, exporters. Pure Python (no Blender)."""

from __future__ import annotations

import dataclasses
import re

import pytest

from garage_kit import config
from garage_kit.geom import Prism, aabb_overlap, penetration
from garage_kit.plan import Plan, placed_aabb, placed_parts
from garage_kit.stages import LATEST, build_plan
from garage_kit.stages.s3_lobby import CAR_CLEAR, DRIVE_OVER
from garage_kit.validate import find_stage4_issues, proxy_tris, validate

WINGS = {
    "Wheels": "WHEELS, TIRES & BRAKES",
    "Paint": "PAINT, WRAPS, LIGHTS & WINDOW TINT",
    "Engine": "SUSPENSION, ENGINE & INTERIORS",
    "Aero": "AERO, BUMPERS, SPOILERS & BODY KITS",
    "Exhaust": "EXHAUST, INDUCTION & DYNO",
}


@pytest.fixture(scope="module")
def plan():
    return build_plan(4)


@pytest.fixture(scope="module")
def plan3():
    return build_plan(3)


def _props(plan, prop):
    return [i for i in plan.props if i.prop == prop]


def _room(plan, rid):
    return next(r for r in plan.rooms if r.id == rid)


def _inside(rect, x, y, tol=0.0):
    x0, y0, x1, y1 = rect
    return x0 - tol <= x <= x1 + tol and y0 - tol <= y <= y1 + tol


# ---- stage wiring -----------------------------------------------------------
def test_latest_stage_is_4():
    assert LATEST >= 4


def test_stage4_validates_clean(plan):
    errors, warns = validate(plan)
    assert errors == []
    assert not [w for w in warns if "budget" in w]


def test_earlier_stages_untouched(plan, plan3):
    for n in (1, 2, 3):
        p = build_plan(n)
        assert p.stage == n and not p.signs and not p.collision
        assert validate(p)[0] == []
        assert not any(a.stage >= 4 for a in p.assemblies)
        assert not any(i.stage >= 4 for i in p.props)
    # Stage 3 props keep their Stage 3 metadata; Stage 4 adds prompt text on top
    assert not any(dict(i.props).get("prompt_object") for i in plan3.props)
    by4 = {i.name: i for i in plan.props}
    for i in plan3.props:
        j = by4[i.name]
        assert (j.prop, j.position, j.yaw, j.group, j.stage) == (i.prop, i.position, i.yaw, i.group, i.stage)
        assert dict(i.props).items() <= dict(j.props).items()


def test_stage4_groups(plan):
    s4 = [i for i in plan.props if i.stage == 4]
    assert s4 and all(i.group.startswith("S4_") for i in s4)
    assert all(a.group.startswith("S4_") for a in plan.assemblies if a.stage == 4)
    assert {m.group for m in plan.markers if m.name.startswith("ANC_CarSpawn_")} == {config.GROUPS_S4["markers"]}


# ---- deferred Stage 3 props -----------------------------------------------------
def test_window_tint_station(plan):
    for name in ("TintCutTable", "TintTestRack", "TintToolCart"):
        (inst,) = _props(plan, name)
        assert inst.room == "Paint"
    pieces = {pc.suffix for pc in plan.prop_defs["TintTestRack"].pieces}
    assert {"Pane50", "Pane35", "Pane20", "Pane5"} <= pieces            # glass test panes
    assert {"HeatGuns", "Squeegees"} <= {pc.suffix for pc in plan.prop_defs["TintToolCart"].pieces}


def test_roll_cages(plan):
    for name in ("RollCageDisplay", "RollCageJig"):
        (inst,) = _props(plan, name)
        assert inst.room == "Engine" and plan.prop_defs[name].kind == "cage"


def test_dyno_fence_leaves_drive_in_open(plan):
    (dyno,) = _props(plan, "DynoBay")
    (fence,) = [i for i in plan.props if i.prop.startswith("DynoFence")]
    assert dict(fence.props)["host"] == dyno.name and fence.position == dyno.position
    door = next(m for m in plan.markers if m.name == dict(dyno.props)["door"])
    # a car-wide corridor from the bay door to the middle of the dyno is free of fence parts
    w = config.CLEARANCE["car"][0]
    (dx, dy, _), (fx, fy, _) = door.position, door.forward
    along_x = abs(fx) > abs(fy)
    x0, x1 = sorted((dx, dyno.position[0])) if along_x else (dyno.position[0] - w / 2, dyno.position[0] + w / 2)
    y0, y1 = (dyno.position[1] - w / 2, dyno.position[1] + w / 2) if along_x else sorted((dy, dyno.position[1]))
    corridor = Prism.box((x0, y0, 0.3), (x1, y1, 5.0))
    d = plan.prop_defs[fence.prop]
    hits = [p for _, p in placed_parts(d, fence) if aabb_overlap(p.aabb(), corridor.aabb())
            and penetration(p, corridor) > 1e-3]
    assert hits == []
    # ... and the fence really encloses the other three sides (parts on both flanks)
    mn, mx = placed_aabb(d, fence)
    assert (mx[1] - mn[1] if along_x else mx[0] - mn[0]) >= config.CLEARANCE["car"][0]


# ---- signage ------------------------------------------------------------------
def test_required_sign_texts(plan):
    texts = {s.text for s in plan.signs}
    for t in [*WINGS.values(), "MAIN GARAGE LOBBY", "PARTS SHOP", "LOUNGE & CAFE"]:
        assert t in texts, t
    titles = {s.room: s.text for s in plan.signs if s.kind == "wing_title"}
    assert titles == WINGS


def test_every_showroom_has_both_signs(plan):
    shows = [m for m in plan.markers if m.kind == "opening" and dict(m.props)["kind"] == "showroom"]
    assert len(shows) == 5
    door = [s for s in plan.signs if s.kind == "wing_door" and s.sub == "SHOWROOM"]   # (+ walk-door labels)
    back = [s for s in plan.signs if s.kind == "lobby_back"]
    assert len(door) == len(back) == 5
    assert {s.text for s in door} == set(WINGS.values())
    for s in door:                                     # above the door frame, readable from the lobby
        assert s.room == "Lobby" and s.center[2] - s.size[1] / 2 > 19.5


def test_wall_signs_face_into_their_room(plan):
    for s in plan.signs:
        if s.kind not in ("wing_title", "wing_door", "lobby_back", "section"):
            continue
        r = _room(plan, s.room)
        x, y = s.center[0] + s.normal[0] * 2, s.center[1] + s.normal[1] * 2
        assert _inside(r.rect, x, y), s.name


def test_hanging_boards(plan):
    hang = [s for s in plan.signs if s.kind == "hanging"]
    assert len(hang) >= 8
    texts = {s.text for s in hang} | {s.back_text for s in hang}
    assert "WHEELS & TIRES" in texts and "AERO & BODY KITS" in texts
    for s in hang:
        assert s.arrow and s.back_arrow and s.back_text
        for a in plan.assemblies:
            if a.name.startswith(s.name + "_"):
                assert a.aabb()[0][2] >= config.CLEARANCE["vehicle"]
        assert any(a.name == s.name + "_Arrow" for a in plan.assemblies)


def test_sign_geometry_layers(plan):
    names = {a.name: a for a in plan.assemblies}
    for s in plan.signs:
        if s.kind == "spawn_pad":
            continue
        assert s.face in names
        base = s.face.removesuffix("_Face")
        assert names[base + "_Frame"].material == "M_Steel_Dark"
        glow = names[base + "_Glow"]
        assert config.MATERIALS[glow.material]["roblox"] == "Neon" and not glow.collide


def test_injected_sign_over_door_is_reported(plan):
    op = next(m for m in plan.markers if m.kind == "opening" and dict(m.props)["kind"] == "showroom")
    face = next(a for a in plan.assemblies if a.kind == "sign_face")
    x, y, _ = op.position
    bad = dataclasses.replace(face, name="SGN_Test_Face", parts=(Prism.box((x - 2, y - 0.3, 6), (x + 2, y + 0.3, 8)),))
    p = Plan(stage=4, markers=plan.markers, assemblies=plan.assemblies + [bad], signs=plan.signs)
    assert any("SGN_Test_Face blocks opening" in e for e in find_stage4_issues(p))


# ---- hero cars + spawn pads -------------------------------------------------------
def test_hero_cars(plan):
    heroes = [i for i in plan.props if plan.prop_defs[i.prop].kind == "hero_car"]
    styles = {re.sub(r"^Hero|(Red|Blue|Orange|Purple|Silver|Lime)$", "", i.prop) for i in heroes}
    assert {"WidebodyCoupe", "GTTrackCar", "TunerSedan", "Supercar"} <= styles
    hosts = {dict(i.props)["host"].split("_")[2] for i in heroes}
    assert {"AlignmentRack", "DynoBay"} <= hosts and ({"TwoPostLift", "ScissorLift"} & hosts)
    assert all(dict(i.props)["hero"] == "removable" for i in heroes)
    solids = [(n, p) for n, k, p in plan.solids() if k != "pivot"]
    for i in heroes:                                   # resting on its host: 0.05 lower would clash
        d = plan.prop_defs[i.prop]
        low = dataclasses.replace(i, position=(i.position[0], i.position[1], i.position[2] - 0.05))
        mine = {f"{i.name}/"}
        clash = False
        for _, p in placed_parts(d, low):
            bb = p.aabb()
            for n, q in solids:
                if n.startswith(tuple(mine)) or not aabb_overlap(bb, q.aabb()):
                    continue
                if penetration(p, q) > 1e-4:
                    clash = True
                    break
            if clash:
                break
        assert clash, f"{i.name} floats above its host"


def test_spawn_pads_on_every_open_slot(plan):
    slots = {m.name for m in plan.markers if m.kind == "slot"}
    pads = [m for m in plan.markers if m.name.startswith("ANC_CarSpawn_")]
    hero_slots = {dict(i.props).get("slot") for i in plan.props if dict(i.props).get("hero")} - {None}
    assert {dict(m.props)["slot"] for m in pads} == slots - hero_slots
    assert len(pads) == 10
    marks = {a.name for a in plan.assemblies if a.kind == "floor_marking"}
    labels = {s.name for s in plan.signs if s.kind == "spawn_pad"}
    for m in pads:
        tag = m.name.removeprefix("ANC_CarSpawn_")
        assert f"MRK_CarSpawn_{tag}" in marks and f"SGN_CarSpawn_{tag}" in labels
        slot = next(s for s in plan.markers if s.name == dict(m.props)["slot"])
        assert m.forward == slot.forward                       # nose toward the drive aisle


def test_blocked_spawn_pad_is_reported(plan):
    pad = next(m for m in plan.markers if m.name.startswith("ANC_CarSpawn_"))
    x, y, z = pad.position
    junk = dataclasses.replace(next(a for a in plan.assemblies if a.kind == "sign_frame"), name="SGN_Junk_Frame",
                               parts=(Prism.box((x - 1, y - 1, z + 1), (x + 1, y + 1, z + 2)),))
    p = Plan(stage=4, markers=plan.markers, assemblies=plan.assemblies + [junk], signs=plan.signs,
             props=plan.props, prop_defs=plan.prop_defs, boxes=plan.boxes)
    assert any(pad.name in e and "SGN_Junk_Frame" in e for e in find_stage4_issues(p))


# ---- collision proxies --------------------------------------------------------------
def test_collision_proxies(plan):
    need = {"TwoPostLift", "ScissorLift", "DynoBay", "AlignmentRack", "TireRack", "WheelRack"}
    assert need <= set(plan.collision)
    assert {d for d in plan.collision if plan.prop_defs[d].kind == "hero_car"}
    for d, px in plan.collision.items():
        assert 1 <= len(px) <= 48
        dmn, dmx = plan.prop_defs[d].aabb()
        pmn = tuple(min(p.aabb()[0][k] for p in px) for k in range(3))
        pmx = tuple(max(p.aabb()[1][k] for p in px) for k in range(3))
        assert all(dmn[k] - 1e-6 <= pmn[k] and pmx[k] <= dmx[k] + 1e-6 for k in range(3))
    assert max(proxy_tris(plan).values()) <= 600


def test_lift_proxies_keep_the_drive_through(plan):
    for d in ("TwoPostLift", "ScissorLift"):
        for p in plan.collision[d]:
            (x0, _, z0), (x1, _, z1) = p.aabb()
            if x0 < CAR_CLEAR - 1e-6 and x1 > -CAR_CLEAR + 1e-6:   # spans the car's track
                assert z1 <= max(DRIVE_OVER, 1.3) + 1e-6, f"{d} proxy blocks the car at z {z1}"


# ---- prompts -------------------------------------------------------------------------
def test_prompts(plan):
    acts = {dict(i.props)["prompt"] for i in plan.props if "prompt" in dict(i.props)}
    for a in ("Run Dyno Pull", "Order Coffee", "Browse Rims", "Inspect Front Bumper", "Customize Car",
              "Choose Window Tint", "Inspect Roll Cage", "Run Wheel Alignment"):
        assert a in acts, a
    pads = {dict(m.props)["slot"] for m in plan.markers if m.name.startswith("ANC_CarSpawn_")}
    for i in plan.props:
        p = dict(i.props)
        if "prompt" in p:
            assert p.get("prompt_object"), i.name
        if p.get("prompt") == "Customize Car":
            assert p["slot"] in pads
    assert sum("prompt" in dict(i.props) for i in plan.props) >= 100


# ---- exporters ---------------------------------------------------------------------------
def test_luau_manifests_up_to_date():
    import tools.export_roblox_layout as exp
    for path, text in ((exp.OUT, exp.generate()), (exp.OUT_DETAIL, exp.generate_detail()),
                       (exp.OUT_PROPS, exp.generate_props()), (exp.OUT_MESHMAP, exp.generate_meshmap())):
        assert path.read_text(encoding="utf-8") == text, f"{path.name} stale: run python tools/export_roblox_layout.py"


def test_luau_layout_has_stage4_tables(plan):
    import tools.export_roblox_layout as exp
    layout = exp.OUT.read_text(encoding="utf-8")
    for key in ("Layout.signs", "Layout.carSpawns", "Layout.carSpawnEnvelope", "Layout.lights"):
        assert key + " = " in layout
    assert layout.count("kind = \"hanging\"") == sum(s.kind == "hanging" for s in plan.signs)
    assert "Props.collision = {" in exp.OUT_PROPS.read_text(encoding="utf-8")


def test_meshmap_covers_every_exported_mesh(plan):
    import tools.export_roblox_layout as exp
    text = exp.OUT_MESHMAP.read_text(encoding="utf-8")
    names = [b.name for b in plan.boxes if b.kind != "pivot"] + [w.name for w in plan.walls] \
        + [a.name for a in plan.assemblies]
    for n in names:
        assert f'["{n}"] = {{' in text, n
    for i in plan.props:
        assert f'["{i.name}"] = "{i.prop}"' in text
        if i.prop in plan.collision:
            assert f'["COL_{i.name.removeprefix("PRP_")}"]' in text


def test_stage4_svg_up_to_date():
    import tools.plan_svg as svg
    text = svg.generate(4)
    assert "ANC_CarSpawn_" in text and "hanging arrow boards" in text
    assert (svg.ROOT / "docs/plans/stage4_plan.svg").read_text(encoding="utf-8") == text


def test_preview_text_never_exported():
    assert config.GROUPS_S4["text"] in config.PREVIEW_ONLY_GROUPS
