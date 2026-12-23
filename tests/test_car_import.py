"""External car registration and chassis validation without uploads or Studio."""
import json
import shutil
import sys
from pathlib import Path

import pytest

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "tools" / "asset_pipeline"))
import import_car as cars  # noqa: E402


@pytest.fixture
def result():
    return dict(width=6.8, height=4.3, clearance=.5, triangles=15000,
                meshes=[{"triangles": 15000}],
                guides=[[x, y, 1.2, 2.4, 2.4] for x in (-2.9, 2.9) for y in (-4.8, 4.8)])


def test_coordinate_conversion(result):
    spec = cars.dimensions(result, 16)
    assert spec["front"] == -4.8 and spec["rear"] == 4.8
    assert spec["diameter"] == 2.4 and spec["frontTrack"] == 2.9
    entry = cars.registry_entry("example_car", dict(spec, name='Road "S"'))
    assert 'cars["example_car"]' in entry
    assert json.dumps('Road "S"') in entry


@pytest.mark.parametrize("key", ["../drive", "a__b", "abc/", "1car", "A", "a" * 40])
def test_invalid_key(key):
    with pytest.raises(cars.PipelineError):
        cars.check_id(key)


@pytest.mark.parametrize("key,value", [("width", 9), ("height", 1), ("clearance", .12),
                                       ("triangles", 20001)])
def test_reject_unsafe_geometry(result, key, value):
    result[key] = value
    with pytest.raises(cars.PipelineError):
        cars.dimensions(result, 16)


@pytest.mark.parametrize("index", range(5))
def test_reject_bad_wheel(result, index):
    result["guides"][1][index] += .4
    with pytest.raises(cars.PipelineError):
        cars.dimensions(result, 16)


def test_reject_replaced_package(tmp_path, result):
    (tmp_path / "car.json").write_text(json.dumps(dict(cars.dimensions(result, 16), name="Car")))
    (tmp_path / "manifest.json").write_text(json.dumps({"wrong": {}}))
    with pytest.raises(cars.PipelineError, match="Unexpected manifest"):
        cars.install("new_car", tmp_path, tmp_path / "import.rbxl", tmp_path)
    assert not (tmp_path / cars.REGISTRY).exists()

@pytest.mark.skipif(not shutil.which("lune") or not shutil.which("stylua"),
                    reason="Requires the project's Rokit tools")
def test_assemble_studio_import(tmp_path, result):
    """Exercise Studio's wrapper and direct mesh layouts outside the live catalogue."""
    shutil.copy(ROOT / "rokit.toml", tmp_path / "rokit.toml")
    root = tmp_path / "fixture"
    for folder in ("scripts", "src/shared"):
        shutil.copytree(ROOT / folder, root / folder)
    (root / "assets/Vehicles").mkdir(parents=True)
    (root / "art/export").mkdir(parents=True)
    ids = root / "art/mesh-ids.json"
    ids.write_text('{"existing": "rbxassetid://123"}')
    (tmp_path / "car.json").write_text(json.dumps(dict(cars.dimensions(result, 16), name="Test")))
    meshes = [{"mesh": "example__" + name, "material": name, "triangles": 120,
               "center": [0, 2, 0], "size": [6, 3, 16]} for name in ("Paint", "Window")]
    manifest = tmp_path / "manifest.json"
    manifest.write_text(json.dumps({"example": {"meshes": meshes, "pivot": [0, 0, 0]}}))
    (tmp_path / "fixture.luau").write_text("""
local r = require("@lune/roblox")
local game = r.Instance.new("DataModel")
local world = game:GetService("Workspace")
for i, material in {"Paint", "Window"} do
    local part = r.Instance.new("MeshPart")
    part.Name = "example__" .. material
    part.Size = r.Vector3.new(6, 3, 16)
    part.MeshId = "rbxassetid://" .. (100 + i)
    if i == 1 then
        local wrapper = r.Instance.new("Model")
        wrapper.Name = part.Name
        wrapper.Parent = world
        part.Parent = wrapper
    else
        part.Parent = world
    end
end
require("@lune/fs").writeFile("fixture.rbxl", r.serializePlace(game))
""")
    cars.run(tmp_path, "lune", "run", "fixture")
    place = tmp_path / "fixture.rbxl"
    before = (root / cars.REGISTRY).read_bytes()
    meshes[0]["size"][0] = 7
    manifest.write_text(json.dumps({"example": {"meshes": meshes, "pivot": [0, 0, 0]}}))
    with pytest.raises(cars.PipelineError, match="example__Paint"):
        cars.install("example", tmp_path, place, root)
    assert (root / cars.REGISTRY).read_bytes() == before
    assert list(json.loads(ids.read_text())) == ["existing"]
    meshes[0]["size"][0] = 6
    manifest.write_text(json.dumps({"example": {"meshes": meshes, "pivot": [0, 0, 0]}}))
    cars.install("example", tmp_path, place, root)
    assert (root / "assets/Vehicles/example.rbxm").stat().st_size > 100
    assert json.loads(ids.read_text()) == {"existing": "rbxassetid://123",
                                         "example__Paint": "rbxassetid://101",
                                         "example__Window": "rbxassetid://102"}
    assert 'cars["example"]' in (root / cars.REGISTRY).read_text()
    with pytest.raises(cars.PipelineError, match="overwritten"):
        cars.install("example", tmp_path, place, root)
