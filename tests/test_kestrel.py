"""Check real Kestrel source data and actual Blender imports, without inventing Studio IDs."""
import argparse
import json
import math
from pathlib import Path
import struct
import sys

import pytest

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "tools/asset_pipeline"))
import import_car as cars  # noqa: E402
from common import find_blender  # noqa: E402
from studio_preview import geometry  # noqa: E402

SOURCE = ROOT / "art/vehicles/kestrel_r/source"
KEY = "kestrel_r"


def test_part_contract():
    kit = cars.kit_for(KEY)
    mounts = cars.pivots(KEY, kit)
    assert len(mounts) == 6 and mounts[kit["wheel"]] == [0, 0, 0]
    assert mounts["exhaust_kestrel_stock"] == mounts["exhaust_kestrel_quad"] == [0, .981, 8]
    assert mounts["spoiler_kestrel_stock"] == mounts["spoiler_kestrel_track"] == [0, 3.14, 7.6]
    assert cars.pivots("another_car", {}) == {"another_car": [0, 0, 0]}


def source_glb():
    raw = (SOURCE / "KestrelR.glb").read_bytes()
    if raw.startswith(b"version https://git-lfs"):
        pytest.skip("Fetch the vehicle sources with git lfs pull")
    assert raw[:4] == b"glTF"
    return json.loads(raw[20:20+struct.unpack_from("<I", raw, 12)[0]])


def test_exported_wheel_axes_and_materials():
    doc = source_glb()
    nodes = {n["name"]: n for n in doc["nodes"]}
    mats = [m["name"] for m in doc["materials"]]
    assert {"Window", "Glass", "Leather", "Headlight", "Taillight", "Paint", "Carbon"} <= set(mats)
    assert len(doc["images"]) == 3 and all("bufferView" in i for i in doc["images"])
    for side in ("FL", "FR", "RL", "RR"):
        node = nodes["Wheel." + side]
        axle = -5.13 if side[0] == "F" else 5.12
        track = -3.02 if side[1] == "L" else 3.02
        assert node["translation"] == pytest.approx([track, 1.255, axle])
        assert doc["nodes"][node["children"][0]]["name"] == "Wheel.Detail." + side
        faces = doc["meshes"][node["mesh"]]["primitives"]
        assert {"Brake", "Rubber", "AlloyDark", "Chrome"} <= {mats[p["material"]] for p in faces}
        tire = next(p for p in faces if mats[p["material"]] == "Rubber")
        bounds = doc["accessors"][tire["attributes"]["POSITION"]]
        assert bounds["min"][1:] == pytest.approx([-1.255]*2)
        assert bounds["max"][1:] == pytest.approx([1.255]*2)


@pytest.mark.parametrize("ext", ["glb", "fbx", "obj"])
def test_kit_import_and_axial_rotation(tmp_path, ext):
    source_glb()
    try:
        find_blender()
    except cars.PipelineError as exc:
        pytest.skip(str(exc))
    kit = cars.kit_for(KEY)
    args = argparse.Namespace(id=KEY, file=SOURCE / f"KestrelR.{ext}", name="Kestrel R",
                              length=kit["length"], nose="+Y", material=[], wheel=[])
    cars.prepare(args, tmp_path)
    spec = json.loads((tmp_path / "car.json").read_text())
    manifest = json.loads((tmp_path / "manifest.json").read_text())
    meshes = geometry(tmp_path / "kestrel_r.glb", manifest)
    assert set(manifest) == set(cars.pivots(KEY, kit))
    assert len(meshes) == 24 and "kestrel_r__Paint" in meshes
    assert spec["front"] == pytest.approx(-5.08258, abs=.001)
    assert spec["rear"] - spec["front"] == pytest.approx(10.25)
    assert spec["frontTrack"] == spec["rearTrack"] == pytest.approx(3.03, abs=.001)
    assert (spec["width"], spec["height"], spec["diameter"]) == pytest.approx((7.52, 4.55725, 2.51))
    assert sum(m["triangles"] for m in manifest[KEY]["meshes"]) < 20000
    for entry in manifest[KEY]["meshes"]:
        assert entry["center"][1] - entry["size"][1]/2 > .28
        if entry["material"] == "Carbon":
            assert entry["surface"] == kit["surfaces"]["Carbon"]
    # Rotate the actual tread vertices about the kit pivot, looking for runout or a wrong axis.
    tire = kit["wheel"] + "__Rubber"
    center = next(m["center"] for m in manifest[kit["wheel"]]["meshes"] if m["mesh"] == tire)
    points = [(v[1]+center[1], v[2]+center[2]) for v in meshes[tire]["vertices"]]
    for angle in range(0, 360, 15):
        radians = math.radians(angle)
        floor = min(y*math.cos(radians) - z*math.sin(radians) for y, z in points)
        assert floor * spec["diameter"]/2.2 == pytest.approx(-1.255, abs=.001)
