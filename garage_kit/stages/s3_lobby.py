"""Stage 3 — Main Garage Lobby props.

  * A low-profile lift on every SLOT_* car display bay, turned so the car drives
    straight on/off along the slot's `forward` (alternating baseplate two-post
    lifts and drive-on scissor lifts). Everything higher than a drive-over plate
    stays outside the car envelope (|local x| >= CAR_CLEAR), so a 6.5-wide car
    drives through with the arms stowed.
  * Rolling tool chests, air-compressor carts and diagnostic carts in the gaps
    between neighbouring slots (the half nearest the wall), skipping gaps that a
    coloured lane crosses.
  * The concierge / tuning island on ANC_LobbyCenter: platform, screen totem with
    a glowing hex halo, two service counters and two tuning terminals. It sits
    in the drive aisle between the lane corridors, leaving a car-width lane on
    each side and the track-exit zones clear.

Lift local frame: the car runs along local Y (nose toward -Y = the slot's
forward), width along local X.
"""

from __future__ import annotations

from functools import lru_cache

from ..kit import hex_edges, mitred_segments
from ..propkit import PB, plan_profile, side_profile, yaw_for_front
from . import s3_common as C
from .s3_site import Site3

CAR_CLEAR = 4.0          # |local x| kept clear above drive-over height (car is 6.5 wide)
DRIVE_OVER = 0.3         # max height of parts inside the car envelope (plates, ramps)
GAP_PROPS = ("ToolChest", "AirCart", "DiagCart")


@lru_cache(maxsize=None)
def two_post_lift():
    """Baseplate two-post lift: posts beside the car's mid length, a low ramped
    cover plate between them, carriages lowered, arms stowed along the posts."""
    pb = PB("TwoPostLift", "lift")
    P, Bp, A, Pd, K = pb.piece("Posts", "M_Steel_Blue", "Precise"), pb.piece("Plates", "M_Steel_Plate"), \
        pb.piece("Arms", "M_Steel_Dark", "Precise"), pb.piece("Pads", "M_Rubber_Tire", "None"), \
        pb.piece("Controls", "M_Plastic_Dark")
    for s in (-1, 1):
        pb.box(Bp, s * 4.8, -1.0, 0.0, s * 6.6, 1.0, 0.2)                    # post base plate
        pb.box(P, s * 5.0, -0.6, 0.2, s * 6.2, 0.6, 12.0)                    # post
        pb.box(P, s * 4.6, -0.5, 1.0, s * 5.0, 0.5, 2.6)                     # carriage (lowered)
        for sy in (-1, 1):                                                   # arms stowed along the post line
            pb.box(A, s * CAR_CLEAR, 0.0, 1.4, s * 4.6, sy * 5.0, 1.8)
            pb.cyl(Pd, (s * 4.3, sy * 4.6, 1.9), 0.25, 0.2, "z", n=8)
        pb.box(P, s * 5.0, -0.6, 12.0, s * 6.2, 0.6, 12.4)                   # cap
    pb.add(Bp, side_profile([(-1.2, 0.0), (1.2, 0.0), (0.6, 0.25), (-0.6, 0.25)], -4.8, 4.8))  # drive-over cover
    pb.box(K, 6.2, -0.4, 4.0, 6.8, 0.4, 5.5)                                 # control box
    return pb.build()


@lru_cache(maxsize=None)
def scissor_lift():
    """Low-profile drive-on scissor lift: two runways on collapsed scissor
    bodies, ramps at both ends, side power unit."""
    pb = PB("ScissorLift", "lift")
    Bd, R, Rp, K = pb.piece("Body", "M_Steel_Red", "Box"), pb.piece("Runways", "M_Steel_Plate"), \
        pb.piece("Ramps", "M_Steel_Plate"), pb.piece("PowerUnit", "M_Plastic_Dark")
    for s in (-1, 1):
        xa, xb = s * 1.6, s * 3.8
        pb.box(Bd, s * 1.7, -6.8, 0.0, s * 3.7, 6.8, 0.2)                    # base frame
        pb.box(Bd, s * 1.9, -6.5, 0.2, s * 3.5, 6.5, 0.9)                    # collapsed scissor body
        pb.box(R, xa, -7.0, 0.9, xb, 7.0, 1.3)                               # runway
        for sy in (-1, 1):
            pb.add(Rp, side_profile([(sy * 7.0, 0.0), (sy * 10.0, 0.0), (sy * 7.0, 1.3)], *sorted((xa, xb))))
    pb.box(K, 5.0, -0.6, 0.0, 6.2, 0.6, 3.5)
    return pb.build()


@lru_cache(maxsize=None)
def concierge_island():
    """Lobby centre island (ref 02/03): chamfered platform, screen totem with a
    hex LED halo, two service counters, two tuning terminals."""
    pb = PB("ConciergeIsland", "kiosk")
    Pf, T, S, Ct, Tp, L, Hf, Hd = (pb.piece("Platform", "M_Stone_Counter"), pb.piece("Totem", "M_Plastic_Dark"),
                                   pb.piece("Screens", "M_Screen_Emissive", "None"),
                                   pb.piece("Counters", "M_Plastic_White"), pb.piece("CounterTops", "M_Stone_Counter"),
                                   pb.piece("CounterLED", "M_Light_Emissive", "None"),
                                   pb.piece("HaloFrame", "M_Steel_Dark", "None"),
                                   pb.piece("HaloLED", "M_Light_Emissive", "None"))
    W, D, ch, ph = 10.0, 7.0, 2.5, 0.3
    pb.add(Pf, plan_profile([(-W + ch, -D), (W - ch, -D), (W, -D + ch), (W, D - ch), (W - ch, D), (-W + ch, D),
                             (-W, D - ch), (-W, -D + ch)], 0.0, ph))
    pb.box(T, -1.5, -1.5, ph, 1.5, 1.5, 10.0)
    for s in (-1, 1):                                                        # screens on all four faces
        pb.box(S, s * 1.5, -1.2, 5.0, s * 1.6, 1.2, 9.0)
        pb.box(S, -1.2, s * 1.5, 5.0, 1.2, s * 1.6, 9.0)
    # hex halo around the totem top, on four spokes
    R, z0 = 3.0, 9.2
    edges, adj = hex_edges([(0.0, 0.0)], R)
    pb.add(Hf, [plan_profile(p, z0 + 0.3, z0 + 0.7) for p in mitred_segments(edges, adj, 0.5)])
    pb.add(Hd, [plan_profile(p, z0 + 0.1, z0 + 0.3) for p in mitred_segments(edges, adj, 0.35)])
    a_in = R * 3 ** 0.5 / 2 - 0.25                                          # inner face of the band (apothem)
    for s in (-1, 1):
        pb.box(Hf, -0.2, s * 1.5, z0 + 0.3, 0.2, s * a_in, z0 + 0.7)
    # two service counters (north + south of the totem) with LED kick strips
    for s in (-1, 1):
        pb.box(Ct, -6.0, s * 4.0, ph, 6.0, s * 5.5, 3.6)
        pb.box(Tp, -6.3, s * 3.8, 3.6, 6.3, s * 5.8, 3.8)
        pb.box(L, -5.8, s * 5.5, 2.9, 5.8, s * 5.6, 3.3)
        # tuning terminals (east + west): pedestal + head with an outward screen
        pb.box(T, s * 8.2, -0.4, ph, s * 8.8, 0.4, 3.0)
        pb.box(T, s * 8.2, -1.0, 3.0, s * 8.8, 1.0, 5.2)
        pb.box(S, s * 8.8, -0.85, 3.2, s * 8.9, 0.85, 5.0)
    return pb.build()


def build(site: Site3) -> None:
    slots = sorted(site.markers("slot"), key=lambda m: (m.position[0] > 0, m.position[1]))
    # ---- lifts on every slot (alternate two-post / scissor along each side) ----
    for i, m in enumerate(slots):
        d = two_post_lift() if (i % 2 == 0) else scissor_lift()
        yaw = yaw_for_front(m.forward[0], m.forward[1])
        site.place(d, "Lobby", (m.position[0], m.position[1], 0.0), yaw, check=True, pad=0.0,
                   props=(("slot", m.name),))

    # ---- tool chests / carts in the gaps between neighbouring slots ----------
    gap_defs = [C.tool_chest(), C.air_cart(), C.diag_cart()]
    k = 0
    for side in (-1, 1):
        ss = sorted((m for m in slots if m.position[0] * side > 0), key=lambda m: m.position[1])
        for a, b in zip(ss, ss[1:]):
            ya, yb = a.position[1] + a.size[1] / 2, b.position[1] - b.size[1] / 2
            if yb - ya < 2.0:
                continue
            back = abs(a.position[0]) + a.size[0] / 2                       # slot back edge |x|
            fwd = a.forward[0]                                              # toward the aisle
            d = gap_defs[k % len(gap_defs)]
            k += 1
            # front faces the aisle; try spots from the wall-side end of the gap inward
            yaw = yaw_for_front(fwd, 0.0)
            mn, mx = site.aabb_at(d, (0.0, 0.0, 0.0), yaw)
            depth = mx[0] - mn[0]
            for inset in (0.5, 2.5, 4.5):
                x_back = side * (back - inset)
                x = x_back - (mx[0] if side > 0 else mn[0])
                placed = False
                for dy in (0.0, -1.0, 1.0, -2.0, 2.0):
                    y = (ya + yb) / 2 + dy
                    if site.place(d, "Lobby", (x, y, 0.0), yaw, pad=0.5):
                        placed = True
                        break
                if placed or depth + inset > a.size[0] / 2:
                    break

    # ---- concierge / tuning island on the lobby centre anchor ------------------
    c = site.marker("ANC_LobbyCenter").position
    site.place_near(concierge_island(), "Lobby", (c[0], c[1]), (0.0,), radius=12.0, pad=1.0,
                    props=(("prompt", "Open Tuning Menu"),))
