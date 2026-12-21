"""Prism -> Roblox Part / WedgePart descriptions (pure Python, ROBLOX space).

  * rectangle profile -> one Part (exact)
  * triangle profile  -> two WedgeParts (exact; one if right-angled)
  * any other convex profile -> one Part with the same area, centroid and
    principal second moments (close fit; flagged approx). Used for mitred
    light segments, lane arcs, sloped truss members.

Each part: dict(shape="Block"|"Wedge", pos, size, right, up, approx) where
right/up are the CFrame X/Y axes (CFrame.fromMatrix(pos, right, up)); for
axis-aligned blocks right/up are None.
"""

from __future__ import annotations

import math

from .config import to_roblox
from .geom import Prism, cross, dot, length, mul, sub, unit, add

_WORLD = ((1.0, 0.0, 0.0), (0.0, 1.0, 0.0), (0.0, 0.0, 1.0))


def _orient(axes, sizes):
    """Pick the signed box axes closest to world X / Y (Roblox space) so
    axis-aligned boxes come out with an identity rotation."""
    axes, sizes = list(axes), list(sizes)
    pairs = sorted(((round(abs(dot(a, w)), 10), i, j) for i, a in enumerate(axes) for j, w in enumerate(_WORLD)), reverse=True)
    pick: dict[int, int] = {}
    used = set()
    for _, i, j in pairs:
        if j in pick or i in used:
            continue
        pick[j] = i
        used.add(i)
    rx = axes[pick[0]] if dot(axes[pick[0]], _WORLD[0]) >= 0 else mul(axes[pick[0]], -1.0)
    uy = axes[pick[1]] if dot(axes[pick[1]], _WORLD[1]) >= 0 else mul(axes[pick[1]], -1.0)
    size = (sizes[pick[0]], sizes[pick[1]], sizes[pick[2]])
    if abs(rx[0] - 1) < 1e-9 and abs(uy[1] - 1) < 1e-9:
        return size, None, None
    return size, rx, uy


def _block(center, axes, sizes, approx=False):
    size, r, u = _orient(axes, sizes)
    return dict(shape="Block", pos=center, size=size, right=r, up=u, approx=approx)


def _wedges(tri, axis, depth):
    a, b, c = tri
    # longest edge = base (a-b), apex c
    edges = [(a, b, c), (b, c, a), (c, a, b)]
    a, b, c = max(edges, key=lambda e: length(sub(e[1], e[0])))
    ab = sub(b, a)
    t = dot(sub(c, a), ab) / dot(ab, ab)
    d = add(a, mul(ab, t))                       # foot of the altitude
    h = length(sub(c, d))
    out = []
    if h < 1e-9:
        return out
    up = unit(sub(c, d))
    for p in (a, b):
        L = length(sub(d, p))
        if L < 1e-6:
            continue
        back = unit(sub(d, p))                   # wedge back face (+Z) at the right angle d
        right = cross(up, back)
        pos = add(d, sub(mul(up, h / 2), mul(back, L / 2)))
        out.append(dict(shape="Wedge", pos=pos, size=(depth, h, L), right=right, up=up, approx=False))
    return out


def prism_parts(p: Prism) -> list[dict]:
    """Parts in ROBLOX coordinates for one prism."""
    prof = [to_roblox(v) for v in p.profile]
    axis = to_roblox(p.axis)
    n = len(prof)
    if n == 3:
        return _wedges(prof, axis, p.depth)
    c = tuple(sum(v[i] for v in prof) / n for i in range(3))
    e1 = unit(sub(prof[1], prof[0]))
    if n == 4:
        e2 = sub(prof[3], prof[0])
        if abs(dot(e1, unit(e2))) < 1e-7 and length(sub(add(prof[0], sub(prof[2], prof[1])), prof[3])) < 1e-6:
            return [_block(c, (e1, unit(e2), axis), (length(sub(prof[1], prof[0])), length(e2), p.depth))]
    # equal-moment box in the profile plane
    e2 = cross(axis, e1)
    pts = [(dot(sub(v, prof[0]), e1), dot(sub(v, prof[0]), e2)) for v in prof]
    A = cx = cy = 0.0
    for i in range(n):
        (x0, y0), (x1, y1) = pts[i], pts[(i + 1) % n]
        k = x0 * y1 - x1 * y0
        A += k
        cx += (x0 + x1) * k
        cy += (y0 + y1) * k
    A /= 2
    cx /= 6 * A
    cy /= 6 * A
    ixx = iyy = ixy = 0.0
    for i in range(n):
        x0, y0 = pts[i][0] - cx, pts[i][1] - cy
        x1, y1 = pts[(i + 1) % n][0] - cx, pts[(i + 1) % n][1] - cy
        k = x0 * y1 - x1 * y0
        ixx += (x0 * x0 + x0 * x1 + x1 * x1) * k
        iyy += (y0 * y0 + y0 * y1 + y1 * y1) * k
        ixy += (2 * x0 * y0 + x0 * y1 + x1 * y0 + 2 * x1 * y1) * k
    cxx, cyy, cxy = ixx / 12 / A, iyy / 12 / A, ixy / 24 / A
    tr, det = cxx + cyy, cxx * cyy - cxy * cxy
    disc = math.sqrt(max(tr * tr / 4 - det, 0.0))
    l1, l2 = tr / 2 + disc, max(tr / 2 - disc, 1e-12)
    # An isotropic profile has no preferred axis. Avoid amplifying rounding
    # noise into different rotations on Windows and Linux.
    ang = 0.0 if math.hypot(2 * cxy, cxx - cyy) < tr * 1e-8 else 0.5 * math.atan2(2 * cxy, cxx - cyy)
    a1 = unit(add(mul(e1, math.cos(ang)), mul(e2, math.sin(ang))))
    a2 = cross(axis, a1)
    center = add(add(prof[0], mul(e1, cx)), mul(e2, cy))
    return [_block(center, (a1, a2, axis), (math.sqrt(12 * l1), math.sqrt(12 * l2), p.depth), approx=True)]
