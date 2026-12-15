"""Backend-neutral build plan.

A stage module returns a Plan: plain data describing boxes, walls (with
openings) and markers. Backends turn the plan into something concrete:

  * garage_kit.blender_backend  -> bpy mesh objects + .glb/.fbx export
  * tools/export_roblox_layout  -> roblox/src/shared/GarageLayout.luau (Parts)
  * tools/plan_svg              -> docs/plans/stageN_plan.svg

Coordinates are Blender-space studs (Z up, +Y = north/track side).
"""

from __future__ import annotations

from dataclasses import dataclass, field

Vec2 = tuple[float, float]
Vec3 = tuple[float, float, float]


@dataclass(frozen=True)
class Room:
    """A rectangular zone. Floors are generated from rooms."""
    id: str                 # short PascalCase id, used in object names
    name: str               # display name (signage, docs, plan)
    rect: tuple[float, float, float, float]   # (x0, y0, x1, y1) on wall centrelines
    height: float           # clear height to underside of roof/structure
    floor_material: str
    kind: str               # lobby | wing | concourse | exterior
    floor_thickness: float = 1.0

    @property
    def center(self) -> Vec2:
        x0, y0, x1, y1 = self.rect
        return ((x0 + x1) / 2, (y0 + y1) / 2)

    @property
    def size(self) -> Vec2:
        x0, y0, x1, y1 = self.rect
        return (x1 - x0, y1 - y0)


@dataclass(frozen=True)
class Opening:
    """A hole in a wall. `at` is the WORLD coordinate of the opening centre
    along the wall's axis (x for an east-west wall, y for a north-south wall)."""
    kind: str               # track_exit | bay_door | showroom | walk_door | entry | window | storefront
    at: float
    width: float
    height: float
    sill: float = 0.0       # 0 for doors; >0 for windows

    @property
    def top(self) -> float:
        return self.sill + self.height


@dataclass(frozen=True)
class WallSpec:
    """Axis-aligned wall on a centreline from a to b. End joins (extend/trim
    at corners and T-junctions) are resolved automatically in walls.py."""
    id: str
    a: Vec2
    b: Vec2
    height: float
    thickness: float
    material: str
    openings: tuple[Opening, ...] = ()
    base_z: float = 0.0
    group: str = "S1_Walls"


@dataclass(frozen=True)
class Box:
    """Axis-aligned box. `center` is the geometric centre.
    `origin` decides where the Blender object origin goes:
    base (bottom-centre), top (top-centre) or center."""
    name: str
    group: str
    center: Vec3
    size: Vec3
    material: str
    kind: str = ""
    origin: str = "base"
    collide: bool = True

    @property
    def min(self) -> Vec3:
        return tuple(c - s / 2 for c, s in zip(self.center, self.size))  # type: ignore[return-value]

    @property
    def max(self) -> Vec3:
        return tuple(c + s / 2 for c, s in zip(self.center, self.size))  # type: ignore[return-value]


@dataclass(frozen=True)
class Marker:
    """Non-geometry reference point (Blender empty / Roblox anchor).
    `forward` is a unit vector in Blender space (the way the marker 'faces')."""
    name: str
    kind: str               # anchor | opening | zone | slot | reserve
    position: Vec3
    forward: Vec3 = (0.0, 1.0, 0.0)
    size: Vec3 = (1.0, 1.0, 1.0)
    props: tuple[tuple[str, str], ...] = ()
    group: str = "S1_Markers"


@dataclass
class Plan:
    stage: int
    rooms: list[Room] = field(default_factory=list)
    walls: list = field(default_factory=list)        # list[walls.ResolvedWall]
    boxes: list[Box] = field(default_factory=list)
    markers: list[Marker] = field(default_factory=list)

    def extend(self, other: "Plan") -> None:
        self.stage = max(self.stage, other.stage)
        self.rooms += other.rooms
        self.walls += other.walls
        self.boxes += other.boxes
        self.markers += other.markers

    def solid_boxes(self) -> list[Box]:
        """Every solid as an axis-aligned box: explicit boxes + wall pieces."""
        out = list(self.boxes)
        for w in self.walls:
            out += w.piece_boxes()
        return out
