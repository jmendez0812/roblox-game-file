"""Stage 3 — South concourse: Parts Shop, Entry Concourse, Lounge & Cafe.

  * Parts Shop: behind-counter parts shelving on the wall opposite the
    concourse, a checkout desk in front of it, glass display counters in the
    open floor (clear of the walk-through between the side doors).
  * Entry Concourse: welcome desk + info terminal beside ANC_PlayerSpawn
    (never on the spawn pad, the entry paths or the floor lanes).
  * Lounge & Cafe: bar counter with stools, back counter with coffee
    machines, vending machines, cafe table sets and a sofa.
"""

from __future__ import annotations

from functools import lru_cache

from ..propkit import PB, cyl, ngon, plan_profile, ring, side_profile, yaw_for_front
from . import s3_common as C
from .s3_site import Site3

CTR_H = 3.6       # counter height (R15 avatar ~5 studs)


@lru_cache(maxsize=None)
def display_counter():
    """Glass display counter 8 x 3: dark base, five glass panes, parts inside."""
    pb = PB("DisplayCounter", "counter")
    B, F, G, L = pb.piece("Base", "M_Plastic_Dark"), pb.piece("Frame", "M_Chrome", "None"), \
        pb.piece("Glass", "M_Glass"), pb.piece("LED", "M_Light_Emissive", "None")
    Rd, Ti, Al = pb.piece("Calipers", "M_Steel_Red", "None"), pb.piece("Tips", "M_Metal_Titanium", "None"), \
        pb.piece("Alloy", "M_Aluminium_Cast", "None")
    w, d, base, top = 4.0, 1.5, 2.4, 3.8
    pb.box(B, -w, -d, 0.0, w, d, base)
    pb.box(L, -w + 0.2, -d - 0.05, base - 0.3, w - 0.2, -d, base - 0.1)
    t = 0.08
    pb.box(G, -w, -d, top - t, w, d, top)                                  # top pane
    pb.box(G, -w, -d, base, w, -d + t, top - t)                            # front
    pb.box(G, -w, d - t, base, w, d, top - t)                              # back
    for sx in (-1, 1):
        a, b = sorted((sx * w, sx * (w - t)))
        pb.box(G, a, -d + t, base, b, d - t, top - t)                      # sides
    pb.box(F, -w, -d, top, w, -d + 0.1, top + 0.05)                        # chrome nosing
    # parts on display (inside the panes, on the base)
    for k, x in enumerate((-3.0, -1.2)):
        pb.box(Rd, x, -0.6, base, x + 1.0, 0.0, base + 0.6)                # brake calipers
    for k, x in enumerate((0.6, 1.4)):
        pb.cyl(Ti, (x, 0.2, base + 0.35), 0.35, 1.6, "y", n=8)             # exhaust tips
    pb.cyl(Al, (3.0, -0.2, base + 0.1), 0.6, 0.2, "z", n=8)               # piston / gear
    return pb.build()


@lru_cache(maxsize=None)
def checkout_desk():
    """Checkout desk 8 x 2.5: stone top, LED kick, register screen + card terminal."""
    pb = PB("CheckoutDesk", "counter")
    B, T, L, S, K = pb.piece("Body", "M_Plastic_Dark"), pb.piece("Top", "M_Stone_Counter"), \
        pb.piece("LED", "M_Light_Emissive", "None"), pb.piece("Screen", "M_Screen_Emissive", "None"), \
        pb.piece("Kit", "M_Steel_Dark", "None")
    pb.box(B, -4.0, -1.0, 0.0, 4.0, 1.25, CTR_H - 0.2)
    pb.box(T, -4.2, -1.25, CTR_H - 0.2, 4.2, 1.25, CTR_H)
    pb.box(L, -3.8, -1.05, 0.2, 3.8, -1.0, 0.5)
    pb.box(K, 1.0, 0.0, CTR_H, 1.3, 0.3, CTR_H + 0.6)                       # monitor stand
    pb.box(K, 0.2, 0.3, CTR_H + 0.6, 2.2, 0.5, CTR_H + 1.8)                 # monitor (faces +y: the clerk)
    pb.box(S, 0.3, 0.5, CTR_H + 0.7, 2.1, 0.6, CTR_H + 1.7)
    pb.box(K, -2.5, -1.0, CTR_H, -1.9, -0.4, CTR_H + 0.25)                  # card terminal
    return pb.build()


@lru_cache(maxsize=None)
def welcome_desk():
    """Concierge welcome desk 10 x 3, chamfered ends, glowing front band."""
    pb = PB("WelcomeDesk", "counter")
    B, T, L, S, K = pb.piece("Body", "M_Plastic_White"), pb.piece("Top", "M_Stone_Counter"), \
        pb.piece("LED", "M_Light_Emissive", "None"), pb.piece("Screen", "M_Screen_Emissive", "None"), \
        pb.piece("Kit", "M_Steel_Dark", "None")
    outline = [(-5.0, -0.5), (-4.0, -1.5), (4.0, -1.5), (5.0, -0.5), (5.0, 1.5), (-5.0, 1.5)]
    pb.add(B, plan_profile(outline, 0.0, CTR_H - 0.2))
    pb.add(T, plan_profile(outline, CTR_H - 0.2, CTR_H))
    pb.box(L, -3.8, -1.6, 1.4, 3.8, -1.5, 1.8)
    for x in (-2.0, 2.0):
        pb.box(K, x - 1.0, 0.6, CTR_H, x + 1.0, 0.8, CTR_H + 1.2)            # staff monitors
        pb.box(S, x - 0.9, 0.8, CTR_H + 0.1, x + 0.9, 0.9, CTR_H + 1.1)
    return pb.build()


@lru_cache(maxsize=None)
def info_kiosk():
    """Free-standing info terminal: plinth + tall portrait touch screen (front -Y)."""
    pb = PB("InfoKiosk", "kiosk")
    B, S, L = pb.piece("Body", "M_Steel_Dark"), pb.piece("Screen", "M_Screen_Emissive", "None"), \
        pb.piece("LED", "M_Light_Emissive", "None")
    pb.box(B, -1.2, -0.8, 0.0, 1.2, 0.8, 0.4)
    pb.box(B, -1.0, -0.4, 0.4, 1.0, 0.4, 7.0)
    pb.box(S, -0.85, -0.5, 2.6, 0.85, -0.4, 6.0)
    pb.box(L, -1.0, -0.5, 6.6, 1.0, -0.4, 6.8)
    return pb.build()


@lru_cache(maxsize=None)
def bar_counter():
    """Cafe bar counter 12 x 2.5: stone top overhanging the customer (-Y) side, foot rail."""
    pb = PB("BarCounter", "counter")
    B, T, L, R = pb.piece("Body", "M_Wood_Top"), pb.piece("Top", "M_Stone_Counter"), \
        pb.piece("LED", "M_Light_Emissive", "None"), pb.piece("Rail", "M_Chrome", "None")
    pb.box(B, -6.0, -0.75, 0.0, 6.0, 1.25, CTR_H - 0.2)
    pb.box(T, -6.0, -1.25, CTR_H - 0.2, 6.0, 1.25, CTR_H)
    pb.box(L, -5.8, -0.9, CTR_H - 0.6, 5.8, -0.75, CTR_H - 0.3)
    pb.box(R, -5.6, -1.2, 0.6, 5.6, -0.95, 0.85)
    for x in (-5.0, 0.0, 5.0):
        pb.box(R, x - 0.1, -0.95, 0.6, x + 0.1, -0.75, 0.85)                # rail brackets
    return pb.build()


@lru_cache(maxsize=None)
def cafe_back_counter():
    """Back counter 10 x 2.5 against a wall: two espresso machines, grinder, cups shelf."""
    pb = PB("CafeBackCounter", "counter")
    B, T, M, Ch, S, Cu = (pb.piece("Body", "M_Plastic_Dark"), pb.piece("Top", "M_Stone_Counter"),
                          pb.piece("Machines", "M_Steel_Red", "Hull"), pb.piece("Chrome", "M_Chrome", "None"),
                          pb.piece("Shelf", "M_Wood_Top", "None"), pb.piece("Cups", "M_Plastic_White", "None"))
    pb.box(B, -5.0, -1.25, 0.0, 5.0, 1.25, CTR_H - 0.2)
    pb.box(T, -5.0, -1.25, CTR_H - 0.2, 5.0, 1.25, CTR_H)
    for x in (-2.8, 0.6):
        pb.box(M, x - 1.0, -0.4, CTR_H, x + 1.0, 1.1, CTR_H + 1.8)          # espresso machine
        pb.box(Ch, x - 0.9, -0.5, CTR_H + 1.3, x + 0.9, -0.4, CTR_H + 1.7)   # group-head bar
        pb.cyl(Ch, (x, -0.7, CTR_H + 1.0), 0.2, 0.6, "y", n=8)               # portafilter
    pb.box(Ch, 3.0, 0.0, CTR_H, 4.0, 1.0, CTR_H + 1.4)                        # grinder
    pb.add(Ch, plan_profile(ngon(8, 0.45, 3.5, 0.5), CTR_H + 1.4, CTR_H + 2.2))
    pb.box(S, -5.0, 0.4, 6.8, 5.0, 1.25, 7.0)                                # cups shelf
    for k in range(8):
        x = -4.4 + 1.2 * k
        pb.cyl(Cu, (x, 0.8, 7.3), 0.3, 0.6, "z", n=8)
    for sx in (-1, 1):
        a, b = sorted((sx * 4.6, sx * 4.8))
        pb.box(S, a, 1.05, CTR_H + 1.8, b, 1.25, 6.8)                         # shelf brackets
    return pb.build()


@lru_cache(maxsize=None)
def vending_machine(variant: int = 0):
    """Vending machine 4 x 3 x 7.4: coloured body, lit glass front, keypad (front -Y)."""
    names = ("VendingDrinks", "VendingSnacks")
    body = ("M_Steel_Red", "M_Steel_Blue")[variant % 2]
    pb = PB(names[variant % 2], "vending")
    B, G, P, L, K = pb.piece("Body", body), pb.piece("Glass", "M_Glass"), pb.piece("Panel", "M_Light_Emissive", "None"), \
        pb.piece("Logo", "M_Screen_Emissive", "None"), pb.piece("Keypad", "M_Steel_Dark", "None")
    pb.box(B, -2.0, -1.3, 0.0, 2.0, 1.5, 7.4)
    pb.box(P, -1.8, -1.35, 1.6, 0.6, -1.3, 6.8)                              # lit product wall behind the glass
    pb.box(G, -1.8, -1.5, 1.6, 0.6, -1.35, 6.8)
    pb.box(K, 0.9, -1.5, 3.4, 1.7, -1.3, 4.8)
    pb.box(K, 0.9, -1.5, 1.0, 1.7, -1.3, 2.0)                                # pickup flap
    pb.box(L, -1.8, -1.4, 6.9, 1.8, -1.3, 7.3)
    return pb.build()


@lru_cache(maxsize=None)
def bar_stool():
    """Bar stool: round base, chrome post, padded seat (one shared mesh set, many instances)."""
    pb = PB("BarStool", "seat")
    Ch, S = pb.piece("Chrome", "M_Chrome", "Hull"), pb.piece("Seat", "M_Fabric_Seat", "Hull")
    pb.add(Ch, plan_profile(ngon(8, 0.6), 0.0, 0.15))
    pb.add(Ch, cyl((0.0, 0.0, 1.35), 0.12, 2.4, "z", n=8))
    pb.add(Ch, ring((0.0, 0.0, 0.95), 0.12, 0.5, 0.1, "z", n=8))             # foot ring around the post
    pb.add(S, plan_profile(ngon(8, 0.75), 2.55, 2.85))
    return pb.build()


@lru_cache(maxsize=None)
def cafe_table_set():
    """Round cafe table + four chairs facing it (7 x 7 footprint)."""
    pb = PB("CafeTableSet", "table")
    T, F, S = pb.piece("Top", "M_Wood_Top"), pb.piece("Frame", "M_Steel_Dark", "Hull"), \
        pb.piece("Seats", "M_Fabric_Sofa", "Hull")
    pb.add(F, plan_profile(ngon(8, 0.8), 0.0, 0.15))
    pb.add(F, cyl((0.0, 0.0, 1.3), 0.15, 2.3, "z", n=8))
    pb.add(T, plan_profile(ngon(8, 1.6), 2.45, 2.65))
    for k, (ux, uy) in enumerate(((0, -1), (1, 0), (0, 1), (-1, 0))):
        cx, cy = 2.6 * ux, 2.6 * uy
        px, py = (0.7, 0.7)
        for sx in (-1, 1):                                                   # four legs
            for sy in (-1, 1):
                x, y = cx + sx * (px - 0.1), cy + sy * (py - 0.1)
                pb.box(F, x - 0.1, y - 0.1, 0.0, x + 0.1, y + 0.1, 1.6)
        pb.box(S, cx - px, cy - py, 1.6, cx + px, cy + py, 1.85)
        bx, by = cx + ux * (px - 0.1), cy + uy * (py - 0.1)                 # backrest on the outer side
        if ux:
            pb.box(S, bx - 0.1 + ux * 0.1, cy - py, 1.85, bx + 0.1 + ux * 0.1, cy + py, 3.4)
        else:
            pb.box(S, cx - px, by - 0.1 + uy * 0.1, 1.85, cx + px, by + 0.1 + uy * 0.1, 3.4)
    return pb.build()


@lru_cache(maxsize=None)
def sofa():
    """Lounge sofa 9 x 3.2 (front -Y)."""
    pb = PB("Sofa", "seat")
    S, F = pb.piece("Upholstery", "M_Fabric_Sofa"), pb.piece("Feet", "M_Steel_Dark", "None")
    for x in (-4.2, 4.0):
        for y in (-1.4, 1.2):
            pb.box(F, x, y, 0.0, x + 0.2, y + 0.2, 0.3)
    pb.box(S, -4.5, -1.6, 0.3, 4.5, 1.6, 1.6)
    pb.box(S, -4.5, 0.6, 1.6, 4.5, 1.6, 3.6)                                  # back
    for sx in (-1, 1):
        a, b = sorted((sx * 4.5, sx * 3.7))
        pb.box(S, a, -1.6, 1.6, b, 0.6, 2.6)                                  # arms
    return pb.build()


def _toward(site: Site3, room: str, x: float, y: float):
    """Yaw that turns a prop's front toward the room centre (axis-aligned)."""
    x0, y0, x1, y1 = site.inner[room]
    dx, dy = (x0 + x1) / 2 - x, (y0 + y1) / 2 - y
    return yaw_for_front(1.0 if dx > 0 else -1.0, 0.0) if abs(dx) >= abs(dy) else \
        yaw_for_front(0.0, 1.0 if dy > 0 else -1.0)


def _parts_shop(site: Site3) -> None:
    room = "PartsShop"
    x0, y0, x1, y1 = site.inner[room]
    cx = (x0 + x1) / 2
    # behind-counter shelving on the side wall away from the concourse
    far = "W" if abs(x0 - site.inner["Concourse"][0]) > abs(x1 - site.inner["Concourse"][0]) else "E"
    shelves = site.fill_wall(room, far, [C.parts_shelf()], gap=0.0)
    face, n, _, _, _ = site.wall(room, far)
    inward = (-n[0], -n[1])
    desk_yaw = yaw_for_front(*inward)
    desk_done = False
    for inst in shelves:                                                    # desk 3.5 in front of each shelf run
        mn, mx = site.aabb_at(C.parts_shelf(), inst.position, inst.yaw)
        front = mx[0] if inward[0] > 0 else mn[0]
        d = checkout_desk() if not desk_done else display_counter()
        dmn, dmx = site.aabb_at(d, (0.0, 0.0, 0.0), desk_yaw)
        x = front + inward[0] * 3.5 - (dmn[0] if inward[0] > 0 else dmx[0])
        if site.place_near(d, room, (x, inst.position[1]), (desk_yaw,), radius=4.0, step=0.5, pad=0.5,
                           props=(("prompt", "Open Parts Catalog"),) if not desk_done else ()):
            desk_done = True
    for target in ((cx + 4.0, y1 - 6.0), (cx + 4.0, y0 + 7.0), (cx + 14.0, y1 - 6.0), (cx + 14.0, y0 + 7.0)):
        site.place_near(display_counter(), room, target, (0.0, 180.0, 90.0), radius=8.0, pad=1.0)


def _concourse(site: Site3) -> None:
    room = "Concourse"
    sp = site.marker("ANC_PlayerSpawn").position
    x0, y0, x1, y1 = site.inner[room]
    desk = site.place_near(welcome_desk(), room, (sp[0] - 14.0, sp[1] + 4.0), (90.0, 270.0, 0.0), radius=14.0,
                           pad=1.0, props=(("prompt", "Garage Info"),))
    tx = sp[0] + 14.0 if desk is None or desk.position[0] < sp[0] else sp[0] - 14.0
    site.place_near(info_kiosk(), room, (tx, sp[1] + 4.0), (90.0, 270.0, 0.0), radius=14.0, pad=1.0,
                    props=(("prompt", "Garage Map"),))


def _lounge(site: Site3) -> None:
    room = "Lounge"
    x0, y0, x1, y1 = site.inner[room]
    near = "W" if abs(x0 - site.inner["Concourse"][2]) < abs(x1 - site.inner["Concourse"][2]) else "E"
    far = "E" if near == "W" else "W"
    # back counter on the far wall, bar counter parallel in front of it, stools on the customer side
    backs = site.fill_wall(room, far, [cafe_back_counter()], gap=1.0, limit=1, span=((y0 + y1) / 2, 1e9))
    face, n, _, _, _ = site.wall(room, far)
    inward = (-n[0], -n[1])
    if backs:
        b = backs[0]
        mn, mx = site.aabb_at(cafe_back_counter(), b.position, b.yaw)
        front = mx[0] if inward[0] > 0 else mn[0]
        yaw = yaw_for_front(*inward)
        bmn, bmx = site.aabb_at(bar_counter(), (0.0, 0.0, 0.0), yaw)
        x = front + inward[0] * 3.5 - (bmn[0] if inward[0] > 0 else bmx[0])
        bar = site.place_near(bar_counter(), room, (x, b.position[1]), (yaw,), radius=4.0, step=0.5, pad=0.0,
                              props=(("prompt", "Order Coffee"),))
        if bar:
            amn, amx = site.aabb_at(bar_counter(), bar.position, bar.yaw)
            edge = amx[0] if inward[0] > 0 else amn[0]
            for k in range(4):
                y = amn[1] + 1.5 + k * ((amx[1] - amn[1]) - 3.0) / 3
                site.place(bar_stool(), room, (edge + inward[0] * 1.0, y, 0.0), 0.0, pad=0.2)
    # vending machines against the near-wall run and the north wall corners
    site.fill_wall(room, near, [vending_machine(0), vending_machine(1)], gap=0.5, limit=2)
    site.fill_wall(room, "N", [vending_machine(1)], gap=0.5, limit=1)
    # cafe tables + a sofa in the open floor
    for k in range(4):
        site.place_near(cafe_table_set(), room, (x0 + 8.0 + 10.0 * k, y0 + 8.0), (0.0,), radius=8.0, pad=1.0)
    site.place_near(sofa(), room, ((x0 + x1) / 2, y1 - 4.0), (180.0, 0.0), radius=16.0, pad=1.0)


def build(site: Site3) -> None:
    _parts_shop(site)
    _concourse(site)
    _lounge(site)


__all__ = ["display_counter", "checkout_desk", "welcome_desk", "info_kiosk", "bar_counter", "cafe_back_counter",
           "vending_machine", "bar_stool", "cafe_table_set", "sofa", "side_profile"]
