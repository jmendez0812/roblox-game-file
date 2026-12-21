"""The garage's new models: trim sheet, placements and the checks on them. No Blender needed."""

import json
import pathlib
import sys

import pytest

ROOT = pathlib.Path(__file__).resolve().parents[1]
sys.path[:0] = [str(ROOT), str(ROOT / "tools" / "asset_pipeline")]
import garage_checks as checks  # noqa: E402
import painter  # noqa: E402
from garage import aero_bay, rooms, solids, wing_shell  # noqa: E402
from garage.aero_bay import Place  # noqa: E402
from garage.sheet import SHEET, STRIPS  # noqa: E402
from painter import recipes  # noqa: E402

from garage_kit.stages import LATEST, build_plan  # noqa: E402

REPORT = json.loads((ROOT / "art" / "garage" / "assets.json").read_text("utf-8"))
CUBE = {"triangles": 12, "low": [-1, -1, 0], "high": [1, 1, 2], "set": "Workshop",
        "uv": [0, 0, 1, 1]}


@pytest.fixture(scope="module")
def plan():
    return build_plan(LATEST)


def test_strips_fill_the_sheet_without_overlap():
    edges = sorted(STRIPS.values())
    assert edges[0][0] == 0 and edges[-1][1] == SHEET
    assert all(a[1] == b[0] for a, b in zip(edges, edges[1:]))


def test_the_wing_passes_every_check(plan):
    assert checks.check_all(plan, REPORT) == []


def test_every_mesh_is_used_and_every_set_has_a_recipe(plan):
    assert set(REPORT) == {asset for room in rooms.ROOMS for asset in checks.wing_parts(plan, room)}
    assert {e["set"] for e in REPORT.values() if "set" in e} <= set(recipes.RECIPES)


def test_skins_replace_props_that_exist(plan):
    placed = {i.prop for i in plan.props if i.room == aero_bay.ROOM}
    assert set(aero_bay.SKINS) <= placed


def test_too_many_triangles_and_uvs_outside_the_texture_are_reported():
    assert checks.check_asset("A", CUBE) == []
    assert "triangles" in checks.check_asset("A", CUBE | {"triangles": 10001})[0]
    assert "UVs" in checks.check_asset("A", CUBE | {"uv": [0, -0.2, 1, 1]})[0]


def test_a_part_outside_its_prop_is_reported():
    box = ((-1, -1, 0), (1, 1, 2))
    assert checks.check_skin("P", [Place("A")], box, {"A": CUBE}) == []
    assert "sticks" in checks.check_skin("P", [Place("A", (1, 0, 0))], box, {"A": CUBE})[0]
    assert "not built" in checks.check_skin("P", [Place("B")], box, {"A": CUBE})[0]


def test_scenery_in_a_walkway_is_reported_unless_it_hangs_above():
    zones = {"CLR_Path": ((0, 0, 0), (10, 10, 12))}
    assert checks.check_scenery([Place("A", (5, 5, 0))], zones, {}, {"A": CUBE})
    assert checks.check_scenery([Place("A", (5, 5, 9))], zones, {}, {"A": CUBE}) == []
    assert checks.check_scenery([Place("A", (20, 5, 0))], zones, {}, {"A": CUBE}) == []


def test_a_tilted_part_rests_on_its_shelf():
    bounds = ([-2, -2, 0], [2, 2, 0.5])
    place = aero_bay.settled(Place("Hood", (0, 0, 4.4), tilt=36), bounds)
    assert aero_bay.box_of(place, bounds)[0][2] == pytest.approx(4.4)


def test_maps_of_the_wrong_size_or_kind_are_reported(tmp_path):
    image = pytest.importorskip("PIL.Image")
    path = tmp_path / "Set_NormalMap.png"
    assert "missing" in checks.check_map(path, 64)[0]
    image.new("RGB", (64, 64), (128, 128, 255)).save(path)
    assert checks.check_map(path, 64) == []
    assert "not 128 px" in checks.check_map(path, 128)[0]
    image.new("RGB", (64, 64), (90, 90, 90)).save(path)
    assert "normal map" in checks.check_map(path, 64)[0]


def test_a_directx_normal_map_is_reported(tmp_path):
    image = pytest.importorskip("PIL.Image")
    for green, bad in ((200, False), (56, True)):
        path = tmp_path / f"{green}_NormalMap.png"
        image.new("RGB", (64, 64), (128, green, 240)).save(path)
        assert bool(checks.check_normal_direction(path, STRIPS["beam"], SHEET)) == bad


def test_painter_failing_leaves_no_old_maps(tmp_path, monkeypatch):
    old = tmp_path / "Workshop_ColorMap.png"
    old.write_bytes(b"old")
    # The stand-in never writes a reply. Do not wait the production four minutes.
    monkeypatch.setattr(painter, "TIMEOUT", 1)
    monkeypatch.setattr(painter, "CLOSING_SECONDS", 1)
    monkeypatch.setattr(painter, "find_painter", lambda: pathlib.Path(sys.executable))
    with pytest.raises(painter.PainterError):
        painter.run({"out": str(tmp_path), "layers": []})
    assert not old.exists()


def test_textures_go_stale_when_their_meshes_change():
    report = {"Hood": CUBE | {"set": "BodyPanels", "shape": "a"}, "Rack": CUBE | {"shape": "b"}}
    changed = report | {"Hood": report["Hood"] | {"shape": "c"}}
    other = report | {"Rack": report["Rack"] | {"shape": "c"}}
    before = checks.fingerprint("BodyPanels", report)
    assert checks.fingerprint("BodyPanels", changed) != before
    assert checks.fingerprint("BodyPanels", other) == before
    # The trim sheet is shared, so moving a mesh does not repaint it.
    assert checks.fingerprint("Workshop", other) == checks.fingerprint("Workshop", report)


def test_flat_maps_are_not_uploaded(tmp_path):
    image = pytest.importorskip("PIL.Image")

    def save(kind, *colors):
        picture = image.new("RGB", (8, 8), colors[0])
        if len(colors) > 1:
            picture.putpixel((0, 0), colors[1])
        picture.save(tmp_path / f"Set_{kind}.png")

    for kind in checks.MAPS:
        save(kind, (90, 90, 90), (10, 10, 10))
    save("MetalnessMap", (0, 0, 0))
    names, problems = checks.maps_to_upload(tmp_path, ["Set"])
    assert names == ["Set_ColorMap", "Set_NormalMap", "Set_RoughnessMap"] and not problems
    save("RoughnessMap", (90, 90, 90))
    assert "flat" in checks.maps_to_upload(tmp_path, ["Set"])[1][0]


def test_every_map_to_upload_belongs_to_a_set():
    ids = json.loads((ROOT / "art" / "garage" / "texture-ids.json").read_text("utf-8"))
    # A set made after the last upload has no maps yet; Aero's sets all do.
    assert {name.rsplit("_", 1)[0] for name in ids} <= set(recipes.RECIPES)
    assert {e["set"] for e in REPORT.values() if "set" in e} - {"WheelsParts"} \
        <= {name.rsplit("_", 1)[0] for name in ids}
    assert {name.rsplit("_", 1)[1] for name in ids} <= set(checks.MAPS)


def test_placements_for_the_game_are_up_to_date():
    saved = json.loads((ROOT / "art" / "garage" / "placements.json").read_text("utf-8"))
    assert saved == json.loads(json.dumps(rooms.placements(REPORT))), \
        "run `py tools/asset_pipeline/garage_pipeline.py place`"


def test_rooms_start_with_aero_unchanged():
    assert rooms.ROOMS[0] is aero_bay
    saved = json.loads((ROOT / "art" / "garage" / "placements.json").read_text("utf-8"))
    assert saved["rooms"][0] == json.loads(json.dumps(aero_bay.placements(REPORT)))


def test_every_room_is_named_once():
    names = [room.ROOM for room in rooms.ROOMS]
    assert len(names) == len(set(names))


def test_every_placed_model_is_measured_and_lit_once_per_hexagon():
    placed = aero_bay.placements(REPORT)
    names = {p["asset"] for places in placed["props"].values() for p in places}
    names |= {p["asset"] for p in placed["scenery"]}
    assert names <= set(REPORT)
    hexes = [p for p in placed["scenery"] if p["asset"] == "HexLight"]
    assert len(placed["lights"]) == len(hexes) <= 12
    for light, hexagon in zip(placed["lights"], hexes):
        assert light[:2] == hexagon["at"][:2] and light[2] < hexagon["at"][2]


def test_the_tiles_match_the_painted_sets_and_the_room():
    import re

    model = (ROOT / "art" / "garage" / "sheet_model.py").read_text("utf-8")  # needs Blender to import
    assert aero_bay.TILE == float(re.search(r"^TILE = ([\d.]+)", model, re.M).group(1))
    assert {*aero_bay.SURFACES.values(), aero_bay.WALL_TILE} <= set(recipes.RECIPES)
    room = next(r for r in __import__("garage_kit.layout", fromlist=["ROOMS"]).ROOMS if r.id == "Aero")
    (x0, y0, x1, y1), (low, high) = room.rect, aero_bay.INSIDE
    assert (x0, y0) < (low[0], low[1]) and (high[0], high[1]) < (x1, y1)


WINGS = ["Paint", "Wheels", "Engine", "Exhaust"]


def _room(room_id):
    return next(r for r in rooms.ROOMS if r.ROOM == room_id)


@pytest.mark.parametrize("room_id", WINGS)
def test_wing_ceiling_is_clear_and_inside(plan, room_id):
    assert checks.check_room(plan, REPORT, _room(room_id)) == []


def test_wings_reuse_the_uploaded_tiles():
    for module in rooms.ROOMS[1:]:
        assert set(module.SURFACES.values()) | {module.WALL_TILE} <= {
            "AeroFloor", "AeroCeiling", "AeroWall"}


def test_rooms_follow_aero_and_list_each_wing_once():
    assert [r.ROOM for r in rooms.ROOMS] == ["Aero", *WINGS]


@pytest.mark.parametrize("room_id", WINGS)
def test_a_wing_has_a_lit_ceiling_and_no_prop_skins_yet(room_id):
    room = _room(room_id)
    used = [p.asset for p in room.scenery()]
    assert used.count("HexLight") == used.count("HexLightGlow") >= 4
    assert used.count("Truss") >= 3 and used.count("Duct") >= 3
    assert room.REPLACED_ASSEMBLIES == (f"LGT_{room_id}",)
    assert room_id != "Engine" or room.SKINS == {} or set(room.SKINS) <= {
        "Workbench", "ToolChest", "CoiloverBoard", "SteeringBoard", "SeatDisplay", "EnginePallet",
        "EngineStand", "RollCageDisplay", "RollCageJig"}


def test_a_wing_lists_exactly_the_walls_around_it():
    assert set(wing_shell.room("Engine")["WALLS"]) == {
        "WAL_Engine_N", "WAL_East_Outer", "WAL_Engine_Aero", "WAL_Lobby_E"}
    # The same rule gives Aero's hand-written list.
    assert set(wing_shell.walls_of("Aero")) == set(aero_bay.WALLS)


@pytest.mark.parametrize("room_id", WINGS)
def test_floor_tape_is_left_out_only_where_something_stands(plan, room_id):
    kept = [p for p in _room(room_id).scenery() if p.asset.startswith("Tape")]
    left_out = wing_shell.left_out(room_id)
    tape_out = [p for p in left_out if p.asset.startswith("Tape")]
    print(f"{room_id}: {len(kept)} tape pieces kept, {len(tape_out)} left out;"
          f" {len(left_out) - len(tape_out)} ceiling models left out")
    for place in left_out:
        assert solids.blocked(plan, room_id, place, REPORT), place
    for place in kept:
        assert not solids.blocked(plan, room_id, place, REPORT), place


def test_a_model_through_a_wall_or_outside_the_room_is_reported(plan):
    import types

    fake = types.SimpleNamespace(**wing_shell.room("Engine"))
    fake.SKINS = {}
    # A duct across the Engine wing's north wall, 10 studs up, then one past the wing's east side.
    fake.scenery = lambda: [Place("Duct", (108.0, 96.0, 10.0), 90)]
    assert any("WAL_Engine_N" in line for line in checks.check_room(plan, REPORT, fake))
    fake.scenery = lambda: [Place("Duct", (150.0, 60.0, 27.0))]
    assert any("outside" in line for line in checks.check_room(plan, REPORT, fake))


def test_aero_meshes_unchanged_by_size_arguments():
    ids = json.loads((ROOT / "art" / "garage" / "mesh-ids.json").read_text("utf-8"))
    changed = [name for name, entry in ids.items() if REPORT[name]["shape"] != entry["shape"]]
    assert changed == []


ENGINE_STRUCTURE = {
    # asset: the Engine prop whose box it must fit, standing at the prop's origin.
    "Workbench8x3": "Workbench",
    "ToolChest": "ToolChest",
    "CoiloverBoard": "CoiloverBoard",
    "SteeringBoard": "SteeringBoard",
    "SeatStand": "SeatDisplay",
    "PalletBase": "EnginePallet",
    "EngineStandFrame": "EngineStand",
    "CageFrame": "RollCageDisplay",
    "CageJig": "RollCageJig",
}


@pytest.mark.parametrize("asset", sorted(ENGINE_STRUCTURE))
def test_engine_structure_is_built_on_the_trim_sheet_and_fits_its_prop(plan, asset):
    assert REPORT[asset]["set"] == "Workshop"
    prop = ENGINE_STRUCTURE[asset]
    assert checks.check_skin(prop, [Place(asset)], plan.prop_defs[prop].aabb(), REPORT) == []


def test_every_engine_prop_is_dressed_and_textured_in_its_own_sets():
    room = _room("Engine")
    assert set(room.SKINS) == {"Workbench", "ToolChest", "CoiloverBoard", "SteeringBoard", "SeatDisplay",
                               "EnginePallet", "EngineStand", "RollCageDisplay", "RollCageJig"}
    sets = {REPORT[p.asset].get("set") for places in room.SKINS.values() for p in places} - {None}
    assert sets == {"Workshop", "EngineParts", "Interior"}


def test_wheels_props_are_dressed_except_what_cars_drive_on():
    room = _room("Wheels")
    assert set(room.SKINS) == {"WheelRack", "TireRack", "BrakeBoard", "TireChanger", "WheelBalancer", "TireStack"}
    assert "AlignmentRack" not in room.SKINS  # Cars drive onto it: its Parts stay.
    sets = {REPORT[p.asset].get("set") for places in room.SKINS.values() for p in places} - {None}
    assert sets == {"Workshop", "WheelsParts"}


def test_brake_sets_cast_no_shadow():
    """Their shadow dropped Studio to 5 fps in the Wheels wing; every other model keeps its shadow."""
    placed = rooms.placements(REPORT)["rooms"]
    unshaded = {e["asset"] for room in placed for props in room["props"].values() for e in props
                if e.get("shadow") is False}
    assert unshaded == {"BrakeSet"}
