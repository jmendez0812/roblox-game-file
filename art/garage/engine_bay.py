"""The Suspension, Engine & Interiors wing: Aero's floor, walls, ceiling and lights, spaced for this wing by wing_shell.py,
and SKINS for its props, as aero_bay.py has. Places are in each prop's own space: origin on the floor at its center,
front toward -Y.
"""

from garage import wing_shell
from garage.aero_bay import BLACK, GRAPHITE, PLAIN, RED, Place

globals().update(wing_shell.room("Engine", __name__))

COILOVER_X = (-3.0, -1.8, -0.6, 0.6, 1.8, 3.0)  # Where the six coilovers hang on a coilover board.
WHEEL_X, WHEEL_Z = (-1.7, 0.0, 1.7), (5.45, 7.35)  # Steering wheel pegs, two rows of three.
SEAT_X = (-2.6, 0.0, 2.6)  # The three seats on a seat stand.
SEAT_TOP = 0.95  # Top of a seat's rails.
SPRING_LOW, SPRING_HIGH = 1.6, 3.85  # A spring's ends on its coilover, from the coilover's base.

BLUE, YELLOW, GREEN, ORANGE = (0.15, 0.32, 0.78), (0.9, 0.72, 0.1), (0.2, 0.55, 0.25), (0.88, 0.38, 0.1)
SPRINGS = (RED, YELLOW, BLUE, GRAPHITE, GREEN, ORANGE)
HANG = 3.8  # Base of a coilover hanging from its hook.


def _with_glow(asset):
    return [Place(asset), Place(asset + "Glow")]


SKINS = {
    "Workbench": _with_glow("Workbench8x3"),
    "ToolChest": [Place("ToolChest")],
    "CoiloverBoard": _with_glow("CoiloverBoard")
    + [Place("CoiloverRow", (0, -0.4, HANG))]
    + [Place("Spring", (x, -0.4, HANG + SPRING_LOW), tint=tint) for x, tint in zip(COILOVER_X, SPRINGS)],
    "SteeringBoard": _with_glow("SteeringBoard")
    + [Place("SteeringWheel", (x, -0.26, z - 0.77), scale=0.85, tint=tint)
       for x, tint in zip(WHEEL_X, (RED, PLAIN, BLUE)) for z in WHEEL_Z],
    "SeatDisplay": _with_glow("SeatStand")
    + [Place("BucketSeat", (x, 0.2, SEAT_TOP), tint=tint) for x, tint in zip(SEAT_X, (RED, BLACK, BLUE))],
    "EnginePallet": [Place("PalletBase"), Place("EngineBlock", (0, 0, 0.55))],
    "EngineStand": [Place("EngineStandFrame"), Place("EngineBlock", (-0.2, 0, 1.4))],
    "RollCageDisplay": _with_glow("CageFrame") + [Place("RollCage", (0, 0.815, 0.56), tint=RED)],
    "RollCageJig": [Place("CageJig"), Place("HalfCage", (0, 0.5, 3.7), tint=GRAPHITE)],
}
