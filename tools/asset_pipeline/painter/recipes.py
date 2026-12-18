"""The materials of every texture set, as layers for the Painter plugin, bottom to top.

Colors are the flat color before wear. `scale` is repeats across the texture.
"""

SHADE = {"ao": 0.75}  # Multiplies the baked shading into the color. Roblox has no AO map.


def _smart(smart, *meshes, **values):
    return {"smart": smart, "meshes": list(meshes)} | values


def _fill(fill, *meshes, **values):
    return {"fill": fill} | ({"meshes": list(meshes)} if meshes else {}) | values


def _body(carbon_scale=8):
    return [
        # Pale and even, because the game multiplies it by each part's own color.
        {"meshes": ["*Paint*"], "color": "#E4E6E8", "roughness": 0.3, "metallic": 0.35},
        _smart("Plastic Grainy Soft", "*Trim*", color="#1B1C1E", roughness=0.62, metallic=0.0),
        _fill("carbon_fiber", "*Carbon*", scale=carbon_scale, metallic=0.15, roughness=0.32,
              optional=True),
        {"meshes": ["*Chrome*", "*Alloy*", "*Bronze*", "*Brake*"], "color": "#8F9499",
         "roughness": 0.35, "metallic": 0.9, "optional": True},
        SHADE,
    ]


def _parts():
    """Engine parts and interiors: the body recipe, plus rubber for belts, rims and harness slots."""
    layers = [layer | {"optional": True} for layer in _body()[:-1]]  # A set may lack trim or carbon.
    covers = {"meshes": ["EngineBlock__Paint*"], "color": "#A3161B", "roughness": 0.35, "metallic": 0.2,
              "optional": True}  # Painted valve covers; the rest of the engine stays bare metal.
    return layers + [covers, _smart("Rubber Dry", "*Rubber*", optional=True), SHADE]


RECIPES = {
    "Workshop": [
        # Painted steel is not metallic. At full metalness it would only mirror the dark room.
        _smart("Steel Gun Painted", "steel", "beam", "perforated", metallic=0.15),
        _fill("metal_galvanized", "deck", scale=3, color="#9A9EA4", color_blend="Multiply",
              metallic=0.45),
        _smart("Steel Gun Painted", "board", color="#70757C", metallic=0.1),
        _fill("paint_roll", "tape_*", scale=4, metallic=0.0, roughness=0.6),
        {"meshes": ["tape_yellow*"], "color": "#D9A514"},
        {"meshes": ["tape_black*"], "color": "#1C1C1D"},
        _smart("Wood Beech Veined", "wood", color="#D9CFC4", color_blend="Multiply"),
        _smart("Rubber Dry", "rubber"),
        _smart("Steel Stained", "metal", metallic=0.7),
        SHADE,
    ],
    "BodyBumpers": _body(),
    "BodyAero": _body(),
    "BodyPanels": _body(),
    "EngineParts": _parts(),
    "Interior": _parts(),
    # Patterns name the material after "__", since asset names such as BrakeSet hold material words.
    "WheelsParts": [
        _smart("Rubber Dry", "*__Rubber*", optional=True),
        {"meshes": ["*__Alloy*", "*__Chrome*"], "color": "#8F9499", "roughness": 0.32, "metallic": 0.9, "optional": True},
        {"meshes": ["*__Chrome*"], "color": "#C9CED3", "roughness": 0.15, "metallic": 1.0, "optional": True},
        {"meshes": ["*__AlloyDark*"], "color": "#24272B", "roughness": 0.35, "metallic": 0.8, "optional": True},
        {"meshes": ["*__Bronze*"], "color": "#9A6A35", "roughness": 0.3, "metallic": 0.9, "optional": True},
        {"meshes": ["*__Paint*"], "color": "#A3161B", "roughness": 0.35, "metallic": 0.2, "optional": True},
        {"meshes": ["*__Brake*"], "color": "#B3181E", "roughness": 0.4, "metallic": 0.1, "optional": True},
        {"meshes": ["*__CaliperYellow*"], "color": "#D9A514", "roughness": 0.4, "metallic": 0.1, "optional": True},
        {"meshes": ["*__CaliperBlue*"], "color": "#2350B0", "roughness": 0.4, "metallic": 0.1, "optional": True},
        _smart("Plastic Grainy Soft", "*__Trim*", color="#1B1C1E", roughness=0.62, metallic=0.0, optional=True),
        {"meshes": ["*__Glass*"], "color": "#0B0F14", "roughness": 0.05, "metallic": 0.0, "optional": True},
        SHADE,
    ],
    "AeroFloor": [
        _fill("concrete_cast", scale=2, color="#7A7F86", color_blend="Multiply", roughness=0.55,
              roughness_blend="Multiply"),
        SHADE,
    ],
    "AeroWall": [
        _fill("concrete_coarse", scale=2, color="#8F99A6", color_blend="Multiply"),
        SHADE,
    ],
    "AeroCeiling": [
        _fill("metal_galvanized", scale=4, color="#6A6F77", color_blend="Multiply",
              roughness=0.4, roughness_blend="Screen", metallic=0.0),
        SHADE,
    ],
}
SIZES = {"AeroCeiling": 512, "AeroWall": 512}


def job(texture_set, folder, out):
    """The Painter job for one set, from the meshes that art/garage/build.py exported."""
    return {
        "mesh": str(folder / f"{texture_set}_low.fbx"),
        "high": str(folder / f"{texture_set}_high.fbx"),
        "size": SIZES.get(texture_set, 1024),
        "out": str(out),
        "layers": RECIPES[texture_set],
    }
