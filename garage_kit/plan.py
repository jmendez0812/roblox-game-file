"""Backend-neutral build plan.

A stage module returns a Plan: plain data describing boxes, walls (with
openings) and markers. Backends turn the plan into something concrete:

  * garage_kit.blender_backend  -> bpy mesh objects + .glb/.fbx export
  * tools/export_roblox_layout  -> roblox/src/shared/GarageLayout.luau (Parts)
  * tools/plan_svg              -> docs/plans/stageN_plan.svg

Coordinates are Blender-space studs (Z up, +Y = north/track side).
"""

from __future__ import annotations

from dataclasses import dataclass, field, replace

from .geom import Prism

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


@dataclass(frozen=True)
class Assembly:
    """One exported mesh object (Stage 2+): several convex prisms sharing ONE
    material slot (a Roblox MeshPart has one material, so emissive diffusers,
    glass and frames are separate assemblies).

    origin: where the Blender object origin goes, from the assembly's AABB:
    base (bottom-centre), top (top-centre) or center.
    skip_bottom: don't build downward faces (floor markings, things on the floor).
    """
    name: str
    group: str
    material: str
    parts: tuple[Prism, ...]
    kind: str = ""
    collide: bool = True
    origin: str = "base"
    skip_bottom: bool = False
    stage: int = 2
    props: tuple[tuple[str, str], ...] = ()

    def aabb(self) -> tuple[Vec3, Vec3]:
        boxes = [p.aabb() for p in self.parts]
        return (tuple(min(b[0][i] for b in boxes) for i in range(3)),  # type: ignore[return-value]
                tuple(max(b[1][i] for b in boxes) for i in range(3)))

    def origin_point(self) -> Vec3:
        mn, mx = self.aabb()
        c = tuple((a + b) / 2 for a, b in zip(mn, mx))
        if self.origin == "base":
            return (c[0], c[1], mn[2])
        if self.origin == "top":
            return (c[0], c[1], mx[2])
        return c  # type: ignore[return-value]

    def collision_hint(self) -> str:
        """Roblox CollisionFidelity hint: Box only for a single box, Hull for a
        single convex part, PreciseConvexDecomposition for multi-part meshes."""
        if not self.collide:
            return "None"
        if len(self.parts) == 1:
            return "Box" if self.parts[0].is_axis_box() else "Hull"
        return "Precise"

    def tri_count(self) -> int:
        return sum(p.tri_count(self.skip_bottom) for p in self.parts)


@dataclass(frozen=True)
class PropPiece:
    """One material slot of a prop = one shared mesh (Blender mesh datablock /
    Roblox MeshPart asset). Parts are in the prop's LOCAL frame."""
    suffix: str                     # PascalCase, appended to object names
    material: str
    parts: tuple[Prism, ...]
    collision: str = "Box"          # Box | Hull | Precise | None (Roblox CollisionFidelity / CanCollide off)

    @property
    def collide(self) -> bool:
        return self.collision != "None"

    def tri_count(self) -> int:
        return sum(p.tri_count(False) for p in self.parts)


@dataclass(frozen=True)
class PropDef:
    """A reusable prop (Stage 3+): built once, instanced many times.

    Local frame: origin on the floor (z 0) at the footprint centre, BACK of the
    prop toward local +Y (the wall it stands against), front toward -Y. An
    instance places it with a yaw about +Z (multiples of 90 in practice)."""
    name: str                       # PascalCase, unique per plan (e.g. "WheelRack")
    kind: str                       # family, e.g. "rack" | "lift" | "machine" | "display"
    pieces: tuple[PropPiece, ...]
    note: str = ""

    def aabb(self) -> tuple[Vec3, Vec3]:
        boxes = [p.aabb() for pc in self.pieces for p in pc.parts]
        return (tuple(min(b[0][i] for b in boxes) for i in range(3)),  # type: ignore[return-value]
                tuple(max(b[1][i] for b in boxes) for i in range(3)))

    def tri_count(self) -> int:
        return sum(pc.tri_count() for pc in self.pieces)

    def dominant_material(self) -> str:
        return max(self.pieces, key=lambda pc: sum(p.volume() for p in pc.parts)).material


@dataclass(frozen=True)
class PropInstance:
    """A placed copy of a PropDef (Blender: empty + linked-duplicate meshes;
    Roblox: Model of MeshParts / proxy Part)."""
    name: str                       # PRP_<Room>_<Def>_NN
    prop: str                       # PropDef.name
    group: str                      # S3_<Area>
    room: str
    position: Vec3                  # world position of the local origin
    yaw: float = 0.0                # degrees about +Z (CCW seen from above)
    stage: int = 3
    props: tuple[tuple[str, str], ...] = ()


@dataclass(frozen=True)
class SignSpec:
    """Stage 4 sign text, rendered in Roblox by a SurfaceGui (GarageSigns.luau)
    on the face of the sign's `face` assembly, and in Blender previews by a text
    object. Geometry (frame, face panel, LED edge, arrows) lives in assemblies.

    center: centre of the FRONT text surface (Blender coords); normal: unit
    vector the front text faces; up: text up direction (default +Z);
    size: (width, height) of the text area. back_text: text on the opposite
    face (double-sided hanging boards), read with the same up vector.
    arrow / back_arrow: "left" | "right" | "up" | "" — an arrow plate is built
    in the geometry; the GUI leaves room for it on that side."""
    name: str                       # SGN_<Area>_<Detail>
    kind: str                       # wing_title | wing_door | section | hanging | zone | facade | spawn_pad
    text: str
    face: str                       # assembly carrying the text surface (SGN_..._Face / MRK_...)
    center: Vec3
    normal: Vec3
    size: tuple[float, float]
    accent: str = "M_Neon_White"    # material of the LED edge; its rgb tints the text stroke
    up: Vec3 = (0.0, 0.0, 1.0)
    sub: str = ""                   # small second line
    back_text: str = ""
    arrow: str = ""
    back_arrow: str = ""
    room: str = ""


def placed_parts(defn: PropDef, inst: PropInstance) -> list[tuple[PropPiece, Prism]]:
    """Every part of an instance in WORLD space, with the piece it belongs to."""
    return [(pc, p.placed(inst.yaw, inst.position)) for pc in defn.pieces for p in pc.parts]


def placed_aabb(defn: PropDef, inst: PropInstance) -> tuple[Vec3, Vec3]:
    boxes = [p.aabb() for _, p in placed_parts(defn, inst)]
    return (tuple(min(b[0][i] for b in boxes) for i in range(3)),  # type: ignore[return-value]
            tuple(max(b[1][i] for b in boxes) for i in range(3)))


@dataclass
class Plan:
    stage: int
    rooms: list[Room] = field(default_factory=list)
    walls: list = field(default_factory=list)        # list[walls.ResolvedWall]
    boxes: list[Box] = field(default_factory=list)
    markers: list[Marker] = field(default_factory=list)
    assemblies: list[Assembly] = field(default_factory=list)
    # names of earlier-stage boxes/assemblies/markers this stage replaces
    # (e.g. Stage 2 trusses replace the Stage 1 TRS_BearingLine placeholders)
    replaces: list[str] = field(default_factory=list)
    # Stage 3+: reusable prop definitions + placed instances
    prop_defs: dict[str, PropDef] = field(default_factory=dict)
    props: list[PropInstance] = field(default_factory=list)
    # Stage 4+: sign text (SurfaceGui data) and simplified collision proxies per
    # prop def (PropDef.name -> boxes/wedges in the prop's LOCAL frame). Proxies
    # are NOT solids: they overlap their prop on purpose and are never rendered.
    signs: list[SignSpec] = field(default_factory=list)
    collision: dict[str, tuple[Prism, ...]] = field(default_factory=dict)
    # Stage 4+: extra instance props (e.g. ProximityPrompt text) merged into
    # EARLIER-stage prop instances by name (unknown names raise)
    prop_updates: dict[str, tuple[tuple[str, str], ...]] = field(default_factory=dict)

    def extend(self, other: "Plan") -> None:
        if other.replaces:
            drop = set(other.replaces)
            missing = drop - {b.name for b in self.boxes} - {a.name for a in self.assemblies} \
                - {m.name for m in self.markers}
            if missing:
                raise ValueError(f"Stage {other.stage} replaces unknown objects: {sorted(missing)}")
            self.boxes = [b for b in self.boxes if b.name not in drop]
            self.assemblies = [a for a in self.assemblies if a.name not in drop]
            self.markers = [m for m in self.markers if m.name not in drop]
        self.stage = max(self.stage, other.stage)
        self.rooms += other.rooms
        self.walls += other.walls
        self.boxes += other.boxes
        self.markers += other.markers
        self.assemblies += other.assemblies
        for name, d in other.prop_defs.items():
            if name in self.prop_defs and self.prop_defs[name] != d:
                raise ValueError(f"Stage {other.stage} redefines prop {name}")
            self.prop_defs[name] = d
        self.props += other.props
        if other.prop_updates:
            names = {i.name for i in self.props}
            missing = set(other.prop_updates) - names
            if missing:
                raise ValueError(f"Stage {other.stage} updates unknown props: {sorted(missing)}")
            self.props = [replace(i, props=_merge_props(i.props, other.prop_updates[i.name]))
                          if i.name in other.prop_updates else i for i in self.props]
        self.signs += other.signs
        self.collision.update(other.collision)

    def solid_boxes(self) -> list[Box]:
        """Every Stage-1-style solid as an axis-aligned box: explicit boxes + wall pieces."""
        out = list(self.boxes)
        for w in self.walls:
            out += w.piece_boxes()
        return out

    def solids(self) -> list[tuple[str, str, Prism]]:
        """Every solid as (name, kind, prism): boxes, wall pieces and assembly parts."""
        out = [(b.name, b.kind, Prism.box(b.min, b.max)) for b in self.solid_boxes()]
        for a in self.assemblies:
            for i, p in enumerate(a.parts):
                out.append((f"{a.name}[{i}]", a.kind, p))
        for inst in self.props:
            d = self.prop_defs[inst.prop]
            for i, (pc, p) in enumerate(placed_parts(d, inst)):
                out.append((f"{inst.name}/{pc.suffix}[{i}]", d.kind, p))
        return out


def _merge_props(old: tuple[tuple[str, str], ...], new: tuple[tuple[str, str], ...]) -> tuple[tuple[str, str], ...]:
    """Instance props with `new` keys overriding, order kept (old first)."""
    d = dict(old)
    d.update(new)
    return tuple(d.items())
