"""Stage 4 — illuminated architectural signage + overhead wayfinding.

Every sign = three or four assemblies (group S4_Signage):
  SGN_<Name>_Frame   dark steel backer box (collides)
  SGN_<Name>_Face    matte black face panel (M_Sign_Face) — the SurfaceGui surface
  SGN_<Name>_Glow    Neon LED edge in the area's lane colour (no collision)
  SGN_<Name>_Arrow   Neon arrow plates (hanging boards only)
+ a SignSpec (text, face, size, accent) exported to GarageLayout.signs, which
GarageSigns.luau turns into razor-sharp SurfaceGui text in Studio (and Blender
turns into preview-only text objects).

Families (no coordinate typed — everything from openings, rooms, trusses, props):
  wing_door   lobby side, above each wing's showroom roll-up (wing name, lane colour)
              + a short label above each lobby -> wing walk door
  lobby_back  wing side of each showroom: "MAIN GARAGE LOBBY"
  wing_title  high on each wing's far wall (full wing name)
  section     above runs of wall displays (WHEELS & RIMS, EXHAUST SYSTEMS ...)
  zone        concourse: MAIN GARAGE LOBBY / PARTS SHOP / LOUNGE & CAFE, TRACK EXIT n
  facade      street facade above the main entrance
  hanging     double-sided arrow boards hung from lobby trusses, bottom >= CLEARANCE['vehicle']
"""

from __future__ import annotations

from collections import defaultdict

from ..config import CLEARANCE, GROUPS_S4, SIGN_ACCENTS
from ..geom import Prism
from ..plan import SignSpec, placed_aabb
from .s2_site import asm
from .s3_paint import _ceiling_z
from .s4_site import Site4

G = GROUPS_S4["signs"]
FRAME_D = 0.35          # backer depth off the wall
FACE_D = 0.08           # face panel thickness
MARGIN = 0.25           # frame border around the face panel (LED edge lives here)
GLOW_W, GLOW_D = 0.14, 0.1

SHORT = {"Wheels": "WHEELS & TIRES", "Paint": "PAINT & WRAPS", "Engine": "ENGINE & SUSPENSION",
         "Aero": "AERO & BODY KITS", "Exhaust": "EXHAUST & DYNO"}
SECTION_LABELS = {
    "WheelRack": "WHEELS & RIMS", "TireRack": "TIRES", "BrakeBoard": "BRAKES & ROTORS",
    "WrapRollRackA": "WRAP FILMS", "WrapRollRackB": "WRAP FILMS", "SwatchWall": "PAINT COLORS",
    "LightDisplay": "HEADLIGHTS & TAILLIGHTS", "CoiloverBoard": "COILOVERS", "SteeringBoard": "STEERING WHEELS",
    "SeatDisplay": "BUCKET SEATS", "AeroShelfA": "FRONT BUMPERS & DIFFUSERS", "AeroShelfB": "SPOILERS & WINGS",
    "FenderWall": "WIDEBODY FENDERS", "ExhaustBoard": "EXHAUST SYSTEMS", "TurboBoard": "TURBO & INTAKE",
    "PartsShelf": "PERFORMANCE PARTS",
}
HANG_TRUSSES = (1, 3, 5, 7)    # indices into the sorted truss list (skip the end trusses over the mezzanine/doors)
HANG_W, HANG_H, HANG_D = 16.0, 3.0, 0.5
HANG_BOTTOM = 26.0
HANG_X = 21.0                  # |x| of the board centre: between the hex clusters and the slot strip lights
NEAR = 40.0                    # a wing door within this distance ahead gets a side arrow


# --------------------------------------------------------------------------
# geometry
# --------------------------------------------------------------------------
class _Frame:
    """Sign axes: n = outward normal (horizontal, axis aligned), u = viewer's right."""

    def __init__(self, n):
        self.n = (float(n[0]), float(n[1]))
        self.u = (-self.n[1], self.n[0])

    def box(self, base, u0, u1, z0, z1, d0, d1) -> Prism:
        """Box in sign coords: u along the wall, z up, d out from `base` along n."""
        pts = []
        for u in (u0, u1):
            for d in (d0, d1):
                pts.append((base[0] + self.u[0] * u + self.n[0] * d, base[1] + self.u[1] * u + self.n[1] * d))
        xs = [p[0] for p in pts]
        ys = [p[1] for p in pts]
        return Prism.box((min(xs), min(ys), z0), (max(xs), max(ys), z1))

    def plate(self, base, poly_uz, d0, d1) -> Prism:
        """Convex polygon in the sign plane (u, z) extruded from d0 to d1 along n."""
        if abs(self.n[1]) > 0.5:          # plane x-z, extruded along y
            pts = [(base[0] + self.u[0] * u, z) for u, z in poly_uz]
            y0, y1 = sorted((base[1] + self.n[1] * d0, base[1] + self.n[1] * d1))
            return Prism.extrude(pts, "xz", y0, y1)
        pts = [(base[1] + self.u[1] * u, z) for u, z in poly_uz]
        x0, x1 = sorted((base[0] + self.n[0] * d0, base[0] + self.n[0] * d1))
        return Prism.extrude(pts, "yz", x0, x1)

    def point(self, base, u, z, d):
        return (base[0] + self.u[0] * u + self.n[0] * d, base[1] + self.u[1] * u + self.n[1] * d, z)


def _arrow(kind: str, u_c: float, z_c: float, s: float) -> list[list[tuple[float, float]]]:
    """Arrow (head + shaft) as two convex polygons in (u, z), centred at (u_c, z_c), size s."""
    hw, hl, sw, sl = s * 0.5, s * 0.5, s * 0.18, s * 0.55
    if kind == "up":
        head = [(u_c - hw, z_c + s * 0.05), (u_c + hw, z_c + s * 0.05), (u_c, z_c + s * 0.05 + hl)]
        shaft = [(u_c - sw / 2, z_c + s * 0.05 - sl), (u_c + sw / 2, z_c + s * 0.05 - sl),
                 (u_c + sw / 2, z_c + s * 0.05), (u_c - sw / 2, z_c + s * 0.05)]
        return [head, shaft]
    sgn = 1.0 if kind == "right" else -1.0
    tip = u_c + sgn * (sl + hl) / 2
    base = tip - sgn * hl
    head = [(base, z_c - hw), (base, z_c + hw), (tip, z_c)]
    a, b = sorted((base, base - sgn * sl))
    shaft = [(a, z_c - sw / 2), (b, z_c - sw / 2), (b, z_c + sw / 2), (a, z_c + sw / 2)]
    return [head, shaft]


def _glow(fr: _Frame, base, w, z0, h, d0) -> list[Prism]:
    e, g = 0.05, GLOW_W
    d1 = d0 + GLOW_D
    return [fr.box(base, -w / 2 + e, w / 2 - e, z0 + h - e - g, z0 + h - e, d0, d1),
            fr.box(base, -w / 2 + e, w / 2 - e, z0 + e, z0 + e + g, d0, d1),
            fr.box(base, -w / 2 + e, -w / 2 + e + g, z0 + e + g, z0 + h - e - g, d0, d1),
            fr.box(base, w / 2 - e - g, w / 2 - e, z0 + e + g, z0 + h - e - g, d0, d1)]


def _wall_sign_parts(base, n, w, h, z0):
    fr = _Frame(n)
    frame = [fr.box(base, -w / 2, w / 2, z0, z0 + h, 0.0, FRAME_D)]
    face = [fr.box(base, -w / 2 + MARGIN, w / 2 - MARGIN, z0 + MARGIN, z0 + h - MARGIN, FRAME_D, FRAME_D + FACE_D)]
    glow = _glow(fr, base, w, z0, h, FRAME_D)
    return fr, frame, face, glow


class Signs:
    def __init__(self, site: Site4):
        self.site = site
        self.n = 0
        self.ceiling = {rid: _ceiling_z(site, rid) for rid in site.rooms}
        self.used: set[str] = set()

    def _name(self, s: str) -> str:
        base, k = s, 1
        while s in self.used:
            k += 1
            s = f"{base}_{k:02d}"
        self.used.add(s)
        return s

    def over_opening(self, axis: str, face_c: float, u0: float, u1: float, z0: float, z1: float) -> bool:
        """Would a sign on the wall face at `face_c` cover an opening (or its lintel zone)?"""
        for op in self.site.openings():
            w = op.wall
            if w.axis != axis or abs(abs(w.c - face_c) - w.t / 2) > 1e-6:
                continue
            if min(u1, op.u1 + 0.5) - max(u0, op.u0 - 0.5) > 1e-6 and min(z1, op.top + 0.5) - max(z0, op.sill) > 1e-6:
                return True
        return False

    def wall_sign(self, name: str, kind: str, text: str, room: str, base, n, w: float, h: float, z0: float, *,
                  accent: str = "M_Neon_White", sub: str = "", check: bool = True) -> bool:
        """Mount a sign on a wall face. base = point on the face at the sign's centre line."""
        fr, frame, face, glow = _wall_sign_parts(base, n, w, h, z0)
        mn = tuple(min(p.aabb()[0][i] for p in frame + face + glow) for i in range(3))
        mx = tuple(max(p.aabb()[1][i] for p in frame + face + glow) for i in range(3))
        if check:
            if not self.site.box_free(mn, mx, high=z0 >= CLEARANCE["head"]):
                return False
            axis = "x" if abs(n[1]) > 0.5 else "y"
            face_c = base[1] if axis == "x" else base[0]
            along = (base[0], base[0]) if axis == "x" else (base[1], base[1])
            u0, u1 = along[0] - w / 2, along[1] + w / 2
            if self.over_opening(axis, face_c, u0, u1, z0, z0 + h):
                return False
            if z0 + h > self.ceiling.get(room, 1e9) - 1.0:
                return False
        name = self._name(name)
        props = (("text", text), ("sign", kind))
        self.site.add_assembly(asm(f"{name}_Frame", G, "M_Steel_Dark", frame, kind="sign_frame", stage=4, props=props))
        self.site.add_assembly(asm(f"{name}_Face", G, "M_Sign_Face", face, kind="sign_face", stage=4, props=props))
        self.site.add_assembly(asm(f"{name}_Glow", G, accent, glow, kind="sign_glow", collide=False, stage=4))
        c = fr.point(base, 0.0, z0 + h / 2, FRAME_D + FACE_D)
        self.site.signs.append(SignSpec(name, kind, text, f"{name}_Face", c, (n[0], n[1], 0.0),
                                        (w - 2 * MARGIN, h - 2 * MARGIN), accent, sub=sub, room=room))
        return True

    def find_on_wall(self, name, kind, text, room, side: str, w, h, z0, *, accent, step=1.0, z_steps=(0.0,)):
        """Slide a sign along a room's inner wall face (from the middle outward, then
        up) until it fits: clear of props, doors, windows, lights and coil housings."""
        face, nrm, u0, u1, ax = self.site.wall(room, side)
        n = (-nrm[0], -nrm[1])                                    # sign faces INTO the room
        mid = (u0 + u1) / 2
        k_max = int(((u1 - u0) / 2 - w / 2 - 1.0) / step)
        for dz in z_steps:
            for k in sorted(range(-k_max, k_max + 1), key=abs):
                u = mid + k * step
                base = (u, face) if ax == "x" else (face, u)
                if self.wall_sign(name, kind, text, room, base, n, w, h, z0 + dz, accent=accent):
                    return True
        return False


# --------------------------------------------------------------------------
# families
# --------------------------------------------------------------------------
def _door_frame_top(site: Site4, op) -> float:
    a = next((a for a in site.prev.assemblies if a.name == f"DOR_{op.tag}_Frame"), None)
    return a.aabb()[1][2] if a else op.top


def _wing_doors(S: Signs) -> None:
    site = S.site
    for op in site.openings("showroom", "walk_door"):
        sides = site._door_sides(op)
        lobby = next(((r, f, s) for r, f, s in sides if r.id == "Lobby"), None)
        wing = next(((r, f, s) for r, f, s in sides if r.kind == "wing"), None)
        if not lobby or not wing:
            continue
        rid = wing[0].id
        accent = SIGN_ACCENTS.get(rid, "M_Neon_White")
        _, f, s = lobby
        base = (op.at, f) if op.wall.axis == "x" else (f, op.at)
        n = (0.0, s) if op.wall.axis == "x" else (s, 0.0)
        z = _door_frame_top(site, op) + 0.6
        if op.kind == "showroom":
            S.wall_sign(f"SGN_{op.tag}_Wing", "wing_door", wing[0].name.upper(), "Lobby", base, n, op.width + 2.0, 3.4,
                        z, accent=accent, sub="SHOWROOM", check=True)
            _, fw, sw = wing                                          # wing side: back to the lobby
            bw = (op.at, fw) if op.wall.axis == "x" else (fw, op.at)
            nw = (0.0, sw) if op.wall.axis == "x" else (sw, 0.0)
            S.wall_sign(f"SGN_{op.tag}_Lobby", "lobby_back", "MAIN GARAGE LOBBY", rid, bw, nw, op.width, 2.6,
                        op.top + 1.0, accent="M_Neon_White")
        else:
            S.wall_sign(f"SGN_{op.tag}_Wing", "wing_door", SHORT.get(rid, rid.upper()), "Lobby", base, n,
                        op.width + 2.0, 1.8, op.top + 0.8, accent=accent)


def _wing_titles(S: Signs) -> None:
    site = S.site
    for r in site.rooms.values():
        if r.kind != "wing":
            continue
        side = "W" if r.center[0] < 0 else "E"
        S.find_on_wall(f"SGN_{r.id}_Title", "wing_title", r.name.upper(), r.id, side, 30.0, 4.4, 15.0,
                       accent=SIGN_ACCENTS.get(r.id, "M_Neon_White"), z_steps=(0.0, 1.0, 2.0, -1.0))


def _sections(S: Signs) -> None:
    """One sign above every run of same-label wall displays (2 per label and room max)."""
    site = S.site
    runs = defaultdict(list)
    for inst in site.prev.props:
        label = SECTION_LABELS.get(inst.prop)
        if not label or site.rooms[inst.room].kind not in ("wing", "concourse"):
            continue
        mn, mx = placed_aabb(site.prev.prop_defs[inst.prop], inst)
        x0, y0, x1, y1 = site.inner[inst.room]
        side = next((s for s, hit in (("W", abs(mn[0] - x0) < 0.6), ("E", abs(mx[0] - x1) < 0.6),
                                       ("S", abs(mn[1] - y0) < 0.6), ("N", abs(mx[1] - y1) < 0.6)) if hit), None)
        if side is None:
            continue
        ax = "x" if side in ("N", "S") else "y"
        lo, hi = (mn[0], mx[0]) if ax == "x" else (mn[1], mx[1])
        runs[(inst.room, side, label)].append((lo, hi, mx[2]))
    count = defaultdict(int)
    for (room, side, label), items in sorted(runs.items()):
        items.sort()
        groups = [[items[0]]]
        for it in items[1:]:
            if it[0] - groups[-1][-1][1] <= 4.0:
                groups[-1].append(it)
            else:
                groups.append([it])
        groups.sort(key=lambda g: -(g[-1][1] - g[0][0]))
        for g in groups:
            if count[(room, label)] >= 2:
                break
            lo, hi, top = g[0][0], max(i[1] for i in g), max(i[2] for i in g)
            w = max(6.0, min(16.0, hi - lo))
            face, nrm, _, _, ax = site.wall(room, side)
            n = (-nrm[0], -nrm[1])
            c = (lo + hi) / 2
            base = (c, face) if ax == "x" else (face, c)
            accent = SIGN_ACCENTS.get(room, "M_Neon_White")
            for dz in (0.8, 1.6, 2.4, 3.2):
                if S.wall_sign(f"SGN_{room}_{label.title().replace(' & ', 'And').replace(' ', '').replace(',', '')}",
                               "section", label, room, base, n, w, 1.8, top + dz, accent=accent):
                    count[(room, label)] += 1
                    break


def _zones(S: Signs) -> None:
    site = S.site
    for op in site.openings("entry", "walk_door", "track_exit"):
        sides = site._door_sides(op)
        rooms = {r.id: (r, f, s) for r, f, s in sides}
        base_of = (lambda f: (op.at, f)) if op.wall.axis == "x" else (lambda f: (f, op.at))
        n_of = (lambda s: (0.0, s)) if op.wall.axis == "x" else (lambda s: (s, 0.0))
        if op.kind == "entry" and "Concourse" in rooms and "Lobby" in rooms:
            _, f, s = rooms["Concourse"]
            S.wall_sign("SGN_Concourse_Lobby", "zone", "MAIN GARAGE LOBBY", "Concourse", base_of(f), n_of(s),
                        op.width, 3.2, op.top + 1.0, sub="TRACK EXITS · SHOWROOMS")
        elif op.kind == "entry" and "Concourse" in rooms and len(rooms) == 1:
            # street entrance: facade sign on the exterior face
            _, f, s = rooms["Concourse"]
            fo = f - s * op.wall.t
            S.wall_sign("SGN_Facade_Main", "facade", "MOTORSPORT GARAGE", "Concourse", base_of(fo), n_of(-s),
                        32.0, 4.0, op.top + 1.5, check=False, sub="SHOWROOMS · PARTS · CAFE")
        elif op.kind == "walk_door" and "Concourse" in rooms:
            other = next((r for rid, r in rooms.items() if rid != "Concourse"), None)
            if other is None:
                continue
            _, f, s = rooms["Concourse"]
            text = {"PartsShop": "PARTS SHOP", "Lounge": "LOUNGE & CAFE"}.get(other[0].id, other[0].name.upper())
            S.wall_sign(f"SGN_Concourse_{other[0].id}", "zone", text, "Concourse", base_of(f), n_of(s),
                        op.width + 2.0, 2.4, op.top + 1.0)
        elif op.kind == "track_exit" and "Lobby" in rooms:
            _, f, s = rooms["Lobby"]
            k = op.marker.name.rsplit("_", 1)[-1]
            S.wall_sign(f"SGN_TrackExit_{k}", "zone", f"TRACK EXIT {int(k)}", "Lobby", base_of(f), n_of(s),
                        op.width - 4.0, 3.0, _door_frame_top(site, op) + 1.0, accent="M_Marker_Track")


def _hanging(S: Signs) -> None:
    """Double-sided arrow boards hung from lobby trusses on two rods each."""
    site = S.site
    trusses = sorted((a for a in site.prev.assemblies if a.kind == "truss"), key=lambda a: a.aabb()[0][1])
    doors = defaultdict(list)                                    # side -> [(y, wing id)]
    for op in site.openings("showroom"):
        for r, f, s in site._door_sides(op):
            if r.kind == "wing":
                doors[-1 if op.wall.c < 0 else 1].append((op.at, r.id))
    for idx in HANG_TRUSSES:
        if idx >= len(trusses):
            continue
        t = trusses[idx]
        (tx0, ty0, tz0), (tx1, ty1, _) = t.aabb()
        yt = (ty0 + ty1) / 2
        for side in (-1, 1):
            ahead = sorted((y, rid) for y, rid in doors[side] if y > yt)
            behind = sorted(((y, rid) for y, rid in doors[side] if y < yt), reverse=True)
            if ahead:
                y, rid = ahead[0]
                front, farrow = SHORT[rid], ("left" if side < 0 else "right") if y - yt <= NEAR else "up"
                acc = SIGN_ACCENTS[rid]
            else:
                front, farrow, acc = "TRACK EXITS", "up", "M_Marker_Track"
            if behind:
                y, rid = behind[0]
                back, barrow = SHORT[rid], ("right" if side < 0 else "left") if yt - y <= NEAR else "up"
            else:
                back, barrow = "ENTRY · PARTS · LOUNGE", "up"
            _hang_board(S, f"SGN_Hang_{idx + 1:02d}_{'W' if side < 0 else 'E'}", side * HANG_X, yt, tz0,
                        front, farrow, back, barrow, acc)


def _hang_board(S: Signs, name, xc, yt, z_top, front, farrow, back, barrow, accent) -> bool:
    site = S.site
    fr = _Frame((0.0, -1.0))                                   # front faces south (toward the entry)
    base = (xc, yt)
    w, h, d = HANG_W, HANG_H, HANG_D
    z0 = HANG_BOTTOM
    frame = [fr.box(base, -w / 2, w / 2, z0, z0 + h, -d / 2, d / 2)]
    for u in (-w / 2 + 1.5, w / 2 - 1.5):                      # rods up to the truss bottom chord
        frame.append(fr.box(base, u - 0.1, u + 0.1, z0 + h, z_top, -0.1, 0.1))
    face, glow, arrows = [], [], []
    for sgn in (1, -1):                                        # +1 = front (south), -1 = back (north)
        d0 = d / 2
        f = _Frame((0.0, -1.0 * sgn))
        face.append(f.box(base, -w / 2 + MARGIN, w / 2 - MARGIN, z0 + MARGIN, z0 + h - MARGIN, d0, d0 + FACE_D))
        glow += _glow(f, base, w, z0, h, d0)
        kind = farrow if sgn == 1 else barrow
        s = h - 2 * MARGIN - 0.5
        uc = (-w / 2 + MARGIN + 0.4 + s / 2) if kind == "left" else (w / 2 - MARGIN - 0.4 - s / 2) \
            if kind == "right" else (-w / 2 + MARGIN + 0.4 + s / 2)
        for poly in _arrow(kind, uc, z0 + h / 2, s):
            arrows.append(f.plate(base, poly, d0 + FACE_D, d0 + FACE_D + 0.04))
    allp = frame + face + glow + arrows
    mn = tuple(min(p.aabb()[0][i] for p in allp) for i in range(3))
    mx = tuple(max(p.aabb()[1][i] for p in allp) for i in range(3))
    if not site.box_free(mn, mx, high=True, ignore=(f"TRS_",)):
        return False
    if site.penetrating(allp):
        return False
    name = S._name(name)
    props = (("text", front), ("back_text", back), ("sign", "hanging"))
    site.add_assembly(asm(f"{name}_Frame", G, "M_Steel_Dark", frame, kind="sign_frame", stage=4, props=props))
    site.add_assembly(asm(f"{name}_Face", G, "M_Sign_Face", face, kind="sign_face", stage=4, props=props))
    site.add_assembly(asm(f"{name}_Glow", G, accent, glow, kind="sign_glow", collide=False, stage=4))
    site.add_assembly(asm(f"{name}_Arrow", G, "M_Neon_White", arrows, kind="sign_arrow", collide=False, stage=4))
    c = fr.point(base, 0.0, z0 + h / 2, d / 2 + FACE_D)
    site.signs.append(SignSpec(name, "hanging", front, f"{name}_Face", c, (0.0, -1.0, 0.0),
                               (w - 2 * MARGIN, h - 2 * MARGIN), accent, back_text=back, arrow=farrow,
                               back_arrow=barrow, room="Lobby"))
    return True


def build(site: Site4) -> None:
    S = Signs(site)
    _wing_doors(S)
    _zones(S)
    _hanging(S)
    _wing_titles(S)
    _sections(S)


__all__ = ["build", "SHORT", "SECTION_LABELS", "HANG_BOTTOM"]
